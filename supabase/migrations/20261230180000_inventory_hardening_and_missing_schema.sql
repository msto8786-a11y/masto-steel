-- ============================================================================
-- Masto Steel: Inventory Hardening, Missing Schema Parity, Performance Indexes,
-- Atomic Export Balance Guard Trigger, and Type-Preserving commit_rolling RPC.
-- Safe & idempotent: can be applied cleanly on existing or fresh databases.
-- ============================================================================

-- 1. Missing columns on movements & invoices
ALTER TABLE public.movements
  ADD COLUMN IF NOT EXISTS driver_name text,
  ADD COLUMN IF NOT EXISTS vehicle_number text,
  ADD COLUMN IF NOT EXISTS transfer_id uuid,
  ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();

ALTER TABLE public.invoices
  ADD COLUMN IF NOT EXISTS priced_by_name text;

CREATE OR REPLACE FUNCTION public.touch_movements_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_movements_updated_at ON public.movements;
CREATE TRIGGER trg_movements_updated_at
  BEFORE UPDATE ON public.movements
  FOR EACH ROW
  EXECUTE FUNCTION public.touch_movements_updated_at();

-- 2. Missing tables (with RLS + staff/warehouse protection)
CREATE TABLE IF NOT EXISTS public.directory_entries (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  kind text NOT NULL CHECK (kind IN ('customer', 'supplier', 'driver', 'vehicle')),
  name text NOT NULL,
  phone text NOT NULL DEFAULT '',
  notes text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.directory_entries ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'directory_entries' AND policyname = 'directory_entries_staff_select'
  ) THEN
    CREATE POLICY directory_entries_staff_select ON public.directory_entries
      FOR SELECT TO authenticated USING (public.is_staff(auth.uid()));
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'directory_entries' AND policyname = 'directory_entries_staff_insert'
  ) THEN
    CREATE POLICY directory_entries_staff_insert ON public.directory_entries
      FOR INSERT TO authenticated WITH CHECK (public.is_staff(auth.uid()));
  END IF;
END $$;

CREATE TABLE IF NOT EXISTS public.warehouse_transfers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  transfer_code text,
  source_warehouse_id uuid NOT NULL REFERENCES public.warehouses(id) ON DELETE RESTRICT,
  destination_warehouse_id uuid NOT NULL REFERENCES public.warehouses(id) ON DELETE RESTRICT,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'completed', 'cancelled')),
  verification_code text,
  items jsonb NOT NULL DEFAULT '[]'::jsonb,
  total_weight numeric NOT NULL DEFAULT 0,
  driver_name text NOT NULL DEFAULT '',
  vehicle_number text NOT NULL DEFAULT '',
  notes text NOT NULL DEFAULT '',
  created_by uuid,
  created_by_name text,
  confirmed_by uuid,
  confirmed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.warehouse_transfers ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'warehouse_transfers' AND policyname = 'warehouse_transfers_staff_select'
  ) THEN
    CREATE POLICY warehouse_transfers_staff_select ON public.warehouse_transfers
      FOR SELECT TO authenticated
      USING (
        public.is_staff(auth.uid())
        AND (
          public.can_see_warehouse(source_warehouse_id)
          OR public.can_see_warehouse(destination_warehouse_id)
        )
      );
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'warehouse_transfers' AND policyname = 'warehouse_transfers_staff_insert'
  ) THEN
    CREATE POLICY warehouse_transfers_staff_insert ON public.warehouse_transfers
      FOR INSERT TO authenticated
      WITH CHECK (
        public.is_staff(auth.uid())
        AND public.can_see_warehouse(source_warehouse_id)
      );
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'warehouse_transfers' AND policyname = 'warehouse_transfers_staff_update'
  ) THEN
    CREATE POLICY warehouse_transfers_staff_update ON public.warehouse_transfers
      FOR UPDATE TO authenticated
      USING (
        public.is_staff(auth.uid())
        AND (
          public.can_see_warehouse(source_warehouse_id)
          OR public.can_see_warehouse(destination_warehouse_id)
        )
      );
  END IF;
END $$;

CREATE TABLE IF NOT EXISTS public.import_attachment_batches (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  batch_code text,
  warehouse_id uuid NOT NULL REFERENCES public.warehouses(id) ON DELETE RESTRICT,
  movement_ids jsonb NOT NULL DEFAULT '[]'::jsonb,
  total_weight numeric NOT NULL DEFAULT 0,
  driver_name text NOT NULL DEFAULT '',
  vehicle_number text NOT NULL DEFAULT '',
  notes text NOT NULL DEFAULT '',
  images jsonb NOT NULL DEFAULT '[]'::jsonb,
  reviewed boolean NOT NULL DEFAULT false,
  created_by uuid,
  created_by_name text NOT NULL DEFAULT '',
  reviewed_by uuid,
  reviewed_by_name text,
  reviewed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.import_attachment_batches ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'import_attachment_batches' AND policyname = 'import_attachment_batches_staff_select'
  ) THEN
    CREATE POLICY import_attachment_batches_staff_select ON public.import_attachment_batches
      FOR SELECT TO authenticated
      USING (public.is_staff(auth.uid()) AND public.can_see_warehouse(warehouse_id));
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'import_attachment_batches' AND policyname = 'import_attachment_batches_staff_insert'
  ) THEN
    CREATE POLICY import_attachment_batches_staff_insert ON public.import_attachment_batches
      FOR INSERT TO authenticated
      WITH CHECK (public.is_staff(auth.uid()) AND public.can_see_warehouse(warehouse_id));
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'import_attachment_batches' AND policyname = 'import_attachment_batches_staff_update'
  ) THEN
    CREATE POLICY import_attachment_batches_staff_update ON public.import_attachment_batches
      FOR UPDATE TO authenticated
      USING (public.is_staff(auth.uid()) AND public.can_see_warehouse(warehouse_id));
  END IF;
END $$;

CREATE TABLE IF NOT EXISTS public.import_purchase_prices (
  movement_id uuid PRIMARY KEY REFERENCES public.movements(id) ON DELETE RESTRICT,
  unit_price numeric NOT NULL DEFAULT 0 CHECK (unit_price >= 0),
  total_cost numeric NOT NULL DEFAULT 0 CHECK (total_cost >= 0),
  notes text NOT NULL DEFAULT '',
  priced_by uuid,
  priced_by_name text NOT NULL DEFAULT '',
  priced_at timestamptz NOT NULL DEFAULT now(),
  verified boolean NOT NULL DEFAULT false,
  verified_by uuid,
  verified_by_name text,
  verified_at timestamptz
);
ALTER TABLE public.import_purchase_prices ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'import_purchase_prices' AND policyname = 'import_purchase_prices_price_roles_select'
  ) THEN
    CREATE POLICY import_purchase_prices_price_roles_select ON public.import_purchase_prices
      FOR SELECT TO authenticated
      USING (
        public.has_role(auth.uid(), 'admin'::public.app_role)
        OR public.has_role(auth.uid(), 'manager'::public.app_role)
        OR public.has_role(auth.uid(), 'accountant'::public.app_role)
        OR public.has_role(auth.uid(), 'modifier'::public.app_role)
      );
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'import_purchase_prices' AND policyname = 'import_purchase_prices_price_roles_insert'
  ) THEN
    CREATE POLICY import_purchase_prices_price_roles_insert ON public.import_purchase_prices
      FOR INSERT TO authenticated
      WITH CHECK (
        public.has_role(auth.uid(), 'admin'::public.app_role)
        OR public.has_role(auth.uid(), 'manager'::public.app_role)
        OR public.has_role(auth.uid(), 'accountant'::public.app_role)
      );
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'import_purchase_prices' AND policyname = 'import_purchase_prices_price_roles_update'
  ) THEN
    CREATE POLICY import_purchase_prices_price_roles_update ON public.import_purchase_prices
      FOR UPDATE TO authenticated
      USING (
        public.has_role(auth.uid(), 'admin'::public.app_role)
        OR public.has_role(auth.uid(), 'manager'::public.app_role)
        OR public.has_role(auth.uid(), 'accountant'::public.app_role)
      );
  END IF;
END $$;

-- 3. Performance Indexes for Inventory, Coils, Rolling, Returns, and Pagination
CREATE INDEX IF NOT EXISTS idx_movements_inventory_scope
  ON public.movements (warehouse_id, ownership, stock_class, created_at DESC, id DESC);

CREATE INDEX IF NOT EXISTS idx_movements_source_movement_id
  ON public.movements (source_movement_id)
  WHERE source_movement_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_movements_rolling_job_id
  ON public.movements (rolling_job_id)
  WHERE rolling_job_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_movements_return_of
  ON public.movements (return_of)
  WHERE return_of IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_movements_transfer_id
  ON public.movements (transfer_id)
  WHERE transfer_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_rolling_jobs_wh_created
  ON public.rolling_jobs (warehouse_id, created_at DESC, id DESC);

CREATE INDEX IF NOT EXISTS idx_customer_coil_orders_wh_status
  ON public.customer_coil_orders (warehouse_id, status, created_at DESC);

-- 4. Canonical steel material & spec helpers (matches Flutter & Web 100%)
CREATE OR REPLACE FUNCTION public.canonical_steel_material(_material text, _stock_class text DEFAULT 'standard')
RETURNS text
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  clean text := btrim(COALESCE(_material, ''));
  cls text := lower(btrim(COALESCE(_stock_class, 'standard')));
BEGIN
  IF cls IN ('sheets', 'sheet') THEN
    IF clean IN ('رول حديد', 'رول', 'لوح مدرفل', 'لوح (رول حديد)') THEN
      RETURN 'رول';
    END IF;
    IF clean IN ('لوح حديد', 'لوح') THEN
      RETURN 'لوح';
    END IF;
    RETURN clean;
  END IF;
  IF clean IN ('رول حديد', 'رول') THEN
    RETURN 'رول';
  END IF;
  IF clean IN ('لوح حديد', 'لوح') THEN
    RETURN 'لوح';
  END IF;
  RETURN clean;
END;
$$;

CREATE OR REPLACE FUNCTION public.normalize_steel_type(_raw text)
RETURNS text
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  clean text := btrim(COALESCE(_raw, ''));
BEGIN
  IF clean IN ('مزيّت', 'مزيت') THEN
    RETURN 'زيات';
  END IF;
  IF clean = 'محجر' THEN
    RETURN 'محجّر';
  END IF;
  RETURN clean;
END;
$$;

CREATE OR REPLACE FUNCTION public.canonical_steel_spec(_spec text)
RETURNS text
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  clean text := btrim(COALESCE(_spec, ''));
  first_part text;
  rest_part text;
  sep_pos int;
BEGIN
  IF clean = '' THEN
    RETURN '';
  END IF;
  sep_pos := strpos(clean, '·');
  IF sep_pos > 1 THEN
    first_part := btrim(substr(clean, 1, sep_pos - 1));
    rest_part := btrim(substr(clean, sep_pos + 1));
    IF first_part <> '' AND first_part !~ '^[0-9]+(\.[0-9]+)?\s*[×xX*]' THEN
      RETURN public.normalize_steel_type(first_part) || ' · ' || rest_part;
    END IF;
  END IF;
  RETURN clean;
END;
$$;

-- 5. Atomic BEFORE INSERT Trigger preventing negative inventory on direct exports
--    Works transparently for both Flutter and Web without breaking existing inserts.
CREATE OR REPLACE FUNCTION public.guard_movement_export_balance()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cls text := lower(btrim(COALESCE(NEW.stock_class, 'standard')));
  v_canon_mat text := public.canonical_steel_material(NEW.material, v_cls);
  v_canon_spec text := public.canonical_steel_spec(NEW.material_spec);
  v_lock_key text;
  v_source_weight numeric;
  v_consumed numeric;
  v_returned numeric;
  v_available numeric;
BEGIN
  -- Only guard direct company-owned operational exports (rolling RPC already holds row lock)
  IF NEW.kind <> 'export' THEN
    RETURN NEW;
  END IF;
  IF NEW.ownership <> 'owned' OR v_cls = 'scrap' OR NEW.rolling_job_id IS NOT NULL THEN
    RETURN NEW;
  END IF;
  IF NEW.weight IS NULL OR NEW.weight <= 0 THEN
    RAISE EXCEPTION 'الوزن الصادر يجب أن يكون أكبر من الصفر';
  END IF;

  -- Case A: Export linked to a specific coil (source_movement_id)
  IF NEW.source_movement_id IS NOT NULL THEN
    PERFORM pg_advisory_xact_lock(hashtext('masto_coil:' || NEW.source_movement_id::text));

    SELECT m.weight
      INTO v_source_weight
      FROM public.movements m
     WHERE m.id = NEW.source_movement_id
       AND m.kind = 'import'
       AND m.ownership = 'owned'
       AND COALESCE(m.stock_class, 'standard') <> 'scrap'
       AND (NEW.warehouse_id IS NULL OR m.warehouse_id = NEW.warehouse_id)
       FOR UPDATE;

    IF v_source_weight IS NULL THEN
      RAISE EXCEPTION 'الرولة المصدر غير موجودة أو لا تتبع لهذا المستودع';
    END IF;

    SELECT COALESCE(SUM(e.weight), 0)
      INTO v_consumed
      FROM public.movements e
     WHERE e.kind = 'export'
       AND e.ownership = 'owned'
       AND e.source_movement_id = NEW.source_movement_id;

    SELECT COALESCE(SUM(r.weight), 0)
      INTO v_returned
      FROM public.movements r
      JOIN public.movements e ON e.id = r.return_of
     WHERE r.kind = 'import'
       AND r.ownership = 'owned'
       AND e.source_movement_id = NEW.source_movement_id;

    v_available := GREATEST(0, v_source_weight - GREATEST(0, v_consumed - v_returned));
    IF NEW.weight > v_available + 0.001 THEN
      RAISE EXCEPTION 'الوزن الصادر (%) أكبر من المتبقي على الرولة (%) كغ', NEW.weight, round(v_available::numeric, 2);
    END IF;
    RETURN NEW;
  END IF;

  -- Case B: General warehouse stock bucket export (sheets, bars, legacy unlinked coil export)
  v_lock_key := 'masto_stock:' || COALESCE(NEW.warehouse_id::text, '') || '|' || v_canon_mat || '|' || v_canon_spec || '|' || v_cls;
  PERFORM pg_advisory_xact_lock(hashtext(v_lock_key));

  SELECT COALESCE(SUM(CASE WHEN m.kind = 'import' THEN m.weight ELSE -m.weight END), 0)
    INTO v_available
    FROM public.movements m
   WHERE m.ownership = 'owned'
     AND COALESCE(m.stock_class, 'standard') <> 'scrap'
     AND (NEW.warehouse_id IS NULL OR m.warehouse_id = NEW.warehouse_id)
     AND lower(btrim(COALESCE(m.stock_class, 'standard'))) = v_cls
     AND public.canonical_steel_material(m.material, m.stock_class) = v_canon_mat
     AND public.canonical_steel_spec(m.material_spec) = v_canon_spec;

  IF NEW.weight > v_available + 0.001 THEN
    RAISE EXCEPTION 'الوزن الصادر (%) أكبر من الرصيد المتوفر في المستودع (% كغ)', NEW.weight, round(GREATEST(0, v_available)::numeric, 2);
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_guard_movement_export_balance ON public.movements;
CREATE TRIGGER trg_guard_movement_export_balance
  BEFORE INSERT ON public.movements
  FOR EACH ROW
  EXECUTE FUNCTION public.guard_movement_export_balance();

-- 6. Updated atomic commit_rolling RPC preserving source coil type (محجّر / زيات / أسود / مخصّص)
--    inside each generated rolled sheet's material_spec.
CREATE OR REPLACE FUNCTION public.commit_rolling(
  p_source uuid,
  p_mode text,
  p_consumed numeric,
  p_scrap numeric,
  p_scrap_notes text,
  p_rows jsonb,
  p_request uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_actor_name text;
  v_existing_job public.rolling_jobs%ROWTYPE;
  v_source public.movements%ROWTYPE;
  v_consumed_so_far numeric := 0;
  v_returned_so_far numeric := 0;
  v_available numeric := 0;
  v_output_sum numeric := 0;
  v_remaining numeric := 0;
  v_job_id uuid;
  v_row jsonb;
  v_sheet_w numeric;
  v_sheet_cnt int;
  v_th text;
  v_wd text;
  v_ln text;
  v_coil_type text := '';
  v_sep_pos int;
  v_first_part text;
  v_dims_spec text;
  v_sheet_spec text;
  v_out_mov_id uuid;
  v_sheet_qr text;
  v_idx int := 0;
  v_labels jsonb := '[]'::jsonb;
BEGIN
  IF v_uid IS NULL OR NOT public.is_staff(v_uid) THEN
    RAISE EXCEPTION 'غير مصرّح بتنفيذ عملية الدرفلة';
  END IF;

  -- Idempotency: return existing job if p_request was already committed
  IF p_request IS NOT NULL THEN
    SELECT * INTO v_existing_job FROM public.rolling_jobs WHERE request_id = p_request LIMIT 1;
    IF FOUND THEN
      SELECT COALESCE(
        jsonb_agg(
          jsonb_build_object(
            'qr_code', m.qr_code,
            'material', m.material,
            'material_spec', m.material_spec,
            'weight', m.weight,
            'item_count', m.item_count,
            'stock_class', m.stock_class
          ) ORDER BY m.created_at ASC
        ),
        '[]'::jsonb
      )
      INTO v_labels
      FROM public.movements m
      WHERE m.rolling_job_id = v_existing_job.id
        AND m.kind = 'import'
        AND m.stock_class = 'sheets';

      RETURN jsonb_build_object(
        'ok', true,
        'idempotent', true,
        'job_id', v_existing_job.id,
        'remaining_weight', v_existing_job.remaining_weight,
        'labels', v_labels
      );
    END IF;
  END IF;

  -- Lock source coil row to prevent concurrent over-consumption
  SELECT * INTO v_source
    FROM public.movements
   WHERE id = p_source
     AND kind = 'import'
     AND ownership = 'owned'
     AND COALESCE(stock_class, 'standard') <> 'scrap'
     FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'الرول المصدر غير موجود أو غير صالح للدرفلة';
  END IF;

  IF NOT public.can_see_warehouse(v_source.warehouse_id) THEN
    RAISE EXCEPTION 'لا تملك صلاحية على مستودع هذا الرول';
  END IF;

  IF p_mode NOT IN ('partial', 'full') THEN
    RAISE EXCEPTION 'نوع الدرفلة غير صالح';
  END IF;
  IF p_scrap IS NULL OR p_scrap < 0 THEN
    RAISE EXCEPTION 'وزن الهالك غير صالح';
  END IF;
  IF p_rows IS NULL OR jsonb_typeof(p_rows) <> 'array' OR jsonb_array_length(p_rows) = 0 THEN
    RAISE EXCEPTION 'يجب إدخال بند واحد على الأقل للألواح الناتجة';
  END IF;

  SELECT COALESCE(SUM(e.weight), 0)
    INTO v_consumed_so_far
    FROM public.movements e
   WHERE e.kind = 'export'
     AND e.ownership = 'owned'
     AND e.source_movement_id = v_source.id;

  SELECT COALESCE(SUM(r.weight), 0)
    INTO v_returned_so_far
    FROM public.movements r
    JOIN public.movements e ON e.id = r.return_of
   WHERE r.kind = 'import'
     AND r.ownership = 'owned'
     AND e.source_movement_id = v_source.id;

  v_available := GREATEST(0, v_source.weight - GREATEST(0, v_consumed_so_far - v_returned_so_far));

  SELECT COALESCE(SUM(COALESCE((elem->>'weight_kg')::numeric, 0)), 0)
    INTO v_output_sum
    FROM jsonb_array_elements(p_rows) elem;

  IF v_output_sum <= 0 THEN
    RAISE EXCEPTION 'مجموع أوزان الألواح الناتجة يجب أن يكون أكبر من الصفر';
  END IF;
  IF abs((v_output_sum + p_scrap) - p_consumed) > 0.05 THEN
    RAISE EXCEPTION 'الوزن المستهلك (%) لا يطابق مجموع الألواح (%) + الهالك (%)', p_consumed, v_output_sum, p_scrap;
  END IF;
  IF p_consumed > v_available + 0.01 THEN
    RAISE EXCEPTION 'الوزن المستهلك (%) أكبر من المتاح على الرول (% كغ)', p_consumed, round(v_available::numeric, 2);
  END IF;
  IF p_mode = 'full' AND abs(v_available - p_consumed) > 0.05 THEN
    RAISE EXCEPTION 'في الدرفلة الكاملة يجب استهلاك كامل الرصيد المتاح (% كغ)', round(v_available::numeric, 2);
  END IF;

  v_remaining := GREATEST(0, v_available - p_consumed);

  -- Extract steel type (محجّر / زيات / أسود / custom) from source coil material_spec
  IF COALESCE(btrim(v_source.material_spec), '') <> '' THEN
    v_sep_pos := strpos(v_source.material_spec, '·');
    IF v_sep_pos > 1 THEN
      v_first_part := btrim(substr(v_source.material_spec, 1, v_sep_pos - 1));
      IF v_first_part <> '' AND v_first_part !~ '^[0-9]+(\.[0-9]+)?\s*[×xX*]' THEN
        v_coil_type := public.normalize_steel_type(v_first_part);
      END IF;
    END IF;
  END IF;

  SELECT full_name INTO v_actor_name FROM public.user_roles WHERE user_id = v_uid LIMIT 1;

  INSERT INTO public.rolling_jobs (
    movement_id, qr_code, warehouse_id, mode,
    consumed_weight, output_weight, remaining_weight,
    scrap_weight, scrap_notes, request_id,
    created_by, created_by_name
  ) VALUES (
    v_source.id, v_source.qr_code, v_source.warehouse_id, p_mode,
    p_consumed, v_output_sum, v_remaining,
    p_scrap, COALESCE(p_scrap_notes, ''), p_request,
    v_uid, COALESCE(v_actor_name, '')
  )
  RETURNING id INTO v_job_id;

  -- Linked coil consumption movement (keeps remainder on original coil QR)
  INSERT INTO public.movements (
    qr_code, kind, ownership, stock_class, weight, item_count,
    material, material_spec, warehouse_id,
    rolling_job_id, source_movement_id, created_by, created_by_name, notes
  ) VALUES (
    v_source.qr_code || '-R-' || substr(v_job_id::text, 1, 6),
    'export', 'owned', COALESCE(v_source.stock_class, 'standard'), p_consumed, 0,
    v_source.material, v_source.material_spec, v_source.warehouse_id,
    v_job_id, v_source.id, v_uid, v_actor_name,
    CASE WHEN p_mode = 'full' THEN 'درفلة كاملة' ELSE 'درفلة جزئية' END
  );

  -- Linked rolled sheet incoming movements + rolling_sheets rows
  FOR v_row IN SELECT * FROM jsonb_array_elements(p_rows)
  LOOP
    v_idx := v_idx + 1;
    v_sheet_w := COALESCE((v_row->>'weight_kg')::numeric, 0);
    v_sheet_cnt := COALESCE(NULLIF(v_row->>'sheet_count', '')::int, 0);
    v_th := btrim(COALESCE(v_row->>'thickness_mm', ''));
    v_wd := btrim(COALESCE(v_row->>'width_cm', ''));
    v_ln := btrim(COALESCE(v_row->>'length_cm', ''));
    v_dims_spec := v_th || '×' || v_wd || '×' || v_ln;
    v_sheet_spec := CASE WHEN v_coil_type <> '' THEN v_coil_type || ' · ' || v_dims_spec ELSE v_dims_spec END;
    v_sheet_qr := 'SH-R-' || substr(v_job_id::text, 1, 6) || '-' || v_idx;

    INSERT INTO public.movements (
      qr_code, kind, ownership, stock_class, weight, item_count,
      material, material_spec, warehouse_id,
      rolling_job_id, created_by, created_by_name, notes
    ) VALUES (
      v_sheet_qr, 'import', 'owned', 'sheets', v_sheet_w, v_sheet_cnt,
      v_source.material, v_sheet_spec, v_source.warehouse_id,
      v_job_id, v_uid, v_actor_name, 'ناتج درفلة رول ' || v_source.qr_code
    )
    RETURNING id INTO v_out_mov_id;

    INSERT INTO public.rolling_sheets (
      job_id, output_movement_id, sheet_count,
      thickness_mm, width_cm, length_cm, weight_kg
    ) VALUES (
      v_job_id, v_out_mov_id, v_sheet_cnt,
      NULLIF(v_th, '')::numeric, NULLIF(v_wd, '')::numeric, NULLIF(v_ln, '')::numeric, v_sheet_w
    );

    v_labels := v_labels || jsonb_build_array(
      jsonb_build_object(
        'qr_code', v_sheet_qr,
        'material', v_source.material,
        'material_spec', v_sheet_spec,
        'weight', v_sheet_w,
        'item_count', v_sheet_cnt,
        'stock_class', 'sheets'
      )
    );
  END LOOP;

  -- Linked scrap entry (isolated by stock_class = 'scrap')
  IF p_scrap > 0 THEN
    INSERT INTO public.movements (
      qr_code, kind, ownership, stock_class, weight, item_count,
      material, material_spec, warehouse_id,
      rolling_job_id, created_by, created_by_name, notes
    ) VALUES (
      'SCRAP-' || substr(v_job_id::text, 1, 8),
      'import', 'owned', 'scrap', p_scrap, 0,
      'هالك درفلة', v_source.material_spec, v_source.warehouse_id,
      v_job_id, v_uid, v_actor_name, NULLIF(btrim(COALESCE(p_scrap_notes, '')), '')
    );
  END IF;

  RETURN jsonb_build_object(
    'ok', true,
    'job_id', v_job_id,
    'consumed_weight', p_consumed,
    'output_weight', v_output_sum,
    'scrap_weight', p_scrap,
    'remaining_weight', v_remaining,
    'labels', v_labels
  );
END;
$$;

REVOKE ALL ON FUNCTION public.commit_rolling(uuid, text, numeric, numeric, text, jsonb, uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.commit_rolling(uuid, text, numeric, numeric, text, jsonb, uuid) TO authenticated;
