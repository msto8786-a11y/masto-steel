CREATE OR REPLACE FUNCTION public.finance_access(p_wh uuid, p_mode text DEFAULT 'read'::text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$ SELECT false $$;

DO $$
DECLARE t text; f record;
BEGIN
  FOREACH t IN ARRAY ARRAY['finance_accounts','finance_documents','finance_lines','finance_parties','finance_periods','manager_bot_drafts','manager_bot_memory','manager_bot_settings'] LOOP
    EXECUTE format('REVOKE ALL PRIVILEGES ON TABLE public.%I FROM PUBLIC, anon, authenticated', t);
    EXECUTE format('COMMENT ON TABLE public.%I IS %L', t, 'DEPRECATED: financial expansion and manager bookkeeping bot retired; historical records retained, no application access.');
  END LOOP;
  FOR f IN SELECT p.oid::regprocedure AS signature FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname LIKE 'finance\_%' ESCAPE '\' LOOP
    EXECUTE format('REVOKE EXECUTE ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', f.signature);
  END LOOP;
END $$;