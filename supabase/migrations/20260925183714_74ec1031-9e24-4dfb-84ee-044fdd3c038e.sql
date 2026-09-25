CREATE TABLE public.archives (
  id uuid not null default gen_random_uuid() primary key,
  name text,
  notes text,
  image_base64 text not null,
  created_by uuid,
  created_by_name text,
  created_at timestamptz not null default now()
);
GRANT SELECT, INSERT, DELETE ON public.archives TO authenticated;
GRANT ALL ON public.archives TO service_role;
ALTER TABLE public.archives ENABLE ROW LEVEL SECURITY;
CREATE POLICY "archives staff read" ON public.archives FOR SELECT TO authenticated USING (public.is_staff(auth.uid()));
CREATE POLICY "archives insert" ON public.archives FOR INSERT TO authenticated WITH CHECK (created_by = auth.uid());
CREATE POLICY "archives staff delete" ON public.archives FOR DELETE TO authenticated USING (public.is_staff(auth.uid()));