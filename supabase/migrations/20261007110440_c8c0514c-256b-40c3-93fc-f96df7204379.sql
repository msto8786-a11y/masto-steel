REVOKE EXECUTE ON FUNCTION public.current_warehouse() FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.can_see_warehouse(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.current_warehouse() TO authenticated;
GRANT EXECUTE ON FUNCTION public.can_see_warehouse(uuid) TO authenticated;