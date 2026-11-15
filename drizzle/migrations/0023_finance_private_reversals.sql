CREATE OR REPLACE FUNCTION public.finance_is_private(p_id uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT EXISTS(SELECT 1 FROM public.finance_documents d LEFT JOIN public.finance_documents original ON original.id=d.reversal_of WHERE d.id=p_id AND (d.kind IN ('payroll','advance') OR original.kind IN ('payroll','advance')))
$$;
REVOKE ALL ON FUNCTION public.finance_is_private(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.finance_is_private(uuid) TO authenticated;
DROP POLICY finance_documents_read ON public.finance_documents;
CREATE POLICY finance_documents_read ON public.finance_documents FOR SELECT TO authenticated USING(public.finance_access(warehouse_id) AND (NOT public.finance_is_private(id) OR public.finance_access(warehouse_id,'manage')));
DROP POLICY finance_lines_read ON public.finance_lines;
CREATE POLICY finance_lines_read ON public.finance_lines FOR SELECT TO authenticated USING(EXISTS(SELECT 1 FROM public.finance_documents d WHERE d.id=document_id AND public.finance_access(d.warehouse_id) AND (NOT public.finance_is_private(d.id) OR public.finance_access(d.warehouse_id,'manage'))));
CREATE OR REPLACE FUNCTION public.finance_redacted_cash() RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT COALESCE(jsonb_agg(jsonb_build_object('id',d.id,'code',d.code,'warehouse_id',d.warehouse_id,'kind','confidential','document_day',d.document_day,'currency',d.currency,'amount',d.amount,'party_id',NULL,'invoice_id',NULL,'reversal_of',NULL,'notes','دفعة إدارية','created_by_name','','lines',(SELECT jsonb_agg(jsonb_build_object('document_id',l.document_id,'account_id',l.account_id,'party_id',NULL,'debit',l.debit,'credit',l.credit)) FROM public.finance_lines l JOIN public.finance_accounts a ON a.id=l.account_id WHERE l.document_id=d.id AND a.code IN ('1001','1002')))), '[]'::jsonb)
 FROM public.finance_documents d WHERE public.finance_access(d.warehouse_id) AND NOT public.finance_access(d.warehouse_id,'manage') AND public.finance_is_private(d.id)
$$;