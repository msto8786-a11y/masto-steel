ALTER TABLE public.movements ADD COLUMN IF NOT EXISTS invoice_number text;
ALTER TABLE public.invoice_items ADD COLUMN IF NOT EXISTS material_spec text;
ALTER TABLE public.invoices
  ADD COLUMN IF NOT EXISTS priced boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS priced_at timestamptz,
  ADD COLUMN IF NOT EXISTS priced_total numeric,
  ADD COLUMN IF NOT EXISTS telegram_message_id bigint,
  ADD COLUMN IF NOT EXISTS verified boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS verified_by_name text,
  ADD COLUMN IF NOT EXISTS verified_at timestamptz;

CREATE TABLE public.trust_owners (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL UNIQUE,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.trust_owners TO authenticated;
GRANT ALL ON public.trust_owners TO service_role;
ALTER TABLE public.trust_owners ENABLE ROW LEVEL SECURITY;
CREATE POLICY "owners read" ON public.trust_owners FOR SELECT TO authenticated USING (public.is_staff(auth.uid()));
CREATE POLICY "owners insert" ON public.trust_owners FOR INSERT TO authenticated WITH CHECK (public.is_staff(auth.uid()));
CREATE POLICY "owners admin update" ON public.trust_owners FOR UPDATE TO authenticated USING (public.has_role(auth.uid(),'admin'));
CREATE POLICY "owners admin delete" ON public.trust_owners FOR DELETE TO authenticated USING (public.has_role(auth.uid(),'admin'));

CREATE TABLE public.telegram_settings (
  id int PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  link_code text NOT NULL DEFAULT encode(gen_random_bytes(12),'hex'),
  chat_id bigint,
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT ALL ON public.telegram_settings TO service_role;
ALTER TABLE public.telegram_settings ENABLE ROW LEVEL SECURITY;
INSERT INTO public.telegram_settings (id) VALUES (1) ON CONFLICT DO NOTHING;

DROP POLICY IF EXISTS "sheets read" ON public.rolling_sheets;
CREATE POLICY "sheets read" ON public.rolling_sheets FOR SELECT TO authenticated USING (public.is_staff(auth.uid()));

CREATE OR REPLACE FUNCTION public.set_movement_verified(_id uuid, _verified boolean)
 RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $$
DECLARE _name text;
BEGIN
  IF public.has_role(auth.uid(),'admin') THEN NULL;
  ELSIF public.has_role(auth.uid(),'accountant') THEN
    IF NOT _verified THEN RAISE EXCEPTION 'only admin can unverify'; END IF;
  ELSE RAISE EXCEPTION 'not allowed'; END IF;
  SELECT full_name INTO _name FROM public.user_roles WHERE user_id = auth.uid() LIMIT 1;
  UPDATE public.movements SET verified = _verified,
    verified_by_name = CASE WHEN _verified THEN _name END,
    verified_at = CASE WHEN _verified THEN now() END
  WHERE id = _id AND (public.has_role(auth.uid(),'admin') OR verified = false);
END $$;

CREATE OR REPLACE FUNCTION public.set_invoice_verified(_id uuid, _verified boolean)
 RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $$
DECLARE _name text;
BEGIN
  IF public.has_role(auth.uid(),'admin') THEN NULL;
  ELSIF public.has_role(auth.uid(),'accountant') THEN
    IF NOT _verified THEN RAISE EXCEPTION 'only admin can unverify'; END IF;
  ELSE RAISE EXCEPTION 'not allowed'; END IF;
  SELECT full_name INTO _name FROM public.user_roles WHERE user_id = auth.uid() LIMIT 1;
  UPDATE public.invoices SET verified = _verified,
    verified_by_name = CASE WHEN _verified THEN _name END,
    verified_at = CASE WHEN _verified THEN now() END
  WHERE id = _id AND (public.has_role(auth.uid(),'admin') OR verified = false);
END $$;
REVOKE EXECUTE ON FUNCTION public.set_invoice_verified(uuid, boolean) FROM anon, public;
GRANT EXECUTE ON FUNCTION public.set_invoice_verified(uuid, boolean) TO authenticated;