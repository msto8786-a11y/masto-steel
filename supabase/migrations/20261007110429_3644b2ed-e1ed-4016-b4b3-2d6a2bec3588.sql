CREATE TABLE public.warehouses (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL UNIQUE,
  services text[] NOT NULL DEFAULT ARRAY['invoice','qr','archive']::text[],
  active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.warehouses TO authenticated;
GRANT ALL ON public.warehouses TO service_role;
ALTER TABLE public.warehouses ENABLE ROW LEVEL SECURITY;
CREATE POLICY "wh staff read" ON public.warehouses FOR SELECT TO authenticated USING (public.is_staff(auth.uid()));
CREATE POLICY "wh admin insert" ON public.warehouses FOR INSERT TO authenticated WITH CHECK (public.has_role(auth.uid(),'admin'));
CREATE POLICY "wh admin update" ON public.warehouses FOR UPDATE TO authenticated USING (public.has_role(auth.uid(),'admin'));
CREATE POLICY "wh admin delete" ON public.warehouses FOR DELETE TO authenticated USING (public.has_role(auth.uid(),'admin'));

INSERT INTO public.warehouses (name, services) VALUES ('مستودع دمشق', ARRAY['rolling','invoice','qr','archive']);

ALTER TABLE public.staff ADD COLUMN warehouse_id uuid REFERENCES public.warehouses(id) ON DELETE SET NULL;
ALTER TABLE public.user_roles ADD COLUMN warehouse_id uuid REFERENCES public.warehouses(id) ON DELETE SET NULL;
UPDATE public.staff SET warehouse_id = (SELECT id FROM public.warehouses LIMIT 1);
UPDATE public.user_roles SET warehouse_id = (SELECT id FROM public.warehouses LIMIT 1);

CREATE OR REPLACE FUNCTION public.current_warehouse()
RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS
$$ SELECT warehouse_id FROM public.user_roles WHERE user_id = auth.uid() LIMIT 1 $$;

CREATE OR REPLACE FUNCTION public.can_see_warehouse(_wh uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS
$$ SELECT public.has_role(auth.uid(),'admin') OR (public.is_staff(auth.uid()) AND _wh IS NOT DISTINCT FROM public.current_warehouse()) $$;

DO $$
DECLARE t text; wh uuid := (SELECT id FROM public.warehouses LIMIT 1);
BEGIN
  FOREACH t IN ARRAY ARRAY['movements','invoices','rolling_jobs','archives'] LOOP
    EXECUTE format('ALTER TABLE public.%I ADD COLUMN warehouse_id uuid REFERENCES public.warehouses(id) ON DELETE SET NULL DEFAULT public.current_warehouse()', t);
    EXECUTE format('UPDATE public.%I SET warehouse_id = %L', t, wh);
    EXECUTE format('CREATE INDEX ON public.%I(warehouse_id)', t);
  END LOOP;
END $$;

ALTER TABLE public.rolling_jobs ADD COLUMN created_by_name text;

DROP POLICY "movements read" ON public.movements;
CREATE POLICY "movements read" ON public.movements FOR SELECT TO authenticated USING (public.can_see_warehouse(warehouse_id));
DROP POLICY "movements insert" ON public.movements;
CREATE POLICY "movements insert" ON public.movements FOR INSERT TO authenticated WITH CHECK (created_by = auth.uid() AND public.can_see_warehouse(warehouse_id));

DROP POLICY "invoices read" ON public.invoices;
CREATE POLICY "invoices read" ON public.invoices FOR SELECT TO authenticated USING (public.can_see_warehouse(warehouse_id));
DROP POLICY "invoices insert" ON public.invoices;
CREATE POLICY "invoices insert" ON public.invoices FOR INSERT TO authenticated WITH CHECK (created_by = auth.uid() AND public.can_see_warehouse(warehouse_id));

DROP POLICY "rolling read" ON public.rolling_jobs;
CREATE POLICY "rolling read" ON public.rolling_jobs FOR SELECT TO authenticated USING (public.can_see_warehouse(warehouse_id));
DROP POLICY "rolling insert" ON public.rolling_jobs;
CREATE POLICY "rolling insert" ON public.rolling_jobs FOR INSERT TO authenticated WITH CHECK (created_by = auth.uid() AND public.can_see_warehouse(warehouse_id));

DROP POLICY "archives staff read" ON public.archives;
CREATE POLICY "archives staff read" ON public.archives FOR SELECT TO authenticated USING (public.can_see_warehouse(warehouse_id));
DROP POLICY "archives staff delete" ON public.archives;
CREATE POLICY "archives staff delete" ON public.archives FOR DELETE TO authenticated USING (public.can_see_warehouse(warehouse_id));

DROP POLICY "items read" ON public.invoice_items;
CREATE POLICY "items read" ON public.invoice_items FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.invoices i WHERE i.id = invoice_id));
DROP POLICY "sheets read" ON public.rolling_sheets;
CREATE POLICY "sheets read" ON public.rolling_sheets FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.rolling_jobs j WHERE j.id = job_id));