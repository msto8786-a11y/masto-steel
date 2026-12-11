CREATE OR REPLACE FUNCTION public.can_see_warehouse(_wh uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT EXISTS(SELECT 1 FROM public.user_roles WHERE user_id=auth.uid() AND (role::text IN ('admin','modifier') OR (_wh IS NOT NULL AND warehouse_id=_wh AND role::text IN ('keeper','accountant','manager'))));
$$;
CREATE OR REPLACE FUNCTION public.current_warehouse() RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT warehouse_id FROM public.user_roles WHERE user_id=auth.uid() ORDER BY CASE role::text WHEN 'admin' THEN 0 WHEN 'modifier' THEN 1 WHEN 'manager' THEN 2 WHEN 'accountant' THEN 3 ELSE 4 END LIMIT 1;
$$;
ALTER POLICY "wh staff read" ON public.warehouses USING (public.can_see_warehouse(id));
ALTER POLICY "daily_reports_management_read" ON public.daily_reports USING ((select public.has_role((select auth.uid()),'admin')));
ALTER POLICY "audit admin read" ON public.audit_logs USING (EXISTS(SELECT 1 FROM public.user_roles WHERE user_id=(select auth.uid()) AND role::text IN ('admin','modifier')));
ALTER POLICY "archives insert" ON public.archives WITH CHECK (created_by=(select auth.uid()) AND public.can_see_warehouse(warehouse_id));
CREATE INDEX IF NOT EXISTS user_roles_user_warehouse_idx ON public.user_roles(user_id,warehouse_id);

CREATE OR REPLACE FUNCTION public.set_movement_verified(_id uuid,_verified boolean) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE actor text; wh uuid; BEGIN
 IF public.has_role(auth.uid(),'admin') THEN NULL;
 ELSIF public.has_role(auth.uid(),'accountant') AND _verified THEN NULL;
 ELSE RAISE EXCEPTION 'التأكيد للمحاسبة، وإلغاء التأكيد للإدارة فقط'; END IF;
 SELECT warehouse_id INTO wh FROM public.movements WHERE id=_id FOR UPDATE;
 IF NOT FOUND OR NOT public.can_see_warehouse(wh) THEN RAISE EXCEPTION 'الحركة غير متاحة في مستودعك'; END IF;
 SELECT full_name INTO actor FROM public.user_roles WHERE user_id=auth.uid() LIMIT 1;
 UPDATE public.movements SET verified=_verified,verified_by_name=CASE WHEN _verified THEN actor END,verified_at=CASE WHEN _verified THEN now() END WHERE id=_id AND (public.has_role(auth.uid(),'admin') OR NOT verified);
END $$;
CREATE OR REPLACE FUNCTION public.set_invoice_verified(_id uuid,_verified boolean) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE actor text; wh uuid; BEGIN
 IF public.has_role(auth.uid(),'admin') THEN NULL;
 ELSIF public.has_role(auth.uid(),'accountant') AND _verified THEN NULL;
 ELSE RAISE EXCEPTION 'التأكيد للمحاسبة، وإلغاء التأكيد للإدارة فقط'; END IF;
 SELECT warehouse_id INTO wh FROM public.invoices WHERE id=_id FOR UPDATE;
 IF NOT FOUND OR NOT public.can_see_warehouse(wh) THEN RAISE EXCEPTION 'الفاتورة غير متاحة في مستودعك'; END IF;
 SELECT full_name INTO actor FROM public.user_roles WHERE user_id=auth.uid() LIMIT 1;
 UPDATE public.invoices SET verified=_verified,verified_by_name=CASE WHEN _verified THEN actor END,verified_at=CASE WHEN _verified THEN now() END WHERE id=_id AND (public.has_role(auth.uid(),'admin') OR NOT verified);
END $$;

-- Corrections are row-locked, optimistic and audited in the same transaction. No direct modifier UPDATE grants.
CREATE OR REPLACE FUNCTION public.correct_record(p_table text,p_id uuid,p_patch jsonb,p_expected jsonb,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE allowed text[]; before_row jsonb; after_row jsonb; patch jsonb; assignment text; actor text; wh uuid; parent uuid; parent_before jsonb; parent_after jsonb; bad boolean;
BEGIN
 IF auth.uid() IS NULL OR NOT EXISTS(SELECT 1 FROM public.user_roles WHERE user_id=auth.uid() AND role::text IN ('admin','modifier')) THEN RAISE EXCEPTION 'التصحيح لحساب المعدل فقط'; END IF;
 IF coalesce(length(trim(p_reason)),0)<3 OR length(p_reason)>500 THEN RAISE EXCEPTION 'اكتب سبب التصحيح (3 إلى 500 حرف)'; END IF;
 IF jsonb_typeof(p_patch) IS DISTINCT FROM 'object' OR p_patch='{}'::jsonb THEN RAISE EXCEPTION 'حدد الحقول التي تريد تصحيحها'; END IF;
 CASE p_table
 WHEN 'movements' THEN allowed:=ARRAY['weight','item_count','material','material_spec','party_name','notes'];
 WHEN 'invoices' THEN allowed:=ARRAY['customer_name','driver_name','vehicle_number','gross_weight','net_weight','notes'];
 WHEN 'invoice_items' THEN allowed:=ARRAY['material','material_spec','weight','quantity','unit_price'];
 WHEN 'materials' THEN allowed:=ARRAY['name'];
 WHEN 'material_specs' THEN allowed:=ARRAY['name'];
 WHEN 'customer_coil_orders' THEN allowed:=ARRAY['owner_name','phone','weight','thickness','width','notes','recipient','output_notes'];
 ELSE RAISE EXCEPTION 'هذا النوع لا يقبل التعديل المباشر؛ تحويلات الدرفلة المثبتة محفوظة لحماية الأرصدة'; END CASE;
 IF EXISTS(SELECT 1 FROM jsonb_object_keys(p_patch) k WHERE NOT k=ANY(allowed)) THEN RAISE EXCEPTION 'يتضمن التصحيح حقولاً محمية'; END IF;
 -- Lock warehouse before ledger rows, matching the rolling and export lock order.
 IF p_table='movements' THEN
  SELECT warehouse_id INTO wh FROM public.movements WHERE id=p_id;
  PERFORM 1 FROM public.warehouses WHERE id=wh FOR UPDATE;
 ELSIF p_table='invoice_items' THEN
  SELECT invoice_id INTO parent FROM public.invoice_items WHERE id=p_id;
  SELECT to_jsonb(i) INTO parent_before FROM public.invoices i WHERE id=parent FOR UPDATE;
 END IF;
 EXECUTE format('SELECT to_jsonb(t) FROM public.%I t WHERE id=$1 FOR UPDATE',p_table) INTO before_row USING p_id;
 IF before_row IS NULL THEN RAISE EXCEPTION 'السجل غير موجود'; END IF;
 IF p_expected IS NULL OR before_row IS DISTINCT FROM p_expected THEN RAISE EXCEPTION 'تغير السجل؛ حدّث القائمة ثم أعد التصحيح'; END IF;
 IF p_table='movements' AND ((before_row->>'rolling_job_id') IS NOT NULL OR EXISTS(SELECT 1 FROM public.rolling_jobs WHERE movement_id=p_id AND mode IS NOT NULL)) THEN RAISE EXCEPTION 'هذه الحركة مرتبطة بدرفلة مثبتة؛ لا يمكن تغييرها منفردة'; END IF;
 IF p_table='customer_coil_orders' AND (before_row->>'status')='ready' AND (p_patch ?| ARRAY['weight','thickness','width']) THEN RAISE EXCEPTION 'لا تغير أبعاد أو وزن أمانة مفردة قديمة'; END IF;
 patch:=p_patch;
 IF p_table IN ('movements','invoices') THEN patch:=patch||jsonb_build_object('verified',false,'verified_at',NULL,'verified_by_name',NULL); END IF;
 IF p_table='customer_coil_orders' THEN patch:=patch||jsonb_build_object('verified_at',NULL,'verified_by_name',NULL); END IF;
 after_row:=before_row||patch;
 IF p_table IN ('movements','invoice_items','customer_coil_orders') THEN
  IF after_row->>'weight' IS NULL OR NOT ((after_row->>'weight')::numeric>0 AND (after_row->>'weight')::numeric<1000000000) THEN RAISE EXCEPTION 'الوزن يجب أن يكون موجباً وأقل من مليار كغ'; END IF;
 END IF;
 IF p_table='movements' AND NOT ((after_row->>'item_count')::numeric>=0 AND (after_row->>'item_count')::numeric<1000000000 AND (after_row->>'item_count')::numeric=trunc((after_row->>'item_count')::numeric)) THEN RAISE EXCEPTION 'العدد يجب أن يكون صحيحاً وغير سالب'; END IF;
 IF p_table='invoice_items' THEN
  IF (after_row->>'quantity') IS NOT NULL AND NOT ((after_row->>'quantity')::numeric>=0 AND (after_row->>'quantity')::numeric<1000000000) THEN RAISE EXCEPTION 'العدد غير صالح'; END IF;
  IF (after_row->>'unit_price') IS NOT NULL AND NOT ((after_row->>'unit_price')::numeric>=0 AND (after_row->>'unit_price')::numeric<1000000000) THEN RAISE EXCEPTION 'السعر غير صالح'; END IF;
  patch:=patch||jsonb_build_object('line_total',CASE WHEN after_row->>'unit_price' IS NOT NULL THEN (after_row->>'weight')::numeric/1000*(after_row->>'unit_price')::numeric END);
 END IF;
 IF p_table='invoices' THEN
  IF EXISTS(SELECT 1 FROM jsonb_each_text(after_row) WHERE key IN ('gross_weight','net_weight') AND value IS NOT NULL AND NOT (value::numeric>=0 AND value::numeric<1000000000)) THEN RAISE EXCEPTION 'أوزان الفاتورة غير صالحة'; END IF;
 END IF;
 IF p_table IN ('materials','material_specs') AND coalesce(length(trim(after_row->>'name')),0)=0 THEN RAISE EXCEPTION 'الاسم مطلوب'; END IF;
 IF p_table IN ('movements','invoice_items') AND coalesce(length(trim(after_row->>'material')),0)=0 THEN RAISE EXCEPTION 'اسم المادة مطلوب'; END IF;
 IF p_table='invoices' AND coalesce(length(trim(after_row->>'customer_name')),0)=0 THEN RAISE EXCEPTION 'اسم العميل مطلوب'; END IF;
 IF p_table='customer_coil_orders' AND (after_row->>'status')='delivered' AND coalesce(length(trim(after_row->>'output_notes')),0)=0 THEN RAISE EXCEPTION 'ملاحظة الناتج مطلوبة للأمانة المخرجة'; END IF;
 SELECT string_agg(format('%I=n.%I',key,key),',') INTO assignment FROM jsonb_object_keys(patch) key;
 EXECUTE format('UPDATE public.%I t SET %s FROM jsonb_populate_record(NULL::public.%I,$1) n WHERE t.id=$2 RETURNING to_jsonb(t)',p_table,assignment,p_table) INTO after_row USING before_row||patch,p_id;
 IF p_table='movements' THEN
  SELECT EXISTS(SELECT 1 FROM public.movements WHERE warehouse_id=wh AND ownership='owned' GROUP BY material,material_spec,stock_class HAVING sum(CASE WHEN kind='import' THEN weight ELSE -weight END)<-0.001 OR sum(CASE WHEN kind='import' THEN item_count ELSE -item_count END)<0) INTO bad;
  IF bad THEN RAISE EXCEPTION 'التصحيح يجعل رصيد المادة أو العدد سالباً؛ صحح الحركات المرتبطة أولاً'; END IF;
 END IF;
 SELECT full_name INTO actor FROM public.user_roles WHERE user_id=auth.uid() ORDER BY CASE WHEN role::text='admin' THEN 0 ELSE 1 END LIMIT 1;
 INSERT INTO public.audit_logs(actor_id,actor_name,action,table_name,record_id,old_data,new_data) VALUES(auth.uid(),actor,'تصحيح: '||trim(p_reason),p_table,p_id::text,before_row,after_row);
 IF p_table='invoice_items' THEN
  UPDATE public.invoices SET total=(SELECT coalesce(sum(weight),0) FROM public.invoice_items WHERE invoice_id=parent),priced_total=CASE WHEN priced THEN (SELECT coalesce(sum(line_total),0) FROM public.invoice_items WHERE invoice_id=parent) ELSE priced_total END,verified=false,verified_at=NULL,verified_by_name=NULL WHERE id=parent RETURNING to_jsonb(invoices) INTO parent_after;
  INSERT INTO public.audit_logs(actor_id,actor_name,action,table_name,record_id,old_data,new_data) VALUES(auth.uid(),actor,'إعادة حساب بعد تصحيح بند: '||trim(p_reason),'invoices',parent::text,parent_before,parent_after);
 END IF;
 IF p_table='customer_coil_orders' THEN INSERT INTO public.customer_coil_events(order_id,warehouse_id,action,actor_id,actor_name,details) VALUES(p_id,(after_row->>'warehouse_id')::uuid,'corrected',auth.uid(),coalesce(actor,'المعدل'),after_row); END IF;
 RETURN after_row;
END $$;
REVOKE ALL ON FUNCTION public.correct_record(text,uuid,jsonb,jsonb,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.correct_record(text,uuid,jsonb,jsonb,text) TO authenticated,service_role;
REVOKE ALL ON FUNCTION public.can_see_warehouse(uuid),public.current_warehouse() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.can_see_warehouse(uuid),public.current_warehouse() TO authenticated,service_role;
