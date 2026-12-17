CREATE OR REPLACE FUNCTION public.invoice_from_exports(p_ids uuid[], p_customer text, p_driver text DEFAULT NULL, p_vehicle text DEFAULT NULL)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE ids uuid[]; n int; found int; wh_count int; wh_filled int; wh uuid; total numeric; bad int; billed int; inv public.invoices; actor text;
BEGIN
  IF auth.uid() IS NULL OR NOT (public.has_role(auth.uid(),'keeper') OR public.has_role(auth.uid(),'admin')) THEN RAISE EXCEPTION 'غير مصرح'; END IF;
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
  SELECT r.full_name INTO actor FROM public.user_roles r WHERE r.user_id=auth.uid() AND r.full_name IS NOT NULL LIMIT 1;
  INSERT INTO public.invoices(customer_name, driver_name, vehicle_number, total, created_by, created_by_name, warehouse_id)
  VALUES(left(trim(p_customer),120), nullif(left(trim(coalesce(p_driver,'')),120),''), nullif(left(trim(coalesce(p_vehicle,'')),40),''), total, auth.uid(), actor, wh)
  RETURNING * INTO inv;
  INSERT INTO public.invoice_items(invoice_id, material, material_spec, weight, quantity, created_at)
  SELECT inv.id, m.material, m.material_spec, m.weight, NULL,
         inv.created_at + (row_number() OVER (ORDER BY m.created_at, m.id)) * interval '1 microsecond'
  FROM public.movements m WHERE m.id=ANY(ids);
  UPDATE public.movements SET invoice_number=inv.invoice_number WHERE id=ANY(ids);
  RETURN inv.id;
END $$;
REVOKE ALL ON FUNCTION public.invoice_from_exports(uuid[],text,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.invoice_from_exports(uuid[],text,text,text) TO authenticated;