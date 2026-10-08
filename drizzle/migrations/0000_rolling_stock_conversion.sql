ALTER TABLE public.movements ADD COLUMN stock_class text NOT NULL DEFAULT 'standard', ADD COLUMN item_count integer NOT NULL DEFAULT 1, ADD COLUMN source_movement_id uuid REFERENCES public.movements(id), ADD COLUMN rolling_job_id uuid REFERENCES public.rolling_jobs(id);
ALTER TABLE public.rolling_jobs ADD COLUMN mode text, ADD COLUMN consumed_weight numeric, ADD COLUMN output_weight numeric, ADD COLUMN scrap_weight numeric, ADD COLUMN remaining_weight numeric, ADD COLUMN scrap_notes text, ADD COLUMN request_id uuid UNIQUE;
ALTER TABLE public.rolling_sheets ADD COLUMN weight_kg numeric, ADD COLUMN output_movement_id uuid REFERENCES public.movements(id);
CREATE INDEX movements_source_idx ON public.movements(source_movement_id);
CREATE INDEX movements_rolling_idx ON public.movements(rolling_job_id);
CREATE OR REPLACE FUNCTION public.get_rolling_source(p_qr text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE m public.movements; remaining numeric; grouped numeric;
BEGIN
 SELECT * INTO m FROM public.movements WHERE qr_code = p_qr AND kind='import' AND stock_class='standard';
 IF NOT FOUND OR auth.uid() IS NULL OR NOT public.can_see_warehouse(m.warehouse_id) THEN RETURN NULL; END IF;
 SELECT m.weight - coalesce(sum(weight),0) INTO remaining FROM public.movements WHERE source_movement_id=m.id AND kind='export';
 SELECT coalesce(sum(CASE WHEN kind='import' THEN weight ELSE -weight END),0) INTO grouped FROM public.movements WHERE warehouse_id IS NOT DISTINCT FROM m.warehouse_id AND material=m.material AND material_spec IS NOT DISTINCT FROM m.material_spec AND ownership=m.ownership AND stock_class='standard' AND (m.ownership='owned' OR party_name IS NOT DISTINCT FROM m.party_name);
 RETURN to_jsonb(m) || jsonb_build_object('available_weight',greatest(0,least(remaining,grouped)));
END $$;
REVOKE ALL ON FUNCTION public.get_rolling_source(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_rolling_source(text) TO authenticated;
CREATE OR REPLACE FUNCTION public.commit_rolling(p_source uuid, p_mode text, p_consumed numeric, p_scrap numeric, p_scrap_notes text, p_rows jsonb, p_request uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE m public.movements; j public.rolling_jobs; r jsonb; outm public.movements; available numeric; grouped numeric; total numeric:=0; used numeric; actor text; labels jsonb:='[]'::jsonb;
BEGIN
 IF auth.uid() IS NULL OR NOT (public.has_role(auth.uid(),'admin') OR public.has_role(auth.uid(),'keeper')) THEN RAISE EXCEPTION 'لا تملك صلاحية تسجيل الدرفلة'; END IF;
 SELECT * INTO m FROM public.movements WHERE id=p_source FOR UPDATE;
 IF NOT FOUND OR m.kind<>'import' OR m.stock_class<>'standard' OR NOT public.can_see_warehouse(m.warehouse_id) THEN RAISE EXCEPTION 'اختر رمز وارد صالح من مستودعك'; END IF;
 IF NOT public.has_role(auth.uid(),'admin') AND NOT EXISTS(SELECT 1 FROM public.warehouses WHERE id=m.warehouse_id AND active AND 'rolling'=ANY(services)) THEN RAISE EXCEPTION 'الدرفلة غير مفعلة لهذا المستودع'; END IF;
 SELECT * INTO j FROM public.rolling_jobs WHERE request_id=p_request;
 IF FOUND THEN RETURN jsonb_build_object('job_id',j.id,'remaining_weight',j.remaining_weight,'labels',coalesce((SELECT jsonb_agg(to_jsonb(x)) FROM public.movements x WHERE x.rolling_job_id=j.id AND x.kind='import'),'[]'::jsonb)); END IF;
 IF p_request IS NULL OR p_mode NOT IN ('full','partial') OR p_scrap IS NULL OR p_scrap<0 OR p_scrap::text IN ('NaN','Infinity','-Infinity') OR jsonb_typeof(p_rows)<>'array' OR jsonb_array_length(p_rows)=0 OR jsonb_array_length(p_rows)>100 THEN RAISE EXCEPTION 'بيانات الدرفلة غير صالحة'; END IF;
 -- Serialize transformations within the warehouse, including different source coils.
 PERFORM 1 FROM public.warehouses WHERE id=m.warehouse_id FOR UPDATE;
 SELECT m.weight-coalesce(sum(weight),0) INTO available FROM public.movements WHERE source_movement_id=m.id AND kind='export';
 SELECT coalesce(sum(CASE WHEN kind='import' THEN weight ELSE -weight END),0) INTO grouped FROM public.movements WHERE warehouse_id IS NOT DISTINCT FROM m.warehouse_id AND material=m.material AND material_spec IS NOT DISTINCT FROM m.material_spec AND ownership=m.ownership AND stock_class='standard' AND (m.ownership='owned' OR party_name IS NOT DISTINCT FROM m.party_name);
 available:=greatest(0,least(available,grouped));
 used:=CASE WHEN p_mode='full' THEN available ELSE p_consumed END;
 IF used IS NULL OR used<=0 OR used>available OR used::text IN ('NaN','Infinity','-Infinity') THEN RAISE EXCEPTION 'الوزن المستخدم يتجاوز رصيد الرول المتاح'; END IF;
 FOR r IN SELECT value FROM jsonb_array_elements(p_rows) LOOP
 IF coalesce((r->>'sheet_count')::numeric,0)<=0 OR (r->>'sheet_count')::numeric<>trunc((r->>'sheet_count')::numeric) OR coalesce((r->>'weight_kg')::numeric,0)<=0 OR (r->>'weight_kg')::numeric::text IN ('NaN','Infinity','-Infinity') OR coalesce((r->>'length_cm')::numeric,0)<=0 OR coalesce((r->>'width_cm')::numeric,0)<=0 OR coalesce((r->>'thickness_mm')::numeric,0)<=0 THEN RAISE EXCEPTION 'أدخل العدد والأبعاد والسماكة ووزن الألواح لكل سطر'; END IF;
 total:=total+(r->>'weight_kg')::numeric;
 END LOOP;
 IF abs(used-total-p_scrap)>0.001 THEN RAISE EXCEPTION 'الوزن المستخدم يجب أن يساوي وزن الألواح مع الهالك'; END IF;
 SELECT full_name INTO actor FROM public.user_roles WHERE user_id=auth.uid() LIMIT 1;
 INSERT INTO public.rolling_jobs(qr_code,movement_id,created_by,created_by_name,warehouse_id,mode,consumed_weight,output_weight,scrap_weight,remaining_weight,scrap_notes,request_id) VALUES(m.qr_code,m.id,auth.uid(),actor,m.warehouse_id,p_mode,used,total,p_scrap,available-used,nullif(p_scrap_notes,''),p_request) RETURNING * INTO j;
 INSERT INTO public.movements(kind,ownership,weight,material,material_spec,party_name,created_by,created_by_name,warehouse_id,source_movement_id,rolling_job_id,notes) VALUES('export',m.ownership,used,m.material,m.material_spec,m.party_name,auth.uid(),actor,m.warehouse_id,m.id,j.id,'صرف للتشغيل — درفلة '||m.qr_code);
 FOR r IN SELECT value FROM jsonb_array_elements(p_rows) LOOP
 INSERT INTO public.movements(kind,ownership,weight,material,material_spec,party_name,created_by,created_by_name,warehouse_id,rolling_job_id,stock_class,item_count,notes) VALUES('import',m.ownership,(r->>'weight_kg')::numeric,m.material,concat_ws(' · ',nullif(m.material_spec,''),(r->>'length_cm')||' × '||(r->>'width_cm')||' سم', 'سماكة '||(r->>'thickness_mm')||' مم'),m.party_name,auth.uid(),actor,m.warehouse_id,j.id,'sheets',(r->>'sheet_count')::integer,'ألواح ناتجة عن '||m.qr_code) RETURNING * INTO outm;
 INSERT INTO public.rolling_sheets(job_id,sheet_count,length_cm,width_cm,thickness_mm,weight_kg,output_movement_id) VALUES(j.id,(r->>'sheet_count')::integer,(r->>'length_cm')::numeric,(r->>'width_cm')::numeric,(r->>'thickness_mm')::numeric,(r->>'weight_kg')::numeric,outm.id);
 labels:=labels||jsonb_build_array(to_jsonb(outm));
 END LOOP;
 IF p_scrap>0 THEN
 INSERT INTO public.movements(kind,ownership,weight,material,material_spec,party_name,created_by,created_by_name,warehouse_id,rolling_job_id,stock_class,notes) VALUES('import',m.ownership,p_scrap,m.material,m.material_spec,m.party_name,auth.uid(),actor,m.warehouse_id,j.id,'scrap',nullif(p_scrap_notes,'')) RETURNING * INTO outm;
 labels:=labels||jsonb_build_array(to_jsonb(outm));
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_name,action,table_name,record_id,new_data) VALUES(auth.uid(),actor,'rolling_conversion','rolling_jobs',j.id::text,to_jsonb(j));
 RETURN jsonb_build_object('job_id',j.id,'remaining_weight',available-used,'labels',labels);
END $$;
REVOKE ALL ON FUNCTION public.commit_rolling(uuid,text,numeric,numeric,text,jsonb,uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.commit_rolling(uuid,text,numeric,numeric,text,jsonb,uuid) TO authenticated;
CREATE OR REPLACE FUNCTION public.protect_rolling_ledger() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
BEGIN
 IF TG_TABLE_NAME='movements' THEN
 IF OLD.rolling_job_id IS NOT NULL OR EXISTS(SELECT 1 FROM public.rolling_jobs WHERE movement_id=OLD.id AND mode IS NOT NULL) OR (TG_OP='UPDATE' AND NEW.rolling_job_id IS NOT NULL) THEN
 IF TG_OP='DELETE' OR (to_jsonb(NEW)-ARRAY['verified','verified_by_name','verified_at']) IS DISTINCT FROM (to_jsonb(OLD)-ARRAY['verified','verified_by_name','verified_at']) THEN RAISE EXCEPTION 'لا يمكن تعديل أو حذف حركة مرتبطة بتحويل درفلة'; END IF;
 END IF;
 ELSIF TG_TABLE_NAME='rolling_jobs' THEN
 IF OLD.mode IS NOT NULL THEN RAISE EXCEPTION 'عملية التحويل مثبتة ولا يمكن تعديلها أو حذفها'; END IF;
 ELSE
 IF EXISTS(SELECT 1 FROM public.rolling_jobs WHERE id=OLD.job_id AND mode IS NOT NULL) THEN RAISE EXCEPTION 'الألواح مرتبطة بتحويل مخزون مثبت'; END IF;
 END IF;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF; RETURN NEW;
END $$;
CREATE TRIGGER protect_rolling_movements BEFORE UPDATE OR DELETE ON public.movements FOR EACH ROW EXECUTE FUNCTION public.protect_rolling_ledger();
CREATE TRIGGER protect_rolling_jobs BEFORE UPDATE OR DELETE ON public.rolling_jobs FOR EACH ROW EXECUTE FUNCTION public.protect_rolling_ledger();
CREATE TRIGGER protect_rolling_sheets BEFORE UPDATE OR DELETE ON public.rolling_sheets FOR EACH ROW EXECUTE FUNCTION public.protect_rolling_ledger();