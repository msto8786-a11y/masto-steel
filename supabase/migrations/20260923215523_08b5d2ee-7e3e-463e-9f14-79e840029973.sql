CREATE TYPE public.app_role AS ENUM ('admin','keeper');
CREATE TYPE public.movement_kind AS ENUM ('import','export');
CREATE TYPE public.ownership_type AS ENUM ('owned','trust');

CREATE TABLE public.staff (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  full_name text NOT NULL,
  pin_code text NOT NULL UNIQUE,
  security_token text NOT NULL,
  role public.app_role NOT NULL DEFAULT 'keeper',
  active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT ALL ON public.staff TO service_role;
ALTER TABLE public.staff ENABLE ROW LEVEL SECURITY;

INSERT INTO public.staff (full_name, pin_code, security_token, role) VALUES
  ('أمين المستودع', '1234', 'MASTO-2024', 'keeper'),
  ('الإدارة', '9999', 'ADMIN-2024', 'admin');

CREATE TABLE public.user_roles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  role public.app_role NOT NULL,
  full_name text,
  UNIQUE (user_id, role)
);
GRANT SELECT ON public.user_roles TO authenticated;
GRANT ALL ON public.user_roles TO service_role;
ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;
CREATE POLICY "read own roles" ON public.user_roles FOR SELECT TO authenticated USING (user_id = auth.uid());

CREATE OR REPLACE FUNCTION public.has_role(_user_id uuid, _role public.app_role)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = _user_id AND role = _role)
$$;

CREATE TABLE public.materials (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL UNIQUE,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.materials TO authenticated;
GRANT ALL ON public.materials TO service_role;
ALTER TABLE public.materials ENABLE ROW LEVEL SECURITY;
CREATE POLICY "materials read" ON public.materials FOR SELECT TO authenticated USING (true);
CREATE POLICY "materials insert" ON public.materials FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "materials admin update" ON public.materials FOR UPDATE TO authenticated USING (public.has_role(auth.uid(),'admin'));
CREATE POLICY "materials admin delete" ON public.materials FOR DELETE TO authenticated USING (public.has_role(auth.uid(),'admin'));

CREATE TABLE public.material_specs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL UNIQUE,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.material_specs TO authenticated;
GRANT ALL ON public.material_specs TO service_role;
ALTER TABLE public.material_specs ENABLE ROW LEVEL SECURITY;
CREATE POLICY "specs read" ON public.material_specs FOR SELECT TO authenticated USING (true);
CREATE POLICY "specs insert" ON public.material_specs FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "specs admin update" ON public.material_specs FOR UPDATE TO authenticated USING (public.has_role(auth.uid(),'admin'));
CREATE POLICY "specs admin delete" ON public.material_specs FOR DELETE TO authenticated USING (public.has_role(auth.uid(),'admin'));

INSERT INTO public.materials (name) VALUES ('حديد تسليح'), ('صفائح حديد'), ('ألمنيوم'), ('نحاس'), ('سكراب');
INSERT INTO public.material_specs (name) VALUES ('12 مم'), ('16 مم'), ('لوح 2 مم'), ('لوح 3 مم'), ('درجة أولى');

CREATE SEQUENCE public.qr_seq START 1000;
CREATE SEQUENCE public.invoice_seq START 1000;

CREATE TABLE public.movements (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  kind public.movement_kind NOT NULL,
  ownership public.ownership_type NOT NULL,
  weight numeric NOT NULL,
  material text NOT NULL,
  material_spec text,
  notes text,
  image_url text,
  qr_code text NOT NULL UNIQUE DEFAULT ('MST-' || nextval('public.qr_seq')::text),
  party_name text,
  created_by uuid,
  created_by_name text,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.movements TO authenticated;
GRANT ALL ON public.movements TO service_role;
ALTER TABLE public.movements ENABLE ROW LEVEL SECURITY;
CREATE POLICY "movements read" ON public.movements FOR SELECT TO authenticated USING (true);
CREATE POLICY "movements insert" ON public.movements FOR INSERT TO authenticated WITH CHECK (created_by = auth.uid());
CREATE POLICY "movements admin update" ON public.movements FOR UPDATE TO authenticated USING (public.has_role(auth.uid(),'admin'));
CREATE POLICY "movements admin delete" ON public.movements FOR DELETE TO authenticated USING (public.has_role(auth.uid(),'admin'));

CREATE TABLE public.rolling_jobs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  qr_code text NOT NULL,
  movement_id uuid REFERENCES public.movements(id) ON DELETE SET NULL,
  notes text,
  created_by uuid,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.rolling_jobs TO authenticated;
GRANT ALL ON public.rolling_jobs TO service_role;
ALTER TABLE public.rolling_jobs ENABLE ROW LEVEL SECURITY;
CREATE POLICY "rolling read" ON public.rolling_jobs FOR SELECT TO authenticated USING (true);
CREATE POLICY "rolling insert" ON public.rolling_jobs FOR INSERT TO authenticated WITH CHECK (created_by = auth.uid());
CREATE POLICY "rolling admin update" ON public.rolling_jobs FOR UPDATE TO authenticated USING (public.has_role(auth.uid(),'admin'));
CREATE POLICY "rolling admin delete" ON public.rolling_jobs FOR DELETE TO authenticated USING (public.has_role(auth.uid(),'admin'));

CREATE TABLE public.rolling_sheets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  job_id uuid NOT NULL REFERENCES public.rolling_jobs(id) ON DELETE CASCADE,
  sheet_count integer NOT NULL DEFAULT 1,
  length_cm numeric,
  width_cm numeric,
  thickness_mm numeric,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.rolling_sheets TO authenticated;
GRANT ALL ON public.rolling_sheets TO service_role;
ALTER TABLE public.rolling_sheets ENABLE ROW LEVEL SECURITY;
CREATE POLICY "sheets read" ON public.rolling_sheets FOR SELECT TO authenticated USING (true);
CREATE POLICY "sheets insert" ON public.rolling_sheets FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "sheets admin update" ON public.rolling_sheets FOR UPDATE TO authenticated USING (public.has_role(auth.uid(),'admin'));
CREATE POLICY "sheets admin delete" ON public.rolling_sheets FOR DELETE TO authenticated USING (public.has_role(auth.uid(),'admin'));

CREATE TABLE public.invoices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  invoice_number text NOT NULL UNIQUE DEFAULT ('INV-' || nextval('public.invoice_seq')::text),
  customer_name text NOT NULL,
  driver_name text,
  vehicle_number text,
  gross_weight numeric,
  net_weight numeric,
  total numeric NOT NULL DEFAULT 0,
  notes text,
  created_by uuid,
  created_by_name text,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.invoices TO authenticated;
GRANT ALL ON public.invoices TO service_role;
ALTER TABLE public.invoices ENABLE ROW LEVEL SECURITY;
CREATE POLICY "invoices read" ON public.invoices FOR SELECT TO authenticated USING (true);
CREATE POLICY "invoices insert" ON public.invoices FOR INSERT TO authenticated WITH CHECK (created_by = auth.uid());
CREATE POLICY "invoices admin update" ON public.invoices FOR UPDATE TO authenticated USING (public.has_role(auth.uid(),'admin'));
CREATE POLICY "invoices admin delete" ON public.invoices FOR DELETE TO authenticated USING (public.has_role(auth.uid(),'admin'));

CREATE TABLE public.invoice_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  invoice_id uuid NOT NULL REFERENCES public.invoices(id) ON DELETE CASCADE,
  material text NOT NULL,
  weight numeric,
  quantity numeric,
  unit_price numeric,
  line_total numeric,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.invoice_items TO authenticated;
GRANT ALL ON public.invoice_items TO service_role;
ALTER TABLE public.invoice_items ENABLE ROW LEVEL SECURITY;
CREATE POLICY "items read" ON public.invoice_items FOR SELECT TO authenticated USING (true);
CREATE POLICY "items insert" ON public.invoice_items FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "items admin update" ON public.invoice_items FOR UPDATE TO authenticated USING (public.has_role(auth.uid(),'admin'));
CREATE POLICY "items admin delete" ON public.invoice_items FOR DELETE TO authenticated USING (public.has_role(auth.uid(),'admin'));

CREATE TABLE public.audit_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_id uuid,
  actor_name text,
  action text NOT NULL,
  table_name text NOT NULL,
  record_id text,
  old_data jsonb,
  new_data jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT ON public.audit_logs TO authenticated;
GRANT ALL ON public.audit_logs TO service_role;
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;
CREATE POLICY "audit admin read" ON public.audit_logs FOR SELECT TO authenticated USING (public.has_role(auth.uid(),'admin'));
CREATE POLICY "audit insert" ON public.audit_logs FOR INSERT TO authenticated WITH CHECK (actor_id = auth.uid());