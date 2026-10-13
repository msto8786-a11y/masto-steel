ALTER TYPE public.app_role ADD VALUE IF NOT EXISTS 'manager';
CREATE OR REPLACE FUNCTION public.can_see_warehouse(_wh uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT public.has_role(auth.uid(),'admin')
    OR EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = auth.uid() AND role::text = 'manager')
    OR (public.is_staff(auth.uid()) AND _wh IS NOT DISTINCT FROM public.current_warehouse())
$$;