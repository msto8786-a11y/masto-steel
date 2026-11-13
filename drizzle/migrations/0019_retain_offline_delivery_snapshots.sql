CREATE TABLE public.offline_deliveries(user_id uuid NOT NULL,warehouse_id uuid NOT NULL REFERENCES public.warehouses(id),report_day date NOT NULL,batch_key text NOT NULL,status text NOT NULL DEFAULT 'sent',pdf_base64 text NOT NULL,filename text NOT NULL,created_at timestamptz NOT NULL DEFAULT now(),PRIMARY KEY(user_id,warehouse_id,report_day,batch_key));
GRANT SELECT ON public.offline_deliveries TO authenticated;
GRANT ALL ON public.offline_deliveries TO service_role;
ALTER TABLE public.offline_deliveries ENABLE ROW LEVEL SECURITY;
CREATE POLICY offline_deliveries_read ON public.offline_deliveries FOR SELECT TO authenticated USING(user_id=auth.uid() AND public.can_see_warehouse(warehouse_id));