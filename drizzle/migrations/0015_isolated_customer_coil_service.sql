CREATE SEQUENCE public.customer_coil_code_seq;
CREATE TABLE public.customer_coil_orders (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 code text NOT NULL UNIQUE DEFAULT ('TR' || nextval('public.customer_coil_code_seq')::text),
 warehouse_id uuid NOT NULL REFERENCES public.warehouses(id),
 owner_name text NOT NULL CHECK (length(trim(owner_name)) BETWEEN 1 AND 120),
 phone text NOT NULL DEFAULT '', material text NOT NULL DEFAULT 'رول',
 weight numeric NOT NULL CHECK (weight > 0 AND weight < 1000000000),
 thickness numeric NOT NULL CHECK (thickness > 0 AND thickness < 100000),
 width numeric NOT NULL CHECK (width > 0 AND width < 100000),
 notes text NOT NULL DEFAULT '',
 status text NOT NULL DEFAULT 'received' CHECK (status IN ('received','ready','delivered')),
 sheets jsonb NOT NULL DEFAULT '[]'::jsonb,
 scrap_weight numeric NOT NULL DEFAULT 0 CHECK (scrap_weight >= 0 AND scrap_weight < 1000000000),
 scrap_notes text NOT NULL DEFAULT '',
 recipient text NOT NULL DEFAULT '',
 created_by uuid NOT NULL, created_by_name text NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(),
 flattened_at timestamptz, delivered_at timestamptz,
 verified_at timestamptz, verified_by_name text
);
GRANT SELECT ON public.customer_coil_orders TO authenticated;
GRANT ALL ON public.customer_coil_orders TO service_role;
ALTER TABLE public.customer_coil_orders ENABLE ROW LEVEL SECURITY;
CREATE POLICY customer_coil_read ON public.customer_coil_orders FOR SELECT TO authenticated USING (public.can_see_warehouse(warehouse_id));
CREATE TABLE public.customer_coil_events (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 order_id uuid NOT NULL REFERENCES public.customer_coil_orders(id),
 warehouse_id uuid NOT NULL REFERENCES public.warehouses(id),
 action text NOT NULL CHECK (action IN ('received','flattened','delivered','verified')),
 actor_id uuid NOT NULL, actor_name text NOT NULL,
 details jsonb NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT ON public.customer_coil_events TO authenticated;
GRANT ALL ON public.customer_coil_events TO service_role;
ALTER TABLE public.customer_coil_events ENABLE ROW LEVEL SECURITY;
CREATE POLICY customer_coil_events_read ON public.customer_coil_events FOR SELECT TO authenticated USING (public.can_see_warehouse(warehouse_id));
CREATE INDEX customer_coil_events_date ON public.customer_coil_events(created_at,id);
CREATE OR REPLACE FUNCTION public.customer_coil_no_delete() RETURNS trigger LANGUAGE plpgsql SET search_path=public AS $$ BEGIN RAISE EXCEPTION 'لا يمكن حذف سجل الأمانات'; END; $$;
CREATE TRIGGER customer_coil_no_delete BEFORE DELETE ON public.customer_coil_orders FOR EACH ROW EXECUTE FUNCTION public.customer_coil_no_delete();
CREATE TRIGGER customer_coil_events_immutable BEFORE UPDATE OR DELETE ON public.customer_coil_events FOR EACH ROW EXECUTE FUNCTION public.customer_coil_no_delete();
CREATE OR REPLACE FUNCTION public.customer_coil_action(_action text, _data jsonb) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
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
  INSERT INTO public.customer_coil_orders(warehouse_id,owner_name,phone,material,weight,thickness,width,notes,created_by,created_by_name)
  VALUES(wh,trim(_data->>'owner_name'),coalesce(_data->>'phone',''),coalesce(nullif(trim(_data->>'material'),''),'رول'),(_data->>'weight')::numeric,(_data->>'thickness')::numeric,(_data->>'width')::numeric,coalesce(_data->>'notes',''),auth.uid(),coalesce(actor,'مستخدم')) RETURNING * INTO o;
 ELSE
  SELECT * INTO o FROM public.customer_coil_orders WHERE id=(_data->>'id')::uuid FOR UPDATE;
  IF NOT FOUND OR NOT public.can_see_warehouse(o.warehouse_id) THEN RAISE EXCEPTION 'الأمانة غير متاحة'; END IF;
  IF _action='flatten' THEN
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
   IF o.status='received' THEN RAISE EXCEPTION 'التأكيد بعد التفريد'; END IF;
   IF o.verified_at IS NOT NULL THEN RETURN o.id; END IF;
   UPDATE public.customer_coil_orders SET verified_at=now(),verified_by_name=actor WHERE id=o.id RETURNING * INTO o;
  ELSE RAISE EXCEPTION 'عملية غير صالحة'; END IF;
 END IF;
 INSERT INTO public.customer_coil_events(order_id,warehouse_id,action,actor_id,actor_name,details) VALUES(o.id,o.warehouse_id,CASE _action WHEN 'receive' THEN 'received' WHEN 'flatten' THEN 'flattened' WHEN 'deliver' THEN 'delivered' ELSE 'verified' END,auth.uid(),coalesce(actor,'مستخدم'),to_jsonb(o));
 RETURN o.id;
END; $$;
REVOKE ALL ON FUNCTION public.customer_coil_action(text,jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.customer_coil_action(text,jsonb) TO authenticated;
COMMENT ON TABLE public.customer_coil_orders IS 'Isolated customer-owned coil flattening; never writes company movements or rolling jobs; no pricing.';