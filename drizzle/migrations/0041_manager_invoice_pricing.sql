-- Track who priced each invoice in the Manager UI
ALTER TABLE public.invoices
  ADD COLUMN IF NOT EXISTS priced_by uuid,
  ADD COLUMN IF NOT EXISTS priced_by_name text;

-- Atomic manager/admin invoice pricing RPC with warehouse scope, audit log, and accountant re-verification reset
CREATE OR REPLACE FUNCTION public.price_invoice(
  p_invoice_id uuid,
  p_prices jsonb,
  p_reason text DEFAULT NULL
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_inv public.invoices;
  v_before jsonb;
  v_item jsonb;
  v_item_id uuid;
  v_price numeric;
  v_weight numeric;
  v_total numeric := 0;
  v_actor text;
  v_count int := 0;
  v_total_items int;
  v_action text;
BEGIN
  IF auth.uid() IS NULL OR NOT (public.has_role(auth.uid(), 'manager') OR public.has_role(auth.uid(), 'admin')) THEN
    RAISE EXCEPTION 'تسعير الفواتير متاح للمدير أو الإدارة فقط';
  END IF;

  IF jsonb_typeof(p_prices) IS DISTINCT FROM 'array' OR jsonb_array_length(p_prices) = 0 THEN
    RAISE EXCEPTION 'أدخل سعر بند واحد على الأقل';
  END IF;

  SELECT * INTO v_inv FROM public.invoices WHERE id = p_invoice_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'الفاتورة غير موجودة'; END IF;

  IF NOT public.can_see_warehouse(v_inv.warehouse_id) THEN
    RAISE EXCEPTION 'غير مصرح بتسعير فواتير هذا المستودع';
  END IF;

  IF v_inv.priced AND coalesce(length(trim(coalesce(p_reason, ''))), 0) < 3 THEN
    RAISE EXCEPTION 'اكتب سبب تعديل السعر (3 أحرف على الأقل)';
  END IF;

  SELECT to_jsonb(v_inv) INTO v_before;
  SELECT count(*) INTO v_total_items FROM public.invoice_items WHERE invoice_id = p_invoice_id;
  IF v_total_items = 0 THEN RAISE EXCEPTION 'لا توجد بنود في هذه الفاتورة'; END IF;

  FOR v_item IN SELECT value FROM jsonb_array_elements(p_prices) LOOP
    v_item_id := (v_item->>'item_id')::uuid;
    v_price := (v_item->>'unit_price')::numeric;
    IF v_item_id IS NULL OR v_price IS NULL OR v_price < 0 OR v_price >= 1000000000 OR v_price::text IN ('NaN','Infinity','-Infinity') THEN
      RAISE EXCEPTION 'أدخل سعراً صحيحاً لكل بند (صفر أو أكثر)';
    END IF;
    SELECT weight INTO v_weight FROM public.invoice_items WHERE id = v_item_id AND invoice_id = p_invoice_id FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'بعض البنود لا تتبع هذه الفاتورة';
    END IF;
    UPDATE public.invoice_items
       SET unit_price = round(v_price, 2),
           line_total = round((coalesce(v_weight, 0) / 1000.0) * round(v_price, 2), 2)
     WHERE id = v_item_id AND invoice_id = p_invoice_id;
    v_count := v_count + 1;
  END LOOP;

  IF v_count <> v_total_items THEN
    RAISE EXCEPTION 'يجب إدخال سعر الطن لجميع بنود الفاتورة (%)', v_total_items;
  END IF;

  SELECT coalesce(sum(coalesce(line_total, 0)), 0) INTO v_total FROM public.invoice_items WHERE invoice_id = p_invoice_id;
  SELECT full_name INTO v_actor FROM public.user_roles WHERE user_id = auth.uid() ORDER BY CASE WHEN role::text = 'admin' THEN 0 ELSE 1 END LIMIT 1;

  UPDATE public.invoices
     SET priced = true,
         priced_total = round(v_total, 2),
         priced_at = now(),
         priced_by = auth.uid(),
         priced_by_name = coalesce(v_actor, 'المدير'),
         verified = false,
         verified_by_name = NULL,
         verified_at = NULL
   WHERE id = p_invoice_id
   RETURNING * INTO v_inv;

  v_action := CASE WHEN (v_before->>'priced')::boolean
                   THEN 'تعديل تسعير فاتورة ' || v_inv.invoice_number || ': ' || trim(p_reason)
                   ELSE 'تسعير فاتورة ' || v_inv.invoice_number END;

  INSERT INTO public.audit_logs (actor_id, actor_name, action, table_name, record_id, old_data, new_data)
  VALUES (auth.uid(), v_actor, v_action, 'invoices', v_inv.id::text, v_before, to_jsonb(v_inv) || jsonb_build_object('prices', p_prices));

  RETURN jsonb_build_object(
    'id', v_inv.id,
    'invoice_number', v_inv.invoice_number,
    'priced_total', v_inv.priced_total,
    'priced_at', v_inv.priced_at,
    'priced_by_name', v_inv.priced_by_name
  );
END $$;
REVOKE ALL ON FUNCTION public.price_invoice(uuid, jsonb, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.price_invoice(uuid, jsonb, text) TO authenticated;

-- Last used price per material (reference hint for Manager pricing UI; hidden from keepers)
CREATE OR REPLACE FUNCTION public.last_material_prices(p_warehouse_id uuid DEFAULT NULL)
RETURNS TABLE (material text, unit_price numeric, priced_at timestamptz)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.user_roles WHERE user_id = auth.uid() AND role::text IN ('admin', 'manager', 'accountant')
  ) THEN
    RAISE EXCEPTION 'الأسعار متاحة للمدير والمحاسب والإدارة فقط';
  END IF;

  RETURN QUERY
  SELECT DISTINCT ON (lower(trim(ii.material)))
    trim(ii.material) AS material,
    ii.unit_price,
    i.priced_at
  FROM public.invoice_items ii
  JOIN public.invoices i ON i.id = ii.invoice_id
  WHERE i.priced = true
    AND ii.unit_price IS NOT NULL
    AND ii.unit_price > 0
    AND public.can_see_warehouse(i.warehouse_id)
    AND (p_warehouse_id IS NULL OR i.warehouse_id = p_warehouse_id)
  ORDER BY lower(trim(ii.material)), i.priced_at DESC NULLS LAST, ii.created_at DESC;
END $$;
REVOKE ALL ON FUNCTION public.last_material_prices(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.last_material_prices(uuid) TO authenticated;
