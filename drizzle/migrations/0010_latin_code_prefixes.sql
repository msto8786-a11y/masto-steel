CREATE OR REPLACE FUNCTION public.set_movement_code() RETURNS trigger LANGUAGE plpgsql SET search_path=public AS $$
BEGIN
  IF NEW.kind='import' AND NEW.rolling_job_id IS NOT NULL AND NEW.stock_class='sheets' THEN
    NEW.material := 'لوح مدرفل';
  END IF;
  IF NEW.qr_code IS NULL OR NEW.qr_code ~ '^M[0-9]+$' THEN
    NEW.qr_code := (CASE
      WHEN NEW.material ~ '(رول|روله|لفة)' THEN 'R'
      WHEN NEW.stock_class='sheets' OR NEW.material ~ 'لوح' THEN 'L'
      ELSE 'M' END) || coalesce(substring(NEW.qr_code from '[0-9]+$'), nextval('public.qr_seq')::text);
  END IF;
  RETURN NEW;
END $$;
ALTER TABLE public.invoices ALTER COLUMN invoice_number SET DEFAULT ('F' || nextval('public.invoice_seq')::text);