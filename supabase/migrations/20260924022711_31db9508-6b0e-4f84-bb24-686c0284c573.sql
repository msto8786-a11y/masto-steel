DROP POLICY IF EXISTS "movements read" ON public.movements;
CREATE POLICY "movements read" ON public.movements FOR SELECT TO authenticated USING (public.is_staff(auth.uid()));
DROP POLICY IF EXISTS "sheets insert" ON public.rolling_sheets;
CREATE POLICY "sheets insert" ON public.rolling_sheets FOR INSERT TO authenticated
  WITH CHECK (EXISTS (SELECT 1 FROM public.rolling_jobs j WHERE j.id = job_id AND (j.created_by = auth.uid() OR public.has_role(auth.uid(),'admin'))));