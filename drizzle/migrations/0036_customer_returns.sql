ALTER TABLE public.movements ADD COLUMN return_of uuid REFERENCES public.movements(id);
ALTER TABLE public.movements ADD COLUMN return_reason text;
ALTER TABLE public.movements ADD CONSTRAINT movements_return_shape CHECK (return_of IS NULL OR (kind='import' AND return_reason IN ('damaged','wrong_size','surplus','spec_rejected')));
CREATE INDEX movements_return_of_idx ON public.movements(return_of);

CREATE OR REPLACE FUNCTION public.record_return(p_source uuid, p_weight numeric, p_reason text, p_notes text DEFAULT NULL)
RETURNS public.movements LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE src public.movements; done numeric; m public.movements; actor text;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'غير مصرح'; END IF;
  SELECT * INTO src FROM public.movements WHERE id=p_source FOR UPDATE;
  IF src.id IS NULL OR src.kind<>'export' OR src.rolling_job_id IS NOT NULL OR src.stock_class='scrap' THEN RAISE EXCEPTION 'الصادر غير موجود'; END IF;
  IF NOT public.can_see_warehouse(src.warehouse_id) THEN RAISE EXCEPTION 'غير مصرح بهذا المستودع'; END IF;
  IF p_reason NOT IN ('damaged','wrong_size','surplus','spec_rejected') THEN RAISE EXCEPTION 'سبب الإرجاع غير صالح'; END IF;
  IF p_weight IS NULL OR p_weight<=0 THEN RAISE EXCEPTION 'الوزن غير صالح'; END IF;
  SELECT coalesce(sum(weight),0) INTO done FROM public.movements WHERE return_of=src.id;
  IF p_weight > src.weight - done + 0.0005 THEN RAISE EXCEPTION 'الوزن المرتجع أكبر من المتبقي (% كغ)', round(src.weight-done,3); END IF;
  SELECT coalesce(s.name,'') INTO actor FROM public.staff s WHERE s.user_id=auth.uid() LIMIT 1;
  INSERT INTO public.movements(kind,ownership,weight,item_count,material,material_spec,stock_class,party_name,notes,warehouse_id,created_by,created_by_name,return_of,return_reason)
  VALUES('import','owned',p_weight,0,src.material,src.material_spec,src.stock_class,src.party_name,nullif(trim(coalesce(p_notes,'')),''),src.warehouse_id,auth.uid(),actor,src.id,p_reason)
  RETURNING * INTO m;
  RETURN m;
END $$;
REVOKE ALL ON FUNCTION public.record_return(uuid,numeric,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_return(uuid,numeric,text,text) TO authenticated;