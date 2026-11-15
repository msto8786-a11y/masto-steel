CREATE TABLE public.manager_bot_settings (
 id int PRIMARY KEY DEFAULT 1 CHECK (id=1),
 link_code text NOT NULL DEFAULT encode(gen_random_bytes(12),'hex'),
 chat_id bigint,
 actor_id uuid,
 warehouse_id uuid REFERENCES public.warehouses(id),
 updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT ALL ON public.manager_bot_settings TO service_role;
ALTER TABLE public.manager_bot_settings ENABLE ROW LEVEL SECURITY;
INSERT INTO public.manager_bot_settings(id) VALUES (1) ON CONFLICT DO NOTHING;

CREATE TABLE public.manager_bot_drafts (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 chat_id bigint NOT NULL,
 ops jsonb NOT NULL,
 summary text NOT NULL,
 status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','done','cancelled','failed')),
 result text,
 created_at timestamptz NOT NULL DEFAULT now()
);
GRANT ALL ON public.manager_bot_drafts TO service_role;
ALTER TABLE public.manager_bot_drafts ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.finance_bot_action(p_actor uuid, p_action text, p_data jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.user_roles WHERE user_id=p_actor AND role::text IN ('admin','manager')) THEN
  RAISE EXCEPTION 'حساب البوت غير مصرح';
 END IF;
 PERFORM set_config('request.jwt.claims', json_build_object('sub',p_actor,'role','authenticated')::text, true);
 RETURN public.finance_action(p_action, p_data);
END $$;
REVOKE ALL ON FUNCTION public.finance_bot_action(uuid,text,jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.finance_bot_action(uuid,text,jsonb) TO service_role;