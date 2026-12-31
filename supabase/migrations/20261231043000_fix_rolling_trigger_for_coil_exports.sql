-- ============================================================================
-- Masto Steel: Fix legacy movements rolling trigger that blocked direct coil
-- exports (with source_movement_id) and stalled dependent invoices in sync queue.
-- Preserves full rolling integrity (scrap & rolling_job_id remain RPC-only).
-- ============================================================================

-- 1. Drop any legacy trigger on public.movements whose function raises
--    'تُنشأ أرصدة التحويل من شاشة الدرفلة فقط'
DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT t.tgname
      FROM pg_trigger t
      JOIN pg_proc p ON p.oid = t.tgfoid
     WHERE t.tgrelid = 'public.movements'::regclass
       AND NOT t.tgisinternal
       AND p.prosrc LIKE '%تُنشأ أرصدة التحويل من شاشة الدرفلة فقط%'
  LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS %I ON public.movements', r.tgname);
  END LOOP;
END $$;

-- 2. Clean replacement rolling integrity trigger:
--    - Blocks forged scrap entries outside commit_rolling
--    - Blocks forged rolling_job_id outside commit_rolling
--    - ALLOWS direct coil exports (kind='export', source_movement_id IS NOT NULL),
--      which are atomically checked by trg_guard_movement_export_balance
--    - ALLOWS manual sheet imports (kind='import', stock_class='sheets')
CREATE OR REPLACE FUNCTION public.guard_movement_rolling_integrity()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_in_rolling boolean := COALESCE(current_setting('masto.in_commit_rolling', true), '') = '1';
  v_cls text := lower(btrim(COALESCE(NEW.stock_class, 'standard')));
BEGIN
  IF v_in_rolling THEN
    RETURN NEW;
  END IF;

  IF v_cls = 'scrap' THEN
    RAISE EXCEPTION 'تُنشأ أرصدة الهالك من شاشة الدرفلة فقط';
  END IF;

  IF NEW.rolling_job_id IS NOT NULL THEN
    RAISE EXCEPTION 'حركات الدرفلة تُسجّل عبر دالة الدرفلة المعتمدة فقط';
  END IF;

  IF NEW.source_movement_id IS NOT NULL AND NEW.kind <> 'export' THEN
    RAISE EXCEPTION 'الربط المباشر برول مصدر مسموح للصادر أو الدرفلة فقط';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_guard_movement_rolling_integrity ON public.movements;
CREATE TRIGGER trg_guard_movement_rolling_integrity
  BEFORE INSERT ON public.movements
  FOR EACH ROW
  EXECUTE FUNCTION public.guard_movement_rolling_integrity();

-- 3. Mark commit_rolling transaction with masto.in_commit_rolling='1'
--    (keeps full type-preserving behavior + labels output)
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

  PERFORM set_config('masto.in_commit_rolling', '1', true);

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
