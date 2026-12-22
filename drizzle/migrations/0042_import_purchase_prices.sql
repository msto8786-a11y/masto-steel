-- Isolated table for incoming purchase prices: strictly hidden from keepers and modifiers.
CREATE TABLE IF NOT EXISTS public.import_purchase_prices (
  movement_id uuid PRIMARY KEY REFERENCES public.movements(id),
  warehouse_id uuid NOT NULL REFERENCES public.warehouses(id),
  unit_price numeric NOT NULL CHECK (unit_price >= 0 AND unit_price < 1000000000),
  total_cost numeric NOT NULL CHECK (total_cost >= 0 AND total_cost < 1000000000000),
  notes text NOT NULL DEFAULT '',
  priced_by uuid NOT NULL,
  priced_by_name text NOT NULL DEFAULT '',
  priced_at timestamptz NOT NULL DEFAULT now(),
  verified boolean NOT NULL DEFAULT false,
  verified_by uuid,
  verified_by_name text,
  verified_at timestamptz
);
CREATE INDEX IF NOT EXISTS import_purchase_prices_wh_idx ON public.import_purchase_prices(warehouse_id, priced_at DESC);

ALTER TABLE public.import_purchase_prices ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.import_purchase_prices FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.import_purchase_prices TO authenticated;
GRANT ALL ON TABLE public.import_purchase_prices TO service_role;

CREATE POLICY "purchase prices staff read" ON public.import_purchase_prices
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.user_roles r
      WHERE r.user_id = (select auth.uid())
        AND r.role::text IN ('admin', 'manager', 'accountant')
    )
    AND public.can_see_warehouse(warehouse_id)
  );

-- Atomic RPC: Manager/Admin prices (or revises) a direct operational import
CREATE OR REPLACE FUNCTION public.price_import_purchase(
  p_movement_id uuid,
  p_unit_price numeric,
  p_notes text DEFAULT '',
  p_reason text DEFAULT NULL
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_m public.movements;
  v_old public.import_purchase_prices;
  v_has_old boolean := false;
  v_price numeric;
  v_total numeric;
  v_actor text;
  v_row public.import_purchase_prices;
  v_action text;
BEGIN
  IF auth.uid() IS NULL OR NOT (public.has_role(auth.uid(), 'manager') OR public.has_role(auth.uid(), 'admin')) THEN
    RAISE EXCEPTION 'تسعير المشتريات متاح للمدير أو الإدارة فقط';
  END IF;
  IF p_unit_price IS NULL OR p_unit_price < 0 OR p_unit_price >= 1000000000 OR p_unit_price::text IN ('NaN','Infinity','-Infinity') THEN
    RAISE EXCEPTION 'أدخل سعر شراء صحيح (صفر أو أكثر)';
  END IF;

  SELECT * INTO v_m FROM public.movements WHERE id = p_movement_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'حركة الوارد غير موجودة'; END IF;
  IF v_m.kind <> 'import'
     OR v_m.rolling_job_id IS NOT NULL
     OR v_m.stock_class = 'scrap'
     OR v_m.return_of IS NOT NULL
     OR v_m.transfer_id IS NOT NULL THEN
    RAISE EXCEPTION 'يمكن تسعير حركات الوارد الفعلية فقط (دون الدرفلة أو الهالك أو المرتجعات أو المناقلات)';
  END IF;
  IF NOT public.can_see_warehouse(v_m.warehouse_id) THEN
    RAISE EXCEPTION 'غير مصرح بتسعير واردات هذا المستودع';
  END IF;

  SELECT * INTO v_old FROM public.import_purchase_prices WHERE movement_id = p_movement_id FOR UPDATE;
  v_has_old := FOUND;
  IF v_has_old AND coalesce(length(trim(coalesce(p_reason, ''))), 0) < 3 THEN
    RAISE EXCEPTION 'اكتب سبب تعديل سعر الشراء (3 أحرف على الأقل)';
  END IF;

  v_price := round(p_unit_price, 2);
  v_total := round((coalesce(v_m.weight, 0) / 1000.0) * v_price, 2);
  SELECT full_name INTO v_actor FROM public.user_roles WHERE user_id = auth.uid() ORDER BY CASE WHEN role::text = 'admin' THEN 0 ELSE 1 END LIMIT 1;

  IF v_has_old THEN
    UPDATE public.import_purchase_prices
       SET unit_price = v_price,
           total_cost = v_total,
           notes = left(trim(coalesce(p_notes, '')), 1000),
           priced_by = auth.uid(),
           priced_by_name = coalesce(v_actor, 'المدير'),
           priced_at = now(),
           verified = false,
           verified_by = NULL,
           verified_by_name = NULL,
           verified_at = NULL
     WHERE movement_id = p_movement_id
     RETURNING * INTO v_row;
    v_action := 'تعديل سعر شراء الوارد ' || v_m.qr_code || ': ' || trim(p_reason);
  ELSE
    INSERT INTO public.import_purchase_prices (
      movement_id, warehouse_id, unit_price, total_cost, notes, priced_by, priced_by_name
    ) VALUES (
      v_m.id, v_m.warehouse_id, v_price, v_total, left(trim(coalesce(p_notes, '')), 1000), auth.uid(), coalesce(v_actor, 'المدير')
    ) RETURNING * INTO v_row;
    v_action := 'تسعير شراء الوارد ' || v_m.qr_code;
  END IF;

  INSERT INTO public.audit_logs (actor_id, actor_name, action, table_name, record_id, old_data, new_data)
  VALUES (
    auth.uid(), v_actor, v_action, 'import_purchase_prices', v_m.id::text,
    CASE WHEN v_has_old THEN to_jsonb(v_old) ELSE NULL END,
    to_jsonb(v_row)
  );

  RETURN to_jsonb(v_row);
END $$;
REVOKE ALL ON FUNCTION public.price_import_purchase(uuid, numeric, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.price_import_purchase(uuid, numeric, text, text) TO authenticated;

-- Accountant verifies (admin can verify or unverify) a priced import purchase
CREATE OR REPLACE FUNCTION public.set_purchase_verified(p_movement_id uuid, p_verified boolean)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_row public.import_purchase_prices; v_actor text;
BEGIN
  IF public.has_role(auth.uid(), 'admin') THEN NULL;
  ELSIF public.has_role(auth.uid(), 'accountant') AND p_verified THEN NULL;
  ELSE RAISE EXCEPTION 'التأكيد للمحاسبة، وإلغاء التأكيد للإدارة فقط'; END IF;

  SELECT * INTO v_row FROM public.import_purchase_prices WHERE movement_id = p_movement_id FOR UPDATE;
  IF NOT FOUND OR NOT public.can_see_warehouse(v_row.warehouse_id) THEN
    RAISE EXCEPTION 'سعر الشراء غير متاح في مستودعك';
  END IF;
  SELECT full_name INTO v_actor FROM public.user_roles WHERE user_id = auth.uid() ORDER BY CASE WHEN role::text = 'admin' THEN 0 ELSE 1 END LIMIT 1;

  UPDATE public.import_purchase_prices
     SET verified = p_verified,
         verified_by = CASE WHEN p_verified THEN auth.uid() END,
         verified_by_name = CASE WHEN p_verified THEN coalesce(v_actor, 'المحاسب') END,
         verified_at = CASE WHEN p_verified THEN now() END
   WHERE movement_id = p_movement_id
     AND (public.has_role(auth.uid(), 'admin') OR NOT verified);
END $$;
REVOKE ALL ON FUNCTION public.set_purchase_verified(uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_purchase_verified(uuid, boolean) TO authenticated;

-- Reference: last used purchase price per material (hidden from keepers)
CREATE OR REPLACE FUNCTION public.last_purchase_prices(p_warehouse_id uuid DEFAULT NULL)
RETURNS TABLE (material text, unit_price numeric, priced_at timestamptz)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.user_roles WHERE user_id = auth.uid() AND role::text IN ('admin', 'manager', 'accountant')
  ) THEN
    RAISE EXCEPTION 'أسعار الشراء متاحة للمدير والمحاسب والإدارة فقط';
  END IF;

  RETURN QUERY
  SELECT DISTINCT ON (lower(trim(m.material)))
    trim(m.material) AS material,
    p.unit_price,
    p.priced_at
  FROM public.import_purchase_prices p
  JOIN public.movements m ON m.id = p.movement_id
  WHERE p.unit_price > 0
    AND public.can_see_warehouse(p.warehouse_id)
    AND (p_warehouse_id IS NULL OR p.warehouse_id = p_warehouse_id)
  ORDER BY lower(trim(m.material)), p.priced_at DESC;
END $$;
REVOKE ALL ON FUNCTION public.last_purchase_prices(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.last_purchase_prices(uuid) TO authenticated;
