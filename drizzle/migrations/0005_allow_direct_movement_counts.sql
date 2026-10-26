CREATE OR REPLACE FUNCTION public.guard_rolling_records() RETURNS trigger LANGUAGE plpgsql SET search_path=public AS $$
BEGIN
 IF TG_TABLE_NAME='movements' THEN
 IF (NEW.stock_class NOT IN ('standard','sheets') OR NEW.rolling_job_id IS NOT NULL OR NEW.source_movement_id IS NOT NULL OR NEW.item_count < 0) AND current_user NOT IN ('postgres','service_role') THEN RAISE EXCEPTION 'تُنشأ أرصدة التحويل من شاشة الدرفلة فقط'; END IF;
 ELSIF TG_TABLE_NAME='rolling_jobs' THEN
 IF NEW.request_id IS NOT NULL OR NEW.mode IS NOT NULL THEN
 IF current_user NOT IN ('postgres','service_role') THEN RAISE EXCEPTION 'استخدم عملية تحويل الدرفلة'; END IF;
 IF NEW.request_id IS NULL OR NEW.mode IS NULL OR NEW.mode NOT IN ('full','partial') OR NEW.consumed_weight IS NULL OR NEW.output_weight IS NULL OR NEW.scrap_weight IS NULL OR NEW.remaining_weight IS NULL OR NEW.consumed_weight<=0 OR NEW.output_weight<=0 OR NEW.scrap_weight<0 OR NEW.remaining_weight<0 OR NEW.consumed_weight::text IN ('NaN','Infinity','-Infinity') OR NEW.output_weight::text IN ('NaN','Infinity','-Infinity') OR NEW.scrap_weight::text IN ('NaN','Infinity','-Infinity') OR NEW.remaining_weight::text IN ('NaN','Infinity','-Infinity') OR abs(NEW.consumed_weight-NEW.output_weight-NEW.scrap_weight)>0.001 THEN RAISE EXCEPTION 'أوزان التحويل غير متوازنة'; END IF;
 END IF;
 ELSE
 IF NEW.output_movement_id IS NOT NULL THEN
 IF current_user NOT IN ('postgres','service_role') THEN RAISE EXCEPTION 'الألواح تُنشأ ضمن التحويل فقط'; END IF;
 IF NEW.weight_kg IS NULL OR NEW.weight_kg<=0 OR NEW.length_cm IS NULL OR NEW.width_cm IS NULL OR NEW.thickness_mm IS NULL OR NEW.length_cm<=0 OR NEW.width_cm<=0 OR NEW.thickness_mm<=0 OR NEW.length_cm::text IN ('NaN','Infinity','-Infinity') OR NEW.width_cm::text IN ('NaN','Infinity','-Infinity') OR NEW.thickness_mm::text IN ('NaN','Infinity','-Infinity') THEN RAISE EXCEPTION 'أبعاد الألواح غير صالحة'; END IF;
 END IF;
 END IF;
 RETURN NEW;
END $$;