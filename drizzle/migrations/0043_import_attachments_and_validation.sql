-- 1. Enforce mandatory supplier on imports, and driver + vehicle on BOTH direct imports and exports
CREATE OR REPLACE FUNCTION public.guard_import_transport()
RETURNS trigger LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
  IF NEW.rolling_job_id IS NULL
     AND NEW.stock_class <> 'scrap'
     AND NEW.return_of IS NULL
     AND NEW.transfer_id IS NULL THEN
    IF NEW.kind = 'import' AND coalesce(trim(NEW.party_name), '') = '' THEN
      RAISE EXCEPTION 'اسم المورّد إلزامي عند تسجيل أي عملية استيراد';
    END IF;
    IF NEW.kind IN ('import', 'export') THEN
      IF coalesce(trim(NEW.driver_name), '') = '' THEN
        RAISE EXCEPTION 'اسم السائق إلزامي';
      END IF;
      IF coalesce(trim(NEW.vehicle_number), '') = '' THEN
        RAISE EXCEPTION 'رقم المركبة / السيارة إلزامي';
      END IF;
    END IF;
  END IF;
  RETURN NEW;
END $$;

-- 2. Import attachment batches ("إرفاق") sent automatically to Accountant's Vehicle Report
CREATE TABLE IF NOT EXISTS public.import_attachment_batches (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  batch_code text NOT NULL UNIQUE DEFAULT ('AT' || nextval('public.qr_seq')::text),
  warehouse_id uuid NOT NULL REFERENCES public.warehouses(id),
  movement_ids uuid[] NOT NULL,
  total_weight numeric NOT NULL DEFAULT 0 CHECK (total_weight >= 0),
  driver_name text NOT NULL DEFAULT '',
  vehicle_number text NOT NULL DEFAULT '',
  notes text NOT NULL DEFAULT '',
  images jsonb NOT NULL DEFAULT '[]'::jsonb,
  created_by uuid NOT NULL,
  created_by_name text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now(),
  reviewed boolean NOT NULL DEFAULT false,
  reviewed_by uuid,
  reviewed_by_name text,
  reviewed_at timestamptz
);
CREATE INDEX IF NOT EXISTS import_attachment_batches_wh_idx ON public.import_attachment_batches(warehouse_id, created_at DESC);

ALTER TABLE public.import_attachment_batches ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.import_attachment_batches FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.import_attachment_batches TO authenticated;
GRANT ALL ON TABLE public.import_attachment_batches TO service_role;

CREATE POLICY "import batches read" ON public.import_attachment_batches
  FOR SELECT TO authenticated
  USING (public.can_see_warehouse(warehouse_id));

-- Atomic RPC to create an attachment batch linked to one or more import movements
CREATE OR REPLACE FUNCTION public.create_import_attachment_batch(
  p_ids uuid[],
  p_images jsonb,
  p_driver text DEFAULT NULL,
  p_vehicle text DEFAULT NULL,
  p_notes text DEFAULT ''
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_ids uuid[]; v_n int; v_found int; v_wh_count int; v_wh uuid; v_bad int; v_total numeric;
  v_driver text; v_vehicle text; v_actor text; v_row public.import_attachment_batches;
BEGIN
  IF auth.uid() IS NULL OR NOT (public.has_role(auth.uid(), 'keeper') OR public.has_role(auth.uid(), 'admin')) THEN
    RAISE EXCEPTION 'إرفاق المستندات متاح لأمين المستودع أو الإدارة فقط';
  END IF;
  SELECT array_agg(DISTINCT x) INTO v_ids FROM unnest(p_ids) x WHERE x IS NOT NULL;
  v_n := coalesce(cardinality(v_ids), 0);
  IF v_n = 0 THEN RAISE EXCEPTION 'حدد حركة وارد واحدة على الأقل'; END IF;
  IF v_n > 100 THEN RAISE EXCEPTION 'الحد الأقصى 100 حركة في الدفعة الواحدة'; END IF;
  IF jsonb_typeof(p_images) IS DISTINCT FROM 'array' OR jsonb_array_length(p_images) = 0 THEN
    RAISE EXCEPTION 'ارفع صورة واحدة على الأقل';
  END IF;
  IF jsonb_array_length(p_images) > 20 THEN
    RAISE EXCEPTION 'الحد الأقصى 20 صورة في الدفعة';
  END IF;

  SELECT count(*), count(DISTINCT warehouse_id), (array_agg(warehouse_id))[1], coalesce(sum(weight), 0),
         count(*) FILTER (WHERE kind <> 'import' OR rolling_job_id IS NOT NULL OR stock_class = 'scrap')
    INTO v_found, v_wh_count, v_wh, v_total, v_bad
    FROM public.movements WHERE id = ANY(v_ids);

  IF v_found <> v_n OR v_bad > 0 THEN
    RAISE EXCEPTION 'يمكن إرفاق المستندات بحركات الوارد فقط';
  END IF;
  IF v_wh_count <> 1 OR v_wh IS NULL THEN
    RAISE EXCEPTION 'يجب أن تكون كل الحركات المحددة من نفس المستودع';
  END IF;
  IF NOT public.can_see_warehouse(v_wh) THEN
    RAISE EXCEPTION 'غير مصرح بهذا المستودع';
  END IF;

  v_driver := nullif(left(trim(coalesce(p_driver, '')), 120), '');
  v_vehicle := nullif(left(trim(coalesce(p_vehicle, '')), 40), '');
  IF v_driver IS NULL THEN
    SELECT nullif(trim(driver_name), '') INTO v_driver FROM public.movements WHERE id = ANY(v_ids) AND coalesce(trim(driver_name), '') <> '' LIMIT 1;
  END IF;
  IF v_vehicle IS NULL THEN
    SELECT nullif(trim(vehicle_number), '') INTO v_vehicle FROM public.movements WHERE id = ANY(v_ids) AND coalesce(trim(vehicle_number), '') <> '' LIMIT 1;
  END IF;

  SELECT full_name INTO v_actor FROM public.user_roles WHERE user_id = auth.uid() ORDER BY CASE WHEN role::text = 'admin' THEN 0 ELSE 1 END LIMIT 1;

  INSERT INTO public.import_attachment_batches (
    warehouse_id, movement_ids, total_weight, driver_name, vehicle_number, notes, images, created_by, created_by_name
  ) VALUES (
    v_wh, v_ids, v_total, coalesce(v_driver, ''), coalesce(v_vehicle, ''),
    left(trim(coalesce(p_notes, '')), 1000), p_images, auth.uid(), coalesce(v_actor, 'مستخدم')
  ) RETURNING * INTO v_row;

  INSERT INTO public.audit_logs (actor_id, actor_name, action, table_name, record_id, new_data)
  VALUES (auth.uid(), v_actor, 'إرفاق مستندات وارد ' || v_row.batch_code, 'import_attachment_batches', v_row.id::text, to_jsonb(v_row));

  RETURN to_jsonb(v_row);
END $$;
REVOKE ALL ON FUNCTION public.create_import_attachment_batch(uuid[], jsonb, text, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_import_attachment_batch(uuid[], jsonb, text, text, text) TO authenticated;

-- Accountant reviews/verifies an attachment batch
CREATE OR REPLACE FUNCTION public.set_attachment_batch_reviewed(p_id uuid, p_reviewed boolean)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_row public.import_attachment_batches; v_actor text;
BEGIN
  IF public.has_role(auth.uid(), 'admin') THEN NULL;
  ELSIF public.has_role(auth.uid(), 'accountant') AND p_reviewed THEN NULL;
  ELSE RAISE EXCEPTION 'التأكيد للمحاسبة، وإلغاء التأكيد للإدارة فقط'; END IF;

  SELECT * INTO v_row FROM public.import_attachment_batches WHERE id = p_id FOR UPDATE;
  IF NOT FOUND OR NOT public.can_see_warehouse(v_row.warehouse_id) THEN
    RAISE EXCEPTION 'الدفعة غير متاحة في مستودعك';
  END IF;
  SELECT full_name INTO v_actor FROM public.user_roles WHERE user_id = auth.uid() ORDER BY CASE WHEN role::text = 'admin' THEN 0 ELSE 1 END LIMIT 1;

  UPDATE public.import_attachment_batches
     SET reviewed = p_reviewed,
         reviewed_by = CASE WHEN p_reviewed THEN auth.uid() END,
         reviewed_by_name = CASE WHEN p_reviewed THEN coalesce(v_actor, 'المحاسب') END,
         reviewed_at = CASE WHEN p_reviewed THEN now() END
   WHERE id = p_id
     AND (public.has_role(auth.uid(), 'admin') OR NOT reviewed);
END $$;
REVOKE ALL ON FUNCTION public.set_attachment_batch_reviewed(uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_attachment_batch_reviewed(uuid, boolean) TO authenticated;
