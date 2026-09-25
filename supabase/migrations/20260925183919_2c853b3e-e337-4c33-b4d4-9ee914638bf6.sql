CREATE EXTENSION IF NOT EXISTS pg_cron;
CREATE EXTENSION IF NOT EXISTS pg_net;
ALTER TABLE public.telegram_settings ADD COLUMN IF NOT EXISTS cron_token text not null default encode(extensions.gen_random_bytes(24), 'hex');