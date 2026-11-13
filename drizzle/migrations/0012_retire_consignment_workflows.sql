ALTER TABLE public.movements ADD CONSTRAINT movements_owned_only CHECK (ownership = 'owned') NOT VALID;
ALTER TABLE public.movements ADD CONSTRAINT movements_active_stock_classes CHECK (stock_class IN ('standard', 'sheets', 'scrap')) NOT VALID;
REVOKE ALL ON TABLE public.trust_owners FROM anon, authenticated;
COMMENT ON TABLE public.trust_owners IS 'DEPRECATED: consignment feature retired; no application access or new records.';
REVOKE EXECUTE ON FUNCTION public.get_rolled_trust(text) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.export_rolled_trust(text,text) FROM PUBLIC, anon, authenticated;
COMMENT ON FUNCTION public.get_rolled_trust(text) IS 'DEPRECATED: consignment feature retired; execution disabled.';
COMMENT ON FUNCTION public.export_rolled_trust(text,text) IS 'DEPRECATED: consignment feature retired; execution disabled.';
DO $migration$
DECLARE definition text;
BEGIN
SELECT pg_get_functiondef('public.commit_rolling(uuid,text,numeric,numeric,text,jsonb,uuid)'::regprocedure) INTO definition;
definition := replace(definition, 'm.stock_class<>''standard'' OR', 'm.stock_class<>''standard'' OR m.ownership<>''owned'' OR');
definition := replace(definition, 'x.stock_class IN (''sheets'',''trust_rolled'')', 'x.stock_class=''sheets''');
definition := replace(definition, 'CASE WHEN m.ownership=''trust'' THEN ''trust_rolled'' ELSE ''sheets'' END', '''sheets''');
definition := replace(definition, ' AND (m.ownership=''owned'' OR party_name IS NOT DISTINCT FROM m.party_name)', '');
EXECUTE definition;
SELECT pg_get_functiondef('public.get_rolling_source(text)'::regprocedure) INTO definition;
definition := replace(definition, 'stock_class=''standard'';', 'stock_class=''standard'' AND ownership=''owned'';');
definition := replace(definition, ' AND (m.ownership=''owned'' OR party_name IS NOT DISTINCT FROM m.party_name)', '');
EXECUTE definition;
END $migration$;
CREATE OR REPLACE FUNCTION public.set_movement_code() RETURNS trigger LANGUAGE plpgsql SET search_path=public AS $function$
BEGIN
IF NEW.kind='import' AND NEW.rolling_job_id IS NOT NULL AND NEW.stock_class='sheets' THEN NEW.material := 'لوح مدرفل'; END IF;
IF NEW.qr_code IS NULL OR NEW.qr_code ~ '^M[0-9]+$' THEN
NEW.qr_code := (CASE WHEN NEW.material ~ '(رول|روله|لفة)' THEN 'R' WHEN NEW.stock_class='sheets' OR NEW.material ~ 'لوح' THEN 'L' ELSE 'M' END) || coalesce(substring(NEW.qr_code from '[0-9]+$'), nextval('public.qr_seq')::text);
END IF;
RETURN NEW;
END $function$;