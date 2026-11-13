CREATE TABLE public.daily_reports (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 report_day date NOT NULL UNIQUE,
 status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','generating','ready','sent','failed')),
 pdf_base64 text,
 filename text,
 page_count integer,
 generated_at timestamptz,
 sent_at timestamptz,
 started_at timestamptz,
 last_error text,
 telegram_message_id bigint,
 created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT ON public.daily_reports TO authenticated;
GRANT ALL ON public.daily_reports TO service_role;
ALTER TABLE public.daily_reports ENABLE ROW LEVEL SECURITY;
CREATE POLICY daily_reports_management_read ON public.daily_reports FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = auth.uid() AND role::text IN ('admin','manager')));
CREATE FUNCTION public.claim_daily_report(_day date) RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
 INSERT INTO public.daily_reports(report_day) VALUES (_day) ON CONFLICT (report_day) DO NOTHING;
 UPDATE public.daily_reports SET status='generating', started_at=now(), last_error=null WHERE report_day=_day AND status <> 'sent' AND (status <> 'generating' OR started_at < now()-interval '15 minutes');
 RETURN FOUND;
END; $$;
REVOKE ALL ON FUNCTION public.claim_daily_report(date) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.claim_daily_report(date) TO service_role;