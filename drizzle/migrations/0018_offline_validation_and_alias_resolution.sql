DO $$ DECLARE definition text; BEGIN SELECT pg_get_functiondef('public.sync_offline_operation(uuid,uuid,text,timestamptz,jsonb)'::regprocedure) INTO definition; definition:=replace(definition,'FUNCTION public.sync_offline_operation(','FUNCTION public.offline_operation_core('); EXECUTE definition; END $$;
REVOKE ALL ON FUNCTION public.offline_operation_core(uuid,uuid,text,timestamptz,jsonb) FROM PUBLIC,anon,authenticated;
CREATE OR REPLACE FUNCTION public.sync_offline_operation(p_id uuid,p_warehouse uuid,p_type text,p_occurred timestamptz,p_data jsonb) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE src public.movements; r jsonb; result jsonb; allowed boolean; BEGIN
IF auth.uid() IS NULL THEN RAISE EXCEPTION 'يرجى تسجيل الدخول'; END IF;
IF p_type IN ('verify','invoice_verify','customer_verify') THEN allowed:=public.has_role(auth.uid(),'admin') OR public.has_role(auth.uid(),'accountant'); ELSE allowed:=public.has_role(auth.uid(),'admin') OR public.has_role(auth.uid(),'keeper'); END IF;
IF NOT coalesce(allowed,false) OR NOT public.can_see_warehouse(p_warehouse) THEN RAISE EXCEPTION 'لا تملك صلاحية هذه العملية'; END IF;
IF p_type IN ('import','export') THEN
IF NOT coalesce((p_data->>'weight')::numeric>0 AND (p_data->>'weight')::numeric<1000000000,false) OR coalesce(p_data->>'stock_class','') NOT IN ('standard','sheets') OR coalesce(p_data->>'material_spec','') !~ '^[0-9]+([.][0-9]+)?×[0-9]+([.][0-9]+)?(×[0-9]+([.][0-9]+)?)?$' THEN RAISE EXCEPTION 'وزن أو مواصفات غير صالحة'; END IF;
FOR r IN SELECT to_jsonb(value) FROM regexp_split_to_table(p_data->>'material_spec','×') value LOOP IF (r#>>'{}')::numeric<=0 THEN RAISE EXCEPTION 'الأبعاد يجب أن تكون موجبة'; END IF; END LOOP;
IF (p_data->>'material' ~ '(رول|روله|لفة)' AND (p_data->>'stock_class'<>'standard' OR array_length(string_to_array(p_data->>'material_spec','×'),1)<>2)) OR (p_data->>'material' !~ '(رول|روله|لفة)' AND array_length(string_to_array(p_data->>'material_spec','×'),1)<>3) THEN RAISE EXCEPTION 'الرول سماكة وعرض وبقية المواد سماكة وعرض وطول'; END IF;
ELSIF p_type='rolling' THEN
SELECT * INTO src FROM public.movements WHERE id=(p_data->>'source')::uuid;
FOR r IN SELECT value FROM jsonb_array_elements(p_data->'rows') LOOP
IF NOT coalesce((r->>'thickness_mm')::numeric=split_part(src.material_spec,'×',1)::numeric AND (r->>'width_cm')::numeric=split_part(src.material_spec,'×',2)::numeric,false) THEN RAISE EXCEPTION 'سماكة وعرض الألواح يجب أن يطابقا الرول'; END IF; END LOOP;
ELSIF p_type='invoice' THEN
FOR r IN SELECT value FROM jsonb_array_elements(p_data->'items') LOOP
IF NOT coalesce((r->>'weight')::numeric>0 AND (r->>'weight')::numeric<1000000000,false) THEN RAISE EXCEPTION 'وزن البند غير صالح'; END IF; END LOOP;
END IF;
IF p_type='invoice_verify' THEN
PERFORM pg_advisory_xact_lock(hashtextextended(auth.uid()::text||p_id::text,0));
SELECT o.result INTO result FROM public.offline_receipts o WHERE user_id=auth.uid() AND operation_id=p_id AND operation_type=p_type AND payload=p_data AND occurred_at=p_occurred AND warehouse_id=p_warehouse;
IF FOUND THEN RETURN result; END IF;
IF EXISTS(SELECT 1 FROM public.offline_receipts WHERE user_id=auth.uid() AND operation_id=p_id) THEN RAISE EXCEPTION 'معرف مستخدم سابقاً'; END IF;
IF p_occurred IS NULL OR p_occurred>now()+interval '10 minutes' OR NOT EXISTS(SELECT 1 FROM public.invoices WHERE id=(p_data->>'id')::uuid AND warehouse_id=p_warehouse) THEN RAISE EXCEPTION 'الفاتورة غير متاحة'; END IF;
PERFORM public.set_invoice_verified((p_data->>'id')::uuid,true);
UPDATE public.invoices SET verified_at=p_occurred WHERE id=(p_data->>'id')::uuid;
SELECT to_jsonb(i) INTO result FROM public.invoices i WHERE id=(p_data->>'id')::uuid;
INSERT INTO public.offline_receipts(user_id,operation_id,warehouse_id,operation_type,occurred_at,payload,result) VALUES(auth.uid(),p_id,p_warehouse,p_type,p_occurred,p_data,result);
RETURN result;
END IF;
RETURN public.offline_operation_core(p_id,p_warehouse,p_type,p_occurred,p_data);
END $$;
REVOKE ALL ON FUNCTION public.sync_offline_operation(uuid,uuid,text,timestamptz,jsonb) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.sync_offline_operation(uuid,uuid,text,timestamptz,jsonb) TO authenticated;
CREATE OR REPLACE FUNCTION public.resolve_offline_code(p_code text) RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$ SELECT to_jsonb(a) FROM public.offline_code_aliases a WHERE lower(a.code)=lower(trim(p_code)) AND auth.uid() IS NOT NULL AND public.can_see_warehouse(a.warehouse_id) LIMIT 1 $$;
REVOKE ALL ON FUNCTION public.resolve_offline_code(text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.resolve_offline_code(text) TO authenticated;