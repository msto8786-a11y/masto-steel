ALTER TABLE public.material_specs ADD COLUMN material_id uuid REFERENCES public.materials(id) ON DELETE CASCADE;
CREATE INDEX IF NOT EXISTS idx_material_specs_material ON public.material_specs(material_id);
ALTER TABLE public.telegram_settings
  ADD COLUMN archive_link_code text NOT NULL DEFAULT encode(extensions.gen_random_bytes(12), 'hex'),
  ADD COLUMN archive_chat_id bigint;