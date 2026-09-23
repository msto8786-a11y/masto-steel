CREATE POLICY "warehouse read" ON storage.objects FOR SELECT TO authenticated USING (bucket_id = 'warehouse');
CREATE POLICY "warehouse upload" ON storage.objects FOR INSERT TO authenticated WITH CHECK (bucket_id = 'warehouse');
CREATE POLICY "warehouse admin delete" ON storage.objects FOR DELETE TO authenticated USING (bucket_id = 'warehouse' AND public.has_role(auth.uid(),'admin'));