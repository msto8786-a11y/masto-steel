ALTER TABLE public.manager_bot_settings ADD COLUMN conversation_id uuid NOT NULL DEFAULT gen_random_uuid();
ALTER TABLE public.manager_bot_drafts ADD COLUMN actor_id uuid, ADD COLUMN warehouse_id uuid REFERENCES public.warehouses(id), ADD COLUMN conversation_id uuid;
CREATE TABLE public.manager_bot_memory (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 conversation_id uuid NOT NULL,
 actor_id uuid NOT NULL,
 warehouse_id uuid NOT NULL REFERENCES public.warehouses(id),
 chat_id bigint NOT NULL,
 role text NOT NULL CHECK (role IN ('user','assistant')),
 content text NOT NULL CHECK (char_length(content) <= 4000),
 created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT ON public.manager_bot_memory TO service_role;
GRANT USAGE, SELECT ON SEQUENCE public.manager_bot_memory_id_seq TO service_role;
ALTER TABLE public.manager_bot_memory ENABLE ROW LEVEL SECURITY;
CREATE INDEX manager_bot_memory_scope_idx ON public.manager_bot_memory(conversation_id, actor_id, warehouse_id, chat_id, id DESC);