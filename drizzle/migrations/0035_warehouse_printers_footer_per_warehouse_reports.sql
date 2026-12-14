ALTER TABLE public.warehouses ADD COLUMN IF NOT EXISTS invoice_address text NOT NULL DEFAULT '';
ALTER TABLE public.warehouses ADD COLUMN IF NOT EXISTS invoice_phones text NOT NULL DEFAULT '';
ALTER TABLE public.warehouses ADD COLUMN IF NOT EXISTS invoice_footer_note text NOT NULL DEFAULT '';

CREATE TABLE public.warehouse_printers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  warehouse_id uuid NOT NULL REFERENCES public.warehouses(id) ON DELETE CASCADE,
  name text NOT NULL,
  model text NOT NULL DEFAULT '',
  connection text NOT NULL DEFAULT 'wifi' CHECK (connection IN ('wifi','bluetooth','usb')),
  address text NOT NULL DEFAULT '',
  paper text NOT NULL DEFAULT 'A4' CHECK (paper IN ('A4','80mm','58mm')),
  purpose text NOT NULL DEFAULT 'invoice' CHECK (purpose IN ('invoice','label','all')),
  is_default boolean NOT NULL DEFAULT false,
  active boolean NOT NULL DEFAULT true,
  notes text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX warehouse_printers_wh_idx ON public.warehouse_printers (warehouse_id, created_at DESC);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.warehouse_printers TO authenticated;
GRANT ALL ON public.warehouse_printers TO service_role;
ALTER TABLE public.warehouse_printers ENABLE ROW LEVEL SECURITY;
CREATE POLICY "printers read" ON public.warehouse_printers FOR SELECT TO authenticated USING ((select public.can_see_warehouse(warehouse_id)));
CREATE POLICY "printers admin insert" ON public.warehouse_printers FOR INSERT TO authenticated WITH CHECK ((select public.has_role((select auth.uid()), 'admin')));
CREATE POLICY "printers admin update" ON public.warehouse_printers FOR UPDATE TO authenticated USING ((select public.has_role((select auth.uid()), 'admin'))) WITH CHECK ((select public.has_role((select auth.uid()), 'admin')));
CREATE POLICY "printers admin delete" ON public.warehouse_printers FOR DELETE TO authenticated USING ((select public.has_role((select auth.uid()), 'admin')));

ALTER TABLE public.daily_reports ADD COLUMN IF NOT EXISTS warehouse_id uuid REFERENCES public.warehouses(id);
ALTER TABLE public.daily_reports DROP CONSTRAINT IF EXISTS daily_reports_report_day_key;
CREATE UNIQUE INDEX IF NOT EXISTS daily_reports_day_wh_key ON public.daily_reports (report_day, warehouse_id) NULLS NOT DISTINCT;
CREATE INDEX IF NOT EXISTS daily_reports_wh_idx ON public.daily_reports (warehouse_id);

CREATE OR REPLACE FUNCTION public.claim_warehouse_daily_report(_day date, _wh uuid)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  INSERT INTO public.daily_reports(report_day, warehouse_id) VALUES (_day, _wh) ON CONFLICT (report_day, warehouse_id) DO NOTHING;
  UPDATE public.daily_reports SET status='generating', started_at=now(), last_error=null
   WHERE report_day=_day AND warehouse_id IS NOT DISTINCT FROM _wh AND status <> 'sent'
     AND (status <> 'generating' OR started_at < now()-interval '15 minutes');
  RETURN FOUND;
END; $$;
REVOKE EXECUTE ON FUNCTION public.claim_warehouse_daily_report(date, uuid) FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.claim_warehouse_daily_report(date, uuid) TO service_role;