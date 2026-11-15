DROP POLICY finance_lines_read ON public.finance_lines;
CREATE POLICY finance_lines_read ON public.finance_lines FOR SELECT TO authenticated USING(EXISTS(SELECT 1 FROM public.finance_documents d WHERE d.id=document_id AND public.finance_access(d.warehouse_id) AND (d.kind NOT IN ('payroll','advance') OR public.finance_access(d.warehouse_id,'manage'))));
CREATE OR REPLACE FUNCTION public.finance_redacted_cash() RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT COALESCE(jsonb_agg(jsonb_build_object('id',d.id,'code',d.code,'warehouse_id',d.warehouse_id,'kind','confidential','document_day',d.document_day,'currency',d.currency,'amount',d.amount,'party_id',NULL,'invoice_id',NULL,'reversal_of',NULL,'notes','دفعة إدارية','created_by_name','','lines',(SELECT jsonb_agg(jsonb_build_object('document_id',l.document_id,'account_id',l.account_id,'party_id',NULL,'debit',l.debit,'credit',l.credit)) FROM public.finance_lines l JOIN public.finance_accounts a ON a.id=l.account_id WHERE l.document_id=d.id AND a.code IN ('1001','1002')))), '[]'::jsonb)
 FROM public.finance_documents d WHERE public.finance_access(d.warehouse_id) AND NOT public.finance_access(d.warehouse_id,'manage') AND d.kind IN ('payroll','advance')
$$;
REVOKE ALL ON FUNCTION public.finance_redacted_cash() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.finance_redacted_cash() TO authenticated;
CREATE OR REPLACE FUNCTION public.finance_input_guard() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE v_acc text; v_currency text; v_wh uuid; v_party public.finance_parties%ROWTYPE;
BEGIN
 IF TG_TABLE_NAME='finance_documents' THEN
  IF NEW.amount::text IN ('NaN','Infinity','-Infinity') OR NEW.document_day IS NULL THEN RAISE EXCEPTION 'مبلغ أو تاريخ غير صالح'; END IF;
 ELSIF TG_TABLE_NAME='finance_accounts' THEN
  IF length(trim(NEW.name))<2 OR NEW.code !~ '^[0-9]{3,12}$' THEN RAISE EXCEPTION 'أدخل رمز حساب رقمي واسماً صحيحاً'; END IF;
 ELSE
  SELECT code INTO v_acc FROM public.finance_accounts WHERE id=NEW.account_id;
  SELECT currency,warehouse_id INTO v_currency,v_wh FROM public.finance_documents WHERE id=NEW.document_id;
  IF NEW.debit::text IN ('NaN','Infinity','-Infinity') OR NEW.credit::text IN ('NaN','Infinity','-Infinity') THEN RAISE EXCEPTION 'قيمة القيد غير صالحة'; END IF;
  IF v_acc IN ('1100','1200','2000') THEN
   SELECT * INTO v_party FROM public.finance_parties WHERE id=NEW.party_id;
   IF v_party.id IS NULL OR v_party.warehouse_id<>v_wh OR v_party.currency<>v_currency OR v_party.kind<>(CASE v_acc WHEN '1100' THEN 'customer' WHEN '1200' THEN 'employee' ELSE 'supplier' END) THEN RAISE EXCEPTION 'الطرف لا يطابق الحساب الرقابي'; END IF;
  END IF;
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER finance_document_input BEFORE INSERT ON public.finance_documents FOR EACH ROW EXECUTE FUNCTION public.finance_input_guard();
CREATE TRIGGER finance_account_input BEFORE INSERT OR UPDATE ON public.finance_accounts FOR EACH ROW EXECUTE FUNCTION public.finance_input_guard();
CREATE TRIGGER finance_line_input BEFORE INSERT ON public.finance_lines FOR EACH ROW EXECUTE FUNCTION public.finance_input_guard();