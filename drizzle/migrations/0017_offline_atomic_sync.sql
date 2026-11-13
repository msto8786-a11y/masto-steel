CREATE TABLE public.offline_receipts (user_id uuid NOT NULL, operation_id uuid NOT NULL, warehouse_id uuid NOT NULL REFERENCES public.warehouses(id), operation_type text NOT NULL, occurred_at timestamptz NOT NULL, payload jsonb NOT NULL, result jsonb NOT NULL, committed_at timestamptz NOT NULL DEFAULT now(), PRIMARY KEY(user_id,operation_id));
GRANT SELECT ON public.offline_receipts TO authenticated;
GRANT ALL ON public.offline_receipts TO service_role;
ALTER TABLE public.offline_receipts ENABLE ROW LEVEL SECURITY;
CREATE POLICY offline_receipts_read ON public.offline_receipts FOR SELECT TO authenticated USING(user_id=auth.uid());
CREATE TABLE public.offline_code_aliases (code text PRIMARY KEY, user_id uuid NOT NULL, warehouse_id uuid NOT NULL REFERENCES public.warehouses(id), entity_id uuid NOT NULL, official_code text NOT NULL, entity_type text NOT NULL);
GRANT SELECT ON public.offline_code_aliases TO authenticated;
GRANT ALL ON public.offline_code_aliases TO service_role;
ALTER TABLE public.offline_code_aliases ENABLE ROW LEVEL SECURITY;
CREATE POLICY offline_alias_read ON public.offline_code_aliases FOR SELECT TO authenticated USING(public.can_see_warehouse(warehouse_id));
CREATE OR REPLACE FUNCTION public.offline_stamp_insert() RETURNS trigger LANGUAGE plpgsql SET search_path=public AS $$
DECLARE stamp text; BEGIN
stamp:=current_setting('masto.offline_occurred',true);
IF stamp IS NOT NULL AND stamp<>'' THEN NEW.created_at:=stamp::timestamptz; END IF;
RETURN NEW; END $$;
CREATE TRIGGER offline_stamp BEFORE INSERT ON public.movements FOR EACH ROW EXECUTE FUNCTION public.offline_stamp_insert();
CREATE TRIGGER offline_stamp BEFORE INSERT ON public.invoices FOR EACH ROW EXECUTE FUNCTION public.offline_stamp_insert();
CREATE TRIGGER offline_stamp BEFORE INSERT ON public.invoice_items FOR EACH ROW EXECUTE FUNCTION public.offline_stamp_insert();
CREATE TRIGGER offline_stamp BEFORE INSERT ON public.rolling_jobs FOR EACH ROW EXECUTE FUNCTION public.offline_stamp_insert();
CREATE TRIGGER offline_stamp BEFORE INSERT ON public.rolling_sheets FOR EACH ROW EXECUTE FUNCTION public.offline_stamp_insert();
CREATE TRIGGER offline_stamp BEFORE INSERT ON public.archives FOR EACH ROW EXECUTE FUNCTION public.offline_stamp_insert();
CREATE TRIGGER offline_stamp BEFORE INSERT ON public.customer_coil_events FOR EACH ROW EXECUTE FUNCTION public.offline_stamp_insert();
CREATE TRIGGER offline_stamp BEFORE INSERT ON public.customer_coil_orders FOR EACH ROW EXECUTE FUNCTION public.offline_stamp_insert();
CREATE OR REPLACE FUNCTION public.offline_stamp_customer_update() RETURNS trigger LANGUAGE plpgsql SET search_path=public AS $$
DECLARE stamp text; BEGIN stamp:=current_setting('masto.offline_occurred',true);
IF stamp IS NOT NULL AND stamp<>'' THEN
IF NEW.status='ready' AND OLD.status='received' THEN NEW.flattened_at:=stamp::timestamptz; END IF;
IF NEW.status='delivered' AND OLD.status='ready' THEN NEW.delivered_at:=stamp::timestamptz; END IF;
IF NEW.verified_at IS NOT NULL AND OLD.verified_at IS NULL THEN NEW.verified_at:=stamp::timestamptz; END IF;
END IF; RETURN NEW; END $$;
CREATE TRIGGER offline_stamp_update BEFORE UPDATE ON public.customer_coil_orders FOR EACH ROW EXECUTE FUNCTION public.offline_stamp_customer_update();
CREATE OR REPLACE FUNCTION public.guard_operational_stock() RETURNS trigger LANGUAGE plpgsql SET search_path=public AS $$
DECLARE balance numeric; pieces numeric; BEGIN
IF NEW.rolling_job_id IS NOT NULL OR NEW.stock_class='scrap' THEN RETURN NEW; END IF;
PERFORM 1 FROM public.warehouses WHERE id=NEW.warehouse_id FOR UPDATE;
IF NEW.kind='export' THEN
SELECT coalesce(sum(CASE WHEN kind='import' THEN weight ELSE -weight END),0),coalesce(sum(CASE WHEN kind='import' THEN item_count ELSE -item_count END),0) INTO balance,pieces FROM public.movements WHERE warehouse_id IS NOT DISTINCT FROM NEW.warehouse_id AND material=NEW.material AND material_spec IS NOT DISTINCT FROM NEW.material_spec AND stock_class=NEW.stock_class AND ownership='owned';
IF NEW.weight>balance+0.001 THEN RAISE EXCEPTION 'الوزن أكبر من الرصيد الحالي؛ راجع العملية المعلقة'; END IF;
IF NEW.item_count>0 AND NEW.item_count>pieces THEN RAISE EXCEPTION 'العدد أكبر من الرصيد الحالي؛ راجع العملية المعلقة'; END IF;
END IF; RETURN NEW; END $$;
CREATE TRIGGER operational_stock_guard BEFORE INSERT ON public.movements FOR EACH ROW EXECUTE FUNCTION public.guard_operational_stock();
CREATE OR REPLACE FUNCTION public.sync_offline_operation(p_id uuid,p_warehouse uuid,p_type text,p_occurred timestamptz,p_data jsonb) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE actor text; receipt public.offline_receipts; result jsonb; m public.movements; inv public.invoices; o public.customer_coil_orders; item jsonb; ref uuid; total numeric; local_code text; role_ok boolean;
BEGIN
IF auth.uid() IS NULL OR p_id IS NULL OR p_warehouse IS NULL THEN RAISE EXCEPTION 'يرجى تسجيل الدخول'; END IF;
IF NOT public.can_see_warehouse(p_warehouse) OR NOT EXISTS(SELECT 1 FROM public.warehouses WHERE id=p_warehouse AND active) THEN RAISE EXCEPTION 'المستودع غير متاح لهذا الحساب'; END IF;
PERFORM pg_advisory_xact_lock(hashtextextended(auth.uid()::text||p_id::text,0));
SELECT * INTO receipt FROM public.offline_receipts WHERE user_id=auth.uid() AND operation_id=p_id;
IF FOUND THEN
IF receipt.payload<>p_data OR receipt.operation_type<>p_type OR receipt.warehouse_id<>p_warehouse OR receipt.occurred_at<>p_occurred THEN RAISE EXCEPTION 'معرف العملية مستخدم ببيانات مختلفة'; END IF;
RETURN receipt.result; END IF;
IF p_occurred IS NULL OR p_occurred>now()+interval '10 minutes' OR jsonb_typeof(p_data) IS DISTINCT FROM 'object' OR octet_length(p_data::text)>12000000 THEN RAISE EXCEPTION 'بيانات العملية غير صالحة'; END IF;
IF p_type IN ('verify','customer_verify') THEN role_ok:=public.has_role(auth.uid(),'admin') OR public.has_role(auth.uid(),'accountant'); ELSE role_ok:=public.has_role(auth.uid(),'admin') OR public.has_role(auth.uid(),'keeper'); END IF;
IF NOT role_ok THEN RAISE EXCEPTION 'لا تملك صلاحية هذه العملية'; END IF;
IF NOT public.has_role(auth.uid(),'admin') AND ((p_type='rolling' AND NOT EXISTS(SELECT 1 FROM public.warehouses WHERE id=p_warehouse AND 'rolling'=ANY(services))) OR (p_type='invoice' AND NOT EXISTS(SELECT 1 FROM public.warehouses WHERE id=p_warehouse AND 'invoice'=ANY(services))) OR (p_type='archive' AND NOT EXISTS(SELECT 1 FROM public.warehouses WHERE id=p_warehouse AND 'archive'=ANY(services)))) THEN RAISE EXCEPTION 'الخدمة غير مفعلة'; END IF;
SELECT full_name INTO actor FROM public.user_roles WHERE user_id=auth.uid() ORDER BY CASE WHEN role='admin' THEN 0 ELSE 1 END LIMIT 1;
PERFORM set_config('masto.offline_occurred',p_occurred::text,true);
local_code:='O'||replace(p_id::text,'-','');
IF p_type IN ('import','export') THEN
IF coalesce(length(trim(p_data->>'material')),0)=0 OR length(p_data->>'material')>120 OR coalesce(length(p_data->>'material_spec'),0)=0 OR length(p_data->>'material_spec')>120 OR length(coalesce(p_data->>'notes',''))>2000 OR NOT ((p_data->>'weight')::numeric>0 AND (p_data->>'weight')::numeric<1000000000) OR coalesce((p_data->>'item_count')::numeric,0)<0 OR coalesce((p_data->>'item_count')::numeric,0)<>trunc(coalesce((p_data->>'item_count')::numeric,0)) OR coalesce((p_data->>'item_count')::numeric,0)>=1000000000 OR p_data->>'stock_class' NOT IN ('standard','sheets') THEN RAISE EXCEPTION 'وزن أو عدد أو مواصفات غير صالحة'; END IF;
INSERT INTO public.movements(kind,ownership,weight,item_count,material,material_spec,stock_class,party_name,notes,warehouse_id,created_by,created_by_name) VALUES(p_type::public.movement_kind,'owned',(p_data->>'weight')::numeric,CASE WHEN p_data->>'material' ~ '(رول|روله|لفة)' THEN 0 ELSE coalesce((p_data->>'item_count')::integer,0) END,trim(p_data->>'material'),p_data->>'material_spec',p_data->>'stock_class',nullif(p_data->>'party_name',''),nullif(p_data->>'notes',''),p_warehouse,auth.uid(),actor) RETURNING * INTO m;
result:=to_jsonb(m);
INSERT INTO public.offline_code_aliases VALUES(local_code,auth.uid(),p_warehouse,m.id,m.qr_code,'movement');
ELSIF p_type='rolling' THEN
ref:=(p_data->>'source')::uuid;
IF EXISTS(SELECT 1 FROM public.movements WHERE id=ref AND warehouse_id=p_warehouse AND material ~ '(رول|روله|لفة)') IS NOT TRUE THEN RAISE EXCEPTION 'الرول غير متاح'; END IF;
result:=public.commit_rolling(ref,'partial',(p_data->>'consumed')::numeric,coalesce((p_data->>'scrap')::numeric,0),p_data->>'scrap_notes',p_data->'rows',p_id);
FOR item IN SELECT value FROM jsonb_array_elements(result->'labels') WITH ORDINALITY AS t(value,n) WHERE value->>'stock_class'='sheets' LOOP
local_code:='O'||replace(p_id::text,'-','')||'L'||(SELECT count(*)+1 FROM public.offline_code_aliases WHERE code LIKE 'O'||replace(p_id::text,'-','')||'L%');
INSERT INTO public.offline_code_aliases VALUES(local_code,auth.uid(),p_warehouse,(item->>'id')::uuid,item->>'qr_code','movement'); END LOOP;
ELSIF p_type='invoice' THEN
IF coalesce(length(trim(p_data->>'customer_name')),0)=0 OR length(p_data->>'customer_name')>120 OR jsonb_typeof(p_data->'items') IS DISTINCT FROM 'array' OR jsonb_array_length(p_data->'items') NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'تفاصيل الفاتورة غير صالحة'; END IF;
total:=0;
FOR item IN SELECT value FROM jsonb_array_elements(p_data->'items') LOOP
IF coalesce(length(trim(item->>'material')),0)=0 OR length(item->>'material')>120 OR NOT ((item->>'weight')::numeric>0 AND (item->>'weight')::numeric<1000000000) OR coalesce((item->>'quantity')::numeric,0)<0 OR coalesce((item->>'quantity')::numeric,0)<>trunc(coalesce((item->>'quantity')::numeric,0)) THEN RAISE EXCEPTION 'بنود الفاتورة غير صالحة'; END IF;
total:=total+(item->>'weight')::numeric; END LOOP;
INSERT INTO public.invoices(customer_name,driver_name,vehicle_number,total,warehouse_id,created_by,created_by_name) VALUES(trim(p_data->>'customer_name'),p_data->>'driver_name',p_data->>'vehicle_number',total,p_warehouse,auth.uid(),actor) RETURNING * INTO inv;
FOR item IN SELECT value FROM jsonb_array_elements(p_data->'items') LOOP INSERT INTO public.invoice_items(invoice_id,material,material_spec,weight,quantity) VALUES(inv.id,trim(item->>'material'),item->>'material_spec',(item->>'weight')::numeric,coalesce((item->>'quantity')::numeric,0)); END LOOP;
result:=to_jsonb(inv);
INSERT INTO public.offline_code_aliases VALUES(local_code,auth.uid(),p_warehouse,inv.id,inv.invoice_number,'invoice');
ELSIF p_type LIKE 'customer_%' THEN
IF p_type='customer_receive' THEN p_data:=p_data||jsonb_build_object('warehouse_id',p_warehouse); ELSE
ref:=(p_data->>'id')::uuid;
IF NOT EXISTS(SELECT 1 FROM public.customer_coil_orders WHERE id=ref AND warehouse_id=p_warehouse) THEN RAISE EXCEPTION 'الأمانة غير متاحة'; END IF; END IF;
ref:=public.customer_coil_action(substring(p_type from 10),p_data);
SELECT * INTO o FROM public.customer_coil_orders WHERE id=ref;
result:=to_jsonb(o);
IF p_type='customer_receive' THEN INSERT INTO public.offline_code_aliases VALUES(local_code,auth.uid(),p_warehouse,o.id,o.code,'customer'); END IF;
ELSIF p_type='verify' THEN
ref:=(p_data->>'id')::uuid;
IF NOT EXISTS(SELECT 1 FROM public.movements WHERE id=ref AND warehouse_id=p_warehouse AND rolling_job_id IS NULL AND stock_class<>'scrap') THEN RAISE EXCEPTION 'الحركة غير متاحة'; END IF;
PERFORM public.set_movement_verified(ref,true);
UPDATE public.movements SET verified_at=p_occurred WHERE id=ref;
SELECT to_jsonb(x) INTO result FROM public.movements x WHERE id=ref;
ELSIF p_type='archive' THEN
IF coalesce(length(p_data->>'image_base64'),0)=0 OR length(p_data->>'image_base64')>11000000 THEN RAISE EXCEPTION 'الصورة غير صالحة أو كبيرة'; END IF;
INSERT INTO public.archives(name,notes,image_base64,warehouse_id,created_by,created_by_name) VALUES(p_data->>'name',p_data->>'notes',p_data->>'image_base64',p_warehouse,auth.uid(),actor) RETURNING id INTO ref;
result:=jsonb_build_object('id',ref);
ELSE RAISE EXCEPTION 'عملية غير مدعومة'; END IF;
PERFORM set_config('masto.offline_occurred','',true);
INSERT INTO public.offline_receipts(user_id,operation_id,warehouse_id,operation_type,occurred_at,payload,result) VALUES(auth.uid(),p_id,p_warehouse,p_type,p_occurred,p_data,result);
RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.sync_offline_operation(uuid,uuid,text,timestamptz,jsonb) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.sync_offline_operation(uuid,uuid,text,timestamptz,jsonb) TO authenticated;
