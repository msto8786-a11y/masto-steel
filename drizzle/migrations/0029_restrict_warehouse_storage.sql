DROP POLICY IF EXISTS "warehouse read" ON storage.objects;
DROP POLICY IF EXISTS "warehouse upload" ON storage.objects;
CREATE POLICY "warehouse read" ON storage.objects FOR SELECT TO authenticated
 USING (bucket_id = 'warehouse' AND public.is_staff((select auth.uid())));
CREATE POLICY "warehouse upload" ON storage.objects FOR INSERT TO authenticated
 WITH CHECK (bucket_id = 'warehouse' AND public.is_staff((select auth.uid())) AND owner_id = (select auth.uid()::text));