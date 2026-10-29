CREATE OR REPLACE FUNCTION public.set_movement_code() RETURNS trigger LANGUAGE plpgsql SET search_path=public AS $$
BEGIN
  IF NEW.kind='import' AND NEW.rolling_job_id IS NOT NULL AND NEW.stock_class='sheets' THEN
    NEW.material := 'لوح مدرفل';
  END IF;
  IF NEW.qr_code IS NULL OR NEW.qr_code ~ '^M[0-9]+$' THEN
    NEW.qr_code := (CASE
      WHEN NEW.material ~ '(رول|روله|لفة)' THEN 'ر'
      WHEN NEW.stock_class='sheets' OR NEW.material ~ 'لوح' THEN 'ل'
      ELSE 'م' END) || coalesce(substring(NEW.qr_code from '[0-9]+$'), nextval('public.qr_seq')::text);
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS a_set_movement_code ON public.movements;
CREATE TRIGGER a_set_movement_code BEFORE INSERT ON public.movements FOR EACH ROW EXECUTE FUNCTION public.set_movement_code();
ALTER TABLE public.movements DISABLE TRIGGER USER;
UPDATE public.movements SET material='لوح مدرفل' WHERE kind='import' AND rolling_job_id IS NOT NULL AND stock_class='sheets';
ALTER TABLE public.movements ENABLE TRIGGER USER;