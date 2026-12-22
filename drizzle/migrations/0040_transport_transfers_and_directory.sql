-- 1. Transport details on movements (mandatory for direct operational imports)
ALTER TABLE public.movements
  ADD COLUMN IF NOT EXISTS driver_name text,
  ADD COLUMN IF NOT EXISTS vehicle_number text;

-- 2. Shared staff directory for DB-backed dropdowns (customers, suppliers, drivers, vehicles)
CREATE TABLE IF NOT EXISTS public.directory_entries (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  kind text NOT NULL CHECK (kind IN ('customer', 'supplier', 'driver', 'vehicle')),
  name text NOT NULL CHECK (length(trim(name)) BETWEEN 1 AND 120),
  phone text NOT NULL DEFAULT '',
  notes text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (kind, name)
);
CREATE INDEX IF NOT EXISTS directory_entries_kind_idx ON public.directory_entries(kind, name);
ALTER TABLE public.directory_entries ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.directory_entries FROM PUBLIC, anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.directory_entries TO authenticated;
GRANT ALL ON TABLE public.directory_entries TO service_role;

DROP POLICY IF EXISTS "directory staff read" ON public.directory_entries;
CREATE POLICY "directory staff read" ON public.directory_entries
  FOR SELECT TO authenticated USING (public.is_staff((select auth.uid())));
DROP POLICY IF EXISTS "directory staff insert" ON public.directory_entries;
CREATE POLICY "directory staff insert" ON public.directory_entries
  FOR INSERT TO authenticated WITH CHECK (public.is_staff((select auth.uid())));
DROP POLICY IF EXISTS "directory admin update" ON public.directory_entries;
CREATE POLICY "directory admin update" ON public.directory_entries
  FOR UPDATE TO authenticated USING (public.has_role((select auth.uid()), 'admin'))
  WITH CHECK (public.has_role((select auth.uid()), 'admin'));
DROP POLICY IF EXISTS "directory admin delete" ON public.directory_entries;
CREATE POLICY "directory admin delete" ON public.directory_entries
  FOR DELETE TO authenticated USING (public.has_role((select auth.uid()), 'admin'));

-- Seed directory from existing historical records
INSERT INTO public.directory_entries (kind, name)
SELECT DISTINCT 'customer', trim(customer_name) FROM public.invoices WHERE coalesce(trim(customer_name),'') <> ''
UNION
SELECT DISTINCT 'customer', trim(party_name) FROM public.movements WHERE kind='export' AND coalesce(trim(party_name),'') <> ''
UNION
SELECT DISTINCT 'supplier', trim(party_name) FROM public.movements WHERE kind='import' AND coalesce(trim(party_name),'') <> ''
UNION
SELECT DISTINCT 'driver', trim(driver_name) FROM public.invoices WHERE coalesce(trim(driver_name),'') <> ''
UNION
SELECT DISTINCT 'vehicle', trim(vehicle_number) FROM public.invoices WHERE coalesce(trim(vehicle_number),'') <> ''
ON CONFLICT (kind, name) DO NOTHING;

-- 3. Warehouse transfers with server-isolated verification code (OTP)
CREATE TABLE IF NOT EXISTS public.warehouse_transfers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  transfer_code text NOT NULL UNIQUE DEFAULT ('T' || nextval('public.qr_seq')::text),
  source_warehouse_id uuid NOT NULL REFERENCES public.warehouses(id),
  destination_warehouse_id uuid NOT NULL REFERENCES public.warehouses(id),
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'completed', 'cancelled')),
  items jsonb NOT NULL,
  total_weight numeric NOT NULL CHECK (total_weight > 0 AND total_weight < 1000000000),
  driver_name text NOT NULL DEFAULT '',
  vehicle_number text NOT NULL DEFAULT '',
  notes text NOT NULL DEFAULT '',
  created_by uuid NOT NULL,
  created_by_name text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now(),
  completed_by uuid,
  completed_by_name text,
  completed_at timestamptz,
  cancelled_by uuid,
  cancelled_at timestamptz,
  cancel_reason text NOT NULL DEFAULT '',
  CHECK (source_warehouse_id <> destination_warehouse_id)
);
CREATE INDEX IF NOT EXISTS warehouse_transfers_src_idx ON public.warehouse_transfers(source_warehouse_id, created_at DESC);
CREATE INDEX IF NOT EXISTS warehouse_transfers_dst_idx ON public.warehouse_transfers(destination_warehouse_id, created_at DESC);

ALTER TABLE public.warehouse_transfers ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.warehouse_transfers FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.warehouse_transfers TO authenticated;
GRANT ALL ON TABLE public.warehouse_transfers TO service_role;

DROP POLICY IF EXISTS "transfers read" ON public.warehouse_transfers;
CREATE POLICY "transfers read" ON public.warehouse_transfers
  FOR SELECT TO authenticated
  USING (
    public.has_role((select auth.uid()), 'admin')
    OR public.has_role((select auth.uid()), 'modifier')
    OR source_warehouse_id = public.current_warehouse()
    OR destination_warehouse_id = public.current_warehouse()
  );

-- Verification codes stored in a separate server-only table so destination staff cannot read them via SELECT
CREATE TABLE IF NOT EXISTS public.warehouse_transfer_codes (
  transfer_id uuid PRIMARY KEY REFERENCES public.warehouse_transfers(id) ON DELETE CASCADE,
  code text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.warehouse_transfer_codes ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.warehouse_transfer_codes FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.warehouse_transfer_codes TO service_role;

-- Link movements created by a transfer
ALTER TABLE public.movements
  ADD COLUMN IF NOT EXISTS transfer_id uuid REFERENCES public.warehouse_transfers(id);
CREATE INDEX IF NOT EXISTS movements_transfer_idx ON public.movements(transfer_id);
CREATE INDEX IF NOT EXISTS movements_vehicle_idx ON public.movements(vehicle_number) WHERE vehicle_number IS NOT NULL;

-- Enforce mandatory driver_name and vehicle_number on NEW direct operational imports
CREATE OR REPLACE FUNCTION public.guard_import_transport()
RETURNS trigger LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
  IF NEW.kind = 'import'
     AND NEW.rolling_job_id IS NULL
     AND NEW.stock_class <> 'scrap'
     AND NEW.return_of IS NULL
     AND NEW.transfer_id IS NULL THEN
    IF coalesce(trim(NEW.driver_name), '') = '' THEN
      RAISE EXCEPTION 'اسم السائق إلزامي عند تسجيل أي عملية استيراد';
    END IF;
    IF coalesce(trim(NEW.vehicle_number), '') = '' THEN
      RAISE EXCEPTION 'رقم المركبة / السيارة إلزامي عند تسجيل أي عملية استيراد';
    END IF;
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS guard_import_transport ON public.movements;
CREATE TRIGGER guard_import_transport
  BEFORE INSERT ON public.movements
  FOR EACH ROW EXECUTE FUNCTION public.guard_import_transport();

-- Helper: list active warehouses for transfer destination picker
CREATE OR REPLACE FUNCTION public.list_active_warehouses()
RETURNS TABLE (id uuid, name text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT w.id, w.name
  FROM public.warehouses w
  WHERE w.active AND public.is_staff((select auth.uid()))
  ORDER BY w.name;
$$;
REVOKE ALL ON FUNCTION public.list_active_warehouses() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.list_active_warehouses() TO authenticated;

-- Create a pending warehouse transfer and return its 6-digit verification code (OTP) to the source/admin
CREATE OR REPLACE FUNCTION public.create_warehouse_transfer(
  p_dest uuid,
  p_items jsonb,
  p_driver text DEFAULT '',
  p_vehicle text DEFAULT '',
  p_notes text DEFAULT '',
  p_source uuid DEFAULT NULL
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_src uuid;
  v_actor text;
  v_item jsonb;
  v_mat text;
  v_spec text;
  v_class text;
  v_wt numeric;
  v_bal numeric;
  v_total numeric := 0;
  v_code text;
  v_t public.warehouse_transfers;
BEGIN
  IF auth.uid() IS NULL OR NOT (public.has_role(auth.uid(), 'keeper') OR public.has_role(auth.uid(), 'admin')) THEN
    RAISE EXCEPTION 'لا تملك صلاحية إنشاء طلب مناقلة';
  END IF;
  IF public.has_role(auth.uid(), 'admin') THEN
    v_src := coalesce(p_source, public.current_warehouse());
  ELSE
    v_src := public.current_warehouse();
  END IF;
  IF v_src IS NULL THEN RAISE EXCEPTION 'حدد المستودع المصدر'; END IF;
  IF p_dest IS NULL OR p_dest = v_src THEN RAISE EXCEPTION 'المستودع الوجهة يجب أن يختلف عن المصدر'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.warehouses WHERE id = v_src AND active) THEN
    RAISE EXCEPTION 'المستودع المصدر غير نشط';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.warehouses WHERE id = p_dest AND active) THEN
    RAISE EXCEPTION 'المستودع الوجهة غير نشط';
  END IF;
  IF jsonb_typeof(p_items) IS DISTINCT FROM 'array' OR jsonb_array_length(p_items) = 0 OR jsonb_array_length(p_items) > 50 THEN
    RAISE EXCEPTION 'أضف صنفاً واحداً على الأقل للمناقلة';
  END IF;

  -- Lock source warehouse to check balances consistently
  PERFORM 1 FROM public.warehouses WHERE id = v_src FOR UPDATE;

  FOR v_item IN SELECT value FROM jsonb_array_elements(p_items) LOOP
    v_mat := trim(coalesce(v_item->>'material', ''));
    v_spec := nullif(trim(coalesce(v_item->>'material_spec', '')), '');
    v_class := coalesce(nullif(trim(coalesce(v_item->>'stock_class', '')), ''), 'standard');
    v_wt := coalesce((v_item->>'weight')::numeric, 0);
    IF v_mat = '' OR v_wt <= 0 OR v_wt >= 1000000000 THEN
      RAISE EXCEPTION 'بيانات الصنف أو الوزن غير صالحة';
    END IF;
    IF v_class NOT IN ('standard', 'sheets') THEN
      RAISE EXCEPTION 'فئة الصنف غير مدعومة للمناقلة';
    END IF;
    SELECT coalesce(sum(CASE WHEN kind = 'import' THEN weight ELSE -weight END), 0)
      INTO v_bal
      FROM public.movements
      WHERE warehouse_id = v_src
        AND ownership = 'owned'
        AND material = v_mat
        AND material_spec IS NOT DISTINCT FROM v_spec
        AND stock_class = v_class;
    IF v_wt > v_bal + 0.001 THEN
      RAISE EXCEPTION 'الوزن المطلوب للمادة (%) أكبر من المتاح في المصدر (% كغ)', v_mat, round(v_bal, 2);
    END IF;
    v_total := v_total + v_wt;
  END LOOP;

  SELECT full_name INTO v_actor FROM public.user_roles WHERE user_id = auth.uid() ORDER BY CASE WHEN role::text = 'admin' THEN 0 ELSE 1 END LIMIT 1;
  v_code := lpad((floor(random() * 900000) + 100000)::int::text, 6, '0');

  INSERT INTO public.warehouse_transfers (
    source_warehouse_id, destination_warehouse_id, items, total_weight,
    driver_name, vehicle_number, notes, created_by, created_by_name
  ) VALUES (
    v_src, p_dest, p_items, v_total,
    left(trim(coalesce(p_driver, '')), 120),
    left(trim(coalesce(p_vehicle, '')), 40),
    left(trim(coalesce(p_notes, '')), 1000),
    auth.uid(), coalesce(v_actor, 'مستخدم')
  ) RETURNING * INTO v_t;

  INSERT INTO public.warehouse_transfer_codes (transfer_id, code) VALUES (v_t.id, v_code);

  -- Save driver/vehicle into directory if provided
  IF trim(coalesce(p_driver, '')) <> '' THEN
    INSERT INTO public.directory_entries (kind, name) VALUES ('driver', left(trim(p_driver), 120)) ON CONFLICT (kind, name) DO NOTHING;
  END IF;
  IF trim(coalesce(p_vehicle, '')) <> '' THEN
    INSERT INTO public.directory_entries (kind, name) VALUES ('vehicle', left(trim(p_vehicle), 40)) ON CONFLICT (kind, name) DO NOTHING;
  END IF;

  INSERT INTO public.audit_logs (actor_id, actor_name, action, table_name, record_id, new_data)
  VALUES (auth.uid(), v_actor, 'إنشاء طلب مناقلة ' || v_t.transfer_code, 'warehouse_transfers', v_t.id::text, to_jsonb(v_t));

  RETURN jsonb_build_object(
    'id', v_t.id,
    'transfer_code', v_t.transfer_code,
    'verification_code', v_code,
    'total_weight', v_t.total_weight
  );
END $$;
REVOKE ALL ON FUNCTION public.create_warehouse_transfer(uuid, jsonb, text, text, text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_warehouse_transfer(uuid, jsonb, text, text, text, uuid) TO authenticated;

-- Source warehouse keeper or admin can view the OTP code while pending
CREATE OR REPLACE FUNCTION public.get_transfer_verification_code(p_id uuid)
RETURNS text LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE v_t public.warehouse_transfers; v_code text;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'يرجى تسجيل الدخول'; END IF;
  SELECT * INTO v_t FROM public.warehouse_transfers WHERE id = p_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'طلب المناقلة غير موجود'; END IF;
  IF NOT (public.has_role(auth.uid(), 'admin') OR (public.has_role(auth.uid(), 'keeper') AND public.current_warehouse() = v_t.source_warehouse_id)) THEN
    RAISE EXCEPTION 'رمز التحقق متاح للمستودع المصدر أو الإدارة فقط';
  END IF;
  IF v_t.status <> 'pending' THEN RETURN NULL; END IF;
  SELECT code INTO v_code FROM public.warehouse_transfer_codes WHERE transfer_id = p_id;
  RETURN v_code;
END $$;
REVOKE ALL ON FUNCTION public.get_transfer_verification_code(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_transfer_verification_code(uuid) TO authenticated;

-- Confirm transfer receipt using OTP code — atomically updates both warehouses' ledgers
CREATE OR REPLACE FUNCTION public.confirm_warehouse_transfer(p_id uuid, p_code text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_t public.warehouse_transfers;
  v_saved text;
  v_actor text;
  v_src_name text;
  v_dst_name text;
  v_item jsonb;
  v_mat text;
  v_spec text;
  v_class text;
  v_wt numeric;
  v_bal numeric;
BEGIN
  IF auth.uid() IS NULL OR NOT (public.has_role(auth.uid(), 'keeper') OR public.has_role(auth.uid(), 'admin')) THEN
    RAISE EXCEPTION 'لا تملك صلاحية تأكيد استلام المناقلة';
  END IF;

  SELECT * INTO v_t FROM public.warehouse_transfers WHERE id = p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'طلب المناقلة غير موجود'; END IF;
  IF NOT (public.has_role(auth.uid(), 'admin') OR public.current_warehouse() = v_t.destination_warehouse_id) THEN
    RAISE EXCEPTION 'تأكيد الاستلام متاح لمستودع الوجهة أو الإدارة فقط';
  END IF;
  IF v_t.status <> 'pending' THEN
    RAISE EXCEPTION 'لا يمكن تأكيد هذه المناقلة (الحالة: %)', v_t.status;
  END IF;

  SELECT code INTO v_saved FROM public.warehouse_transfer_codes WHERE transfer_id = p_id;
  IF v_saved IS NULL OR trim(coalesce(p_code, '')) <> v_saved THEN
    RAISE EXCEPTION 'رمز التحقق غير صحيح';
  END IF;

  -- Lock both warehouses in deterministic order to avoid deadlocks
  PERFORM 1 FROM public.warehouses WHERE id IN (v_t.source_warehouse_id, v_t.destination_warehouse_id) ORDER BY id FOR UPDATE;
  SELECT name INTO v_src_name FROM public.warehouses WHERE id = v_t.source_warehouse_id;
  SELECT name INTO v_dst_name FROM public.warehouses WHERE id = v_t.destination_warehouse_id;
  SELECT full_name INTO v_actor FROM public.user_roles WHERE user_id = auth.uid() ORDER BY CASE WHEN role::text = 'admin' THEN 0 ELSE 1 END LIMIT 1;

  FOR v_item IN SELECT value FROM jsonb_array_elements(v_t.items) LOOP
    v_mat := trim(coalesce(v_item->>'material', ''));
    v_spec := nullif(trim(coalesce(v_item->>'material_spec', '')), '');
    v_class := coalesce(nullif(trim(coalesce(v_item->>'stock_class', '')), ''), 'standard');
    v_wt := (v_item->>'weight')::numeric;

    SELECT coalesce(sum(CASE WHEN kind = 'import' THEN weight ELSE -weight END), 0)
      INTO v_bal
      FROM public.movements
      WHERE warehouse_id = v_t.source_warehouse_id
        AND ownership = 'owned'
        AND material = v_mat
        AND material_spec IS NOT DISTINCT FROM v_spec
        AND stock_class = v_class;
    IF v_wt > v_bal + 0.001 THEN
      RAISE EXCEPTION 'رصيد المصدر لم يعد كافياً للمادة (%) (المتوفر: % كغ)', v_mat, round(v_bal, 2);
    END IF;

    -- Export from source warehouse
    INSERT INTO public.movements (
      kind, ownership, weight, item_count, material, material_spec, stock_class,
      party_name, driver_name, vehicle_number, notes, warehouse_id,
      created_by, created_by_name, transfer_id
    ) VALUES (
      'export', 'owned', v_wt, 0, v_mat, v_spec, v_class,
      v_dst_name, nullif(v_t.driver_name, ''), nullif(v_t.vehicle_number, ''),
      concat_ws(' · ', 'مناقلة إلى ' || v_dst_name || ' (' || v_t.transfer_code || ')', nullif(v_t.notes, '')),
      v_t.source_warehouse_id, auth.uid(), coalesce(v_actor, 'مستخدم'), v_t.id
    );

    -- Import into destination warehouse
    INSERT INTO public.movements (
      kind, ownership, weight, item_count, material, material_spec, stock_class,
      party_name, driver_name, vehicle_number, notes, warehouse_id,
      created_by, created_by_name, transfer_id
    ) VALUES (
      'import', 'owned', v_wt, 0, v_mat, v_spec, v_class,
      v_src_name, nullif(v_t.driver_name, ''), nullif(v_t.vehicle_number, ''),
      concat_ws(' · ', 'استلام مناقلة من ' || v_src_name || ' (' || v_t.transfer_code || ')', nullif(v_t.notes, '')),
      v_t.destination_warehouse_id, auth.uid(), coalesce(v_actor, 'مستخدم'), v_t.id
    );
  END LOOP;

  UPDATE public.warehouse_transfers
     SET status = 'completed', completed_by = auth.uid(), completed_by_name = coalesce(v_actor, 'مستخدم'), completed_at = now()
   WHERE id = p_id
   RETURNING * INTO v_t;

  INSERT INTO public.audit_logs (actor_id, actor_name, action, table_name, record_id, new_data)
  VALUES (auth.uid(), v_actor, 'تأكيد استلام مناقلة ' || v_t.transfer_code, 'warehouse_transfers', v_t.id::text, to_jsonb(v_t));

  RETURN jsonb_build_object('id', v_t.id, 'transfer_code', v_t.transfer_code, 'status', v_t.status);
END $$;
REVOKE ALL ON FUNCTION public.confirm_warehouse_transfer(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.confirm_warehouse_transfer(uuid, text) TO authenticated;

-- Cancel pending transfer (source keeper or admin)
CREATE OR REPLACE FUNCTION public.cancel_warehouse_transfer(p_id uuid, p_reason text DEFAULT '')
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_t public.warehouse_transfers; v_actor text;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'يرجى تسجيل الدخول'; END IF;
  SELECT * INTO v_t FROM public.warehouse_transfers WHERE id = p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'طلب المناقلة غير موجود'; END IF;
  IF NOT (public.has_role(auth.uid(), 'admin') OR (public.has_role(auth.uid(), 'keeper') AND public.current_warehouse() = v_t.source_warehouse_id)) THEN
    RAISE EXCEPTION 'الإلغاء متاح للمستودع المصدر أو الإدارة فقط';
  END IF;
  IF v_t.status <> 'pending' THEN RAISE EXCEPTION 'لا يمكن إلغاء مناقلة غير معلّقة'; END IF;
  SELECT full_name INTO v_actor FROM public.user_roles WHERE user_id = auth.uid() ORDER BY CASE WHEN role::text = 'admin' THEN 0 ELSE 1 END LIMIT 1;
  UPDATE public.warehouse_transfers
     SET status = 'cancelled', cancelled_by = auth.uid(), cancelled_at = now(), cancel_reason = left(trim(coalesce(p_reason, '')), 500)
   WHERE id = p_id;
  INSERT INTO public.audit_logs (actor_id, actor_name, action, table_name, record_id, new_data)
  VALUES (auth.uid(), v_actor, 'إلغاء طلب مناقلة ' || v_t.transfer_code, 'warehouse_transfers', v_t.id::text, jsonb_build_object('reason', p_reason));
END $$;
REVOKE ALL ON FUNCTION public.cancel_warehouse_transfer(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.cancel_warehouse_transfer(uuid, text) TO authenticated;

-- 4. Improve invoice_from_exports: copy item_count -> quantity, inherit driver/vehicle if omitted, keep strict guards
CREATE OR REPLACE FUNCTION public.invoice_from_exports(
  p_ids uuid[],
  p_customer text,
  p_driver text DEFAULT NULL,
  p_vehicle text DEFAULT NULL
)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  ids uuid[]; n int; found int; wh_count int; wh_filled int; wh uuid;
  total numeric; bad int; billed int; inv public.invoices; actor text;
  v_driver text; v_vehicle text;
BEGIN
  IF auth.uid() IS NULL OR NOT (public.has_role(auth.uid(),'keeper') OR public.has_role(auth.uid(),'admin')) THEN
    RAISE EXCEPTION 'غير مصرح';
  END IF;
  IF coalesce(trim(p_customer),'')='' THEN RAISE EXCEPTION 'أدخل اسم العميل'; END IF;
  SELECT array_agg(DISTINCT x) INTO ids FROM unnest(p_ids) x WHERE x IS NOT NULL;
  n := coalesce(cardinality(ids),0);
  IF n=0 THEN RAISE EXCEPTION 'حدد حركة صادر واحدة على الأقل'; END IF;
  IF n>100 THEN RAISE EXCEPTION 'الحد الأقصى 100 حركة في الفاتورة'; END IF;
  PERFORM 1 FROM public.movements WHERE id=ANY(ids) ORDER BY id FOR UPDATE;
  SELECT count(*), count(DISTINCT warehouse_id), count(warehouse_id), (array_agg(warehouse_id))[1], coalesce(sum(weight),0),
         count(*) FILTER (WHERE kind<>'export' OR rolling_job_id IS NOT NULL OR stock_class='scrap' OR return_of IS NOT NULL),
         count(*) FILTER (WHERE invoice_number IS NOT NULL)
    INTO found, wh_count, wh_filled, wh, total, bad, billed
    FROM public.movements WHERE id=ANY(ids);
  IF found<>n OR bad>0 THEN RAISE EXCEPTION 'يمكن فوترة حركات الصادر فقط'; END IF;
  IF wh_count<>1 OR wh_filled<>n THEN RAISE EXCEPTION 'الحركات المحددة ليست من مستودع واحد'; END IF;
  IF NOT public.can_see_warehouse(wh) THEN RAISE EXCEPTION 'غير مصرح بهذا المستودع'; END IF;
  IF billed>0 THEN RAISE EXCEPTION 'بعض الحركات المحددة لها فاتورة مسبقاً'; END IF;

  v_driver := nullif(left(trim(coalesce(p_driver,'')),120),'');
  v_vehicle := nullif(left(trim(coalesce(p_vehicle,'')),40),'');
  IF v_driver IS NULL THEN
    SELECT nullif(trim(m.driver_name),'') INTO v_driver FROM public.movements m WHERE m.id=ANY(ids) AND coalesce(trim(m.driver_name),'')<>'' LIMIT 1;
  END IF;
  IF v_vehicle IS NULL THEN
    SELECT nullif(trim(m.vehicle_number),'') INTO v_vehicle FROM public.movements m WHERE m.id=ANY(ids) AND coalesce(trim(m.vehicle_number),'')<>'' LIMIT 1;
  END IF;

  SELECT r.full_name INTO actor FROM public.user_roles r WHERE r.user_id=auth.uid() AND r.full_name IS NOT NULL LIMIT 1;
  INSERT INTO public.invoices(customer_name, driver_name, vehicle_number, total, created_by, created_by_name, warehouse_id)
  VALUES(left(trim(p_customer),120), v_driver, v_vehicle, total, auth.uid(), actor, wh)
  RETURNING * INTO inv;

  INSERT INTO public.invoice_items(invoice_id, material, material_spec, weight, quantity, created_at)
  SELECT inv.id, m.material, m.material_spec, m.weight, NULLIF(m.item_count, 0),
         inv.created_at + (row_number() OVER (ORDER BY m.created_at, m.id)) * interval '1 microsecond'
  FROM public.movements m WHERE m.id=ANY(ids);

  UPDATE public.movements SET invoice_number=inv.invoice_number WHERE id=ANY(ids);

  -- Save recurring customer/driver/vehicle names into directory
  INSERT INTO public.directory_entries (kind, name) VALUES ('customer', left(trim(p_customer), 120)) ON CONFLICT (kind, name) DO NOTHING;
  IF v_driver IS NOT NULL THEN
    INSERT INTO public.directory_entries (kind, name) VALUES ('driver', v_driver) ON CONFLICT (kind, name) DO NOTHING;
  END IF;
  IF v_vehicle IS NOT NULL THEN
    INSERT INTO public.directory_entries (kind, name) VALUES ('vehicle', v_vehicle) ON CONFLICT (kind, name) DO NOTHING;
  END IF;

  RETURN inv.id;
END $$;
REVOKE ALL ON FUNCTION public.invoice_from_exports(uuid[],text,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.invoice_from_exports(uuid[],text,text,text) TO authenticated;
