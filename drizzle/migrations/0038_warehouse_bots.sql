CREATE TABLE public.warehouse_bots (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  warehouse_id uuid NOT NULL REFERENCES public.warehouses(id) ON DELETE CASCADE,
  kind text NOT NULL CHECK (kind IN ('invoice','archive')),
  bot_token text NOT NULL,
  bot_username text NOT NULL DEFAULT '',
  chat_id bigint,
  receives_replies boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (warehouse_id, kind)
);
ALTER TABLE public.warehouse_bots ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.warehouse_bots FROM PUBLIC, anon, authenticated;
GRANT ALL ON public.warehouse_bots TO service_role;
COMMENT ON TABLE public.warehouse_bots IS 'Per-warehouse Telegram bots (invoice pricing, daily archive). Server-only: tokens never reach clients.';