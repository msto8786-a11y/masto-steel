REVOKE ALL ON TABLE public.customer_coil_orders, public.customer_coil_events FROM anon;
REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER ON TABLE public.customer_coil_orders, public.customer_coil_events FROM authenticated;
REVOKE ALL ON SEQUENCE public.customer_coil_code_seq FROM anon, authenticated;
GRANT SELECT ON public.customer_coil_orders, public.customer_coil_events TO authenticated;
GRANT ALL ON public.customer_coil_orders, public.customer_coil_events TO service_role;
GRANT ALL ON SEQUENCE public.customer_coil_code_seq TO service_role;