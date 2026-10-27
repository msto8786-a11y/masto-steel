DROP POLICY IF EXISTS "movements admin delete" ON public.movements;

CREATE OR REPLACE FUNCTION public.block_movement_deletion() RETURNS trigger LANGUAGE plpgsql SET search_path=public AS $$
BEGIN
 IF current_user NOT IN ('postgres','service_role') THEN
 RAISE EXCEPTION 'سجلات الحركات لا تُحذف؛ تُصحَّح الأخطاء بالتعديل أو بتسجيل حركة تصحيح';
 END IF;
 RETURN OLD;
END $$;

DROP TRIGGER IF EXISTS block_movement_deletion ON public.movements;
CREATE TRIGGER block_movement_deletion BEFORE DELETE ON public.movements FOR EACH ROW EXECUTE FUNCTION public.block_movement_deletion();

COMMENT ON TABLE public.movements IS 'سجل الحركات: يُسمح بالتعديل فقط مع تسجيل كل تغيير في سجل التدقيق؛ الحذف ممنوع.';