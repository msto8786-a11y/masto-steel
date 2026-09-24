CREATE OR REPLACE FUNCTION public.is_staff(_user_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$ SELECT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = _user_id) $$;
REVOKE EXECUTE ON FUNCTION public.is_staff(uuid) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.is_staff(uuid) TO authenticated, service_role;

ALTER TABLE public.movements ADD COLUMN IF NOT EXISTS verified boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS verified_by_name text, ADD COLUMN IF NOT EXISTS verified_at timestamptz;

DROP POLICY IF EXISTS "invoices read" ON public.invoices;
CREATE POLICY "invoices read" ON public.invoices FOR SELECT TO authenticated USING (public.is_staff(auth.uid()));
DROP POLICY IF EXISTS "rolling read" ON public.rolling_jobs;
CREATE POLICY "rolling read" ON public.rolling_jobs FOR SELECT TO authenticated USING (public.is_staff(auth.uid()));
DROP POLICY IF EXISTS "items read" ON public.invoice_items;
CREATE POLICY "items read" ON public.invoice_items FOR SELECT TO authenticated USING (public.is_staff(auth.uid()));
DROP POLICY IF EXISTS "items insert" ON public.invoice_items;
CREATE POLICY "items insert" ON public.invoice_items FOR INSERT TO authenticated
  WITH CHECK (EXISTS (SELECT 1 FROM public.invoices i WHERE i.id = invoice_id AND (i.created_by = auth.uid() OR public.has_role(auth.uid(),'admin'))));

CREATE OR REPLACE FUNCTION public.set_movement_verified(_id uuid, _verified boolean)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE _name text;
BEGIN
  IF NOT (public.has_role(auth.uid(),'accountant') OR public.has_role(auth.uid(),'admin')) THEN
    RAISE EXCEPTION 'not allowed';
  END IF;
  SELECT full_name INTO _name FROM public.user_roles WHERE user_id = auth.uid() LIMIT 1;
  UPDATE public.movements SET verified = _verified,
    verified_by_name = CASE WHEN _verified THEN _name END,
    verified_at = CASE WHEN _verified THEN now() END
  WHERE id = _id;
END $$;
REVOKE EXECUTE ON FUNCTION public.set_movement_verified(uuid, boolean) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.set_movement_verified(uuid, boolean) TO authenticated;