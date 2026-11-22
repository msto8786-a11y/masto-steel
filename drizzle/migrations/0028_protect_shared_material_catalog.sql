ALTER POLICY "materials read" ON public.materials USING (public.is_staff(auth.uid()));
ALTER POLICY "materials insert" ON public.materials WITH CHECK (public.is_staff(auth.uid()));
ALTER POLICY "specs read" ON public.material_specs USING (public.is_staff(auth.uid()));
ALTER POLICY "specs insert" ON public.material_specs WITH CHECK (public.is_staff(auth.uid()));
REVOKE ALL PRIVILEGES ON TABLE public.materials, public.material_specs FROM anon;
GRANT SELECT, INSERT ON TABLE public.materials, public.material_specs TO authenticated;