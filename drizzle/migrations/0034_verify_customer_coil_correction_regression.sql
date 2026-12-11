-- Exercise the live RPC and constraint; every fixture is rolled back together.
DO $$
DECLARE
  actor uuid := gen_random_uuid();
  wh uuid := gen_random_uuid();
  fixture_order uuid := gen_random_uuid();
  before_row jsonb;
  event_action text;
BEGIN
  BEGIN
    PERFORM set_config('request.jwt.claim.sub', actor::text, true);
    INSERT INTO public.user_roles(user_id,role,full_name) VALUES(actor,'modifier','اختبار تصحيح الأمانة');
    INSERT INTO public.warehouses(id,name) VALUES(wh,'مستودع اختبار مؤقت');
    INSERT INTO public.customer_coil_orders(id,code,warehouse_id,owner_name,weight,thickness,width,created_by,created_by_name,verified_at,verified_by_name)
      VALUES(fixture_order,'TEST-'||fixture_order::text,wh,'أمانة اختبار مؤقت',1000,3,1,actor,'اختبار',now(),'اختبار متابعة');
    SELECT to_jsonb(o) INTO before_row FROM public.customer_coil_orders o WHERE id=fixture_order;
    PERFORM public.correct_record('customer_coil_orders',fixture_order,'{"notes":"تصحيح تجريبي"}'::jsonb,before_row,'اختبار حفظ التصحيح');
    IF NOT EXISTS(SELECT 1 FROM public.customer_coil_orders WHERE id=fixture_order AND notes='تصحيح تجريبي' AND verified_at IS NULL AND verified_by_name IS NULL) THEN
      RAISE EXCEPTION 'Correction did not save and invalidate follow-up';
    END IF;
    IF NOT EXISTS(SELECT 1 FROM public.customer_coil_events WHERE customer_coil_events.order_id=fixture_order AND action='corrected' AND details->>'notes'='تصحيح تجريبي') THEN
      RAISE EXCEPTION 'Correction snapshot missing';
    END IF;
    IF NOT EXISTS(SELECT 1 FROM public.audit_logs WHERE record_id=fixture_order::text AND table_name='customer_coil_orders' AND old_data->>'notes'='' AND new_data->>'notes'='تصحيح تجريبي') THEN
      RAISE EXCEPTION 'Correction audit missing';
    END IF;
    FOREACH event_action IN ARRAY ARRAY['received','flattened','delivered','verified'] LOOP
      INSERT INTO public.customer_coil_events(order_id,warehouse_id,action,actor_id,actor_name,details) VALUES(fixture_order,wh,event_action,actor,'اختبار',before_row);
    END LOOP;
    BEGIN
      INSERT INTO public.customer_coil_events(order_id,warehouse_id,action,actor_id,actor_name,details) VALUES(fixture_order,wh,'invalid_action',actor,'اختبار',before_row);
      RAISE EXCEPTION 'Unknown event was accepted';
    EXCEPTION WHEN check_violation THEN
      NULL;
    END;
    RAISE EXCEPTION USING ERRCODE='PT001', MESSAGE='Rollback successful regression fixtures';
  EXCEPTION WHEN SQLSTATE 'PT001' THEN
    NULL;
  END;
  IF EXISTS(SELECT 1 FROM public.customer_coil_orders WHERE id=fixture_order) OR EXISTS(SELECT 1 FROM public.warehouses WHERE id=wh) OR EXISTS(SELECT 1 FROM public.user_roles WHERE user_id=actor) OR EXISTS(SELECT 1 FROM public.audit_logs WHERE record_id=fixture_order::text) THEN
    RAISE EXCEPTION 'Regression fixtures were not rolled back';
  END IF;
END $$;
