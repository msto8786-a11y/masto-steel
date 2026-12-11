ALTER TABLE public.customer_coil_orders ADD COLUMN IF NOT EXISTS output_notes text NOT NULL DEFAULT '';
CREATE OR REPLACE FUNCTION public.customer_coil_action(_action text, _data jsonb)
 RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE o public.customer_coil_orders; actor text; wh uuid; sh jsonb; output numeric:=0; waste numeric; BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'يرجى تسجيل الدخول'; END IF;
 SELECT full_name INTO actor FROM public.user_roles WHERE user_id=auth.uid() ORDER BY CASE WHEN role='admin' THEN 0 ELSE 1 END LIMIT 1;
 IF _action='verify' THEN
  IF NOT (public.has_role(auth.uid(),'accountant') OR public.has_role(auth.uid(),'admin')) THEN RAISE EXCEPTION 'التأكيد للمحاسبة فقط'; END IF;
 ELSE
  IF NOT (public.has_role(auth.uid(),'keeper') OR public.has_role(auth.uid(),'admin')) THEN RAISE EXCEPTION 'التسجيل لأمين المستودع فقط'; END IF;
 END IF;
 IF _action='receive' THEN
  wh:=(_data->>'warehouse_id')::uuid;
  IF NOT public.can_see_warehouse(wh) THEN RAISE EXCEPTION 'لا تملك صلاحية هذا المستودع'; END IF;
  IF coalesce(length(trim(_data->>'owner_name')),0)=0 THEN RAISE EXCEPTION 'اختر صاحب الأمانة'; END IF;
  INSERT INTO public.customer_coil_orders(warehouse_id,owner_name,phone,material,weight,thickness,width,notes,created_by,created_by_name)
  VALUES(wh,trim(_data->>'owner_name'),coalesce(_data->>'phone',''),coalesce(nullif(trim(_data->>'material'),''),'رول'),(_data->>'weight')::numeric,(_data->>'thickness')::numeric,(_data->>'width')::numeric,coalesce(_data->>'notes',''),auth.uid(),coalesce(actor,'مستخدم')) RETURNING * INTO o;
 ELSE
  SELECT * INTO o FROM public.customer_coil_orders WHERE id=(_data->>'id')::uuid FOR UPDATE;
  IF NOT FOUND OR NOT public.can_see_warehouse(o.warehouse_id) THEN RAISE EXCEPTION 'الأمانة غير متاحة'; END IF;
  IF _action='release' THEN
   IF o.status='delivered' THEN RAISE EXCEPTION 'تم إخراج هذه الأمانة سابقاً'; END IF;
   IF coalesce(length(trim(_data->>'output_notes')),0)=0 OR length(_data->>'output_notes')>2000 THEN RAISE EXCEPTION 'اكتب ما خرج من الأمانة'; END IF;
   UPDATE public.customer_coil_orders SET output_notes=trim(_data->>'output_notes'),recipient=coalesce(trim(_data->>'recipient'),''),status='delivered',delivered_at=now(),verified_at=NULL,verified_by_name=NULL WHERE id=o.id RETURNING * INTO o;
  ELSIF _action='flatten' THEN
   IF o.status<>'received' THEN RAISE EXCEPTION 'تم تفريد هذه الأمانة سابقاً'; END IF;
   IF jsonb_typeof(_data->'sheets') IS DISTINCT FROM 'array' OR jsonb_array_length(_data->'sheets')=0 THEN RAISE EXCEPTION 'أدخل الألواح الناتجة'; END IF;
   FOR sh IN SELECT value FROM jsonb_array_elements(_data->'sheets') LOOP
    IF (sh->>'length') IS NULL OR (sh->>'weight') IS NULL OR (sh->>'count') IS NULL OR NOT ((sh->>'length')::numeric>0 AND (sh->>'length')::numeric<100000 AND (sh->>'weight')::numeric>0 AND (sh->>'weight')::numeric<1000000000 AND (sh->>'count')::numeric>=0 AND (sh->>'count')::numeric<1000000000 AND (sh->>'count')::numeric=trunc((sh->>'count')::numeric)) THEN RAISE EXCEPTION 'أبعاد أو وزن أو عدد الألواح غير صالح'; END IF;
    output:=output+(sh->>'weight')::numeric;
   END LOOP;
   waste:=coalesce((_data->>'scrap_weight')::numeric,0);
   IF waste<0 OR waste>=1000000000 OR abs(output+waste-o.weight)>0.001 THEN RAISE EXCEPTION 'وزن الألواح والهالك يجب أن يساوي وزن الرول'; END IF;
   UPDATE public.customer_coil_orders SET sheets=_data->'sheets',scrap_weight=waste,scrap_notes=coalesce(_data->>'scrap_notes',''),status='ready',flattened_at=now() WHERE id=o.id RETURNING * INTO o;
  ELSIF _action='deliver' THEN
   IF o.status<>'ready' OR coalesce(length(trim(_data->>'recipient')),0)=0 THEN RAISE EXCEPTION 'التسليم بعد التفريد مع اسم المستلم'; END IF;
   UPDATE public.customer_coil_orders SET recipient=trim(_data->>'recipient'),status='delivered',delivered_at=now() WHERE id=o.id RETURNING * INTO o;
  ELSIF _action='verify' THEN
   IF o.verified_at IS NOT NULL THEN RETURN o.id; END IF;
   UPDATE public.customer_coil_orders SET verified_at=now(),verified_by_name=actor WHERE id=o.id RETURNING * INTO o;
  ELSE RAISE EXCEPTION 'عملية غير صالحة'; END IF;
 END IF;
 INSERT INTO public.customer_coil_events(order_id,warehouse_id,action,actor_id,actor_name,details) VALUES(o.id,o.warehouse_id,CASE _action WHEN 'receive' THEN 'received' WHEN 'flatten' THEN 'flattened' WHEN 'deliver' THEN 'delivered' WHEN 'release' THEN 'delivered' ELSE 'verified' END,auth.uid(),coalesce(actor,'مستخدم'),to_jsonb(o));
 RETURN o.id;
END; $function$;