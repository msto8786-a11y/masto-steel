DROP POLICY finance_parties_read ON public.finance_parties;
CREATE POLICY finance_parties_read ON public.finance_parties FOR SELECT TO authenticated USING(public.finance_access(warehouse_id) AND (kind<>'employee' OR public.finance_access(warehouse_id,'manage')));
DROP POLICY finance_documents_read ON public.finance_documents;
CREATE POLICY finance_documents_read ON public.finance_documents FOR SELECT TO authenticated USING(public.finance_access(warehouse_id) AND (kind NOT IN ('payroll','advance') OR public.finance_access(warehouse_id,'manage')));
DROP POLICY finance_lines_read ON public.finance_lines;
CREATE POLICY finance_lines_read ON public.finance_lines FOR SELECT TO authenticated USING(EXISTS(SELECT 1 FROM public.finance_documents d WHERE d.id=document_id AND public.finance_access(d.warehouse_id)));
CREATE OR REPLACE FUNCTION public.finance_security_guard() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE v_doc public.finance_documents%ROWTYPE; v_acc public.finance_accounts%ROWTYPE; v_cash numeric;
BEGIN
 IF TG_TABLE_NAME='finance_parties' THEN
  IF NEW.kind='employee' AND NOT public.finance_access(NEW.warehouse_id,'manage') THEN RAISE EXCEPTION 'بيانات الموظفين للإدارة فقط'; END IF;
 ELSIF TG_TABLE_NAME='finance_documents' THEN
  IF NEW.kind IN ('payroll','advance') AND NOT public.finance_access(NEW.warehouse_id,'manage') THEN RAISE EXCEPTION 'الرواتب والسلف للإدارة فقط'; END IF;
 ELSIF TG_TABLE_NAME='finance_lines' THEN
  SELECT * INTO v_doc FROM public.finance_documents WHERE id=NEW.document_id;
  SELECT * INTO v_acc FROM public.finance_accounts WHERE id=NEW.account_id;
  IF v_doc.kind IN ('journal','opening') AND NOT public.finance_access(v_doc.warehouse_id,'manage') AND v_acc.code IN ('1100','1200','2000','5200') THEN RAISE EXCEPTION 'قيود الحسابات الرقابية للإدارة فقط'; END IF;
  IF v_acc.code IN ('1100','1200','2000') AND NEW.party_id IS NULL THEN RAISE EXCEPTION 'اختر الطرف للحساب الرقابي'; END IF;
  IF v_acc.code IN ('1001','1002') AND NEW.credit>0 AND v_doc.kind<>'reversal' THEN
   SELECT COALESCE(sum(l.debit-l.credit),0) INTO v_cash FROM public.finance_lines l JOIN public.finance_documents d ON d.id=l.document_id WHERE l.account_id=NEW.account_id AND d.warehouse_id=v_doc.warehouse_id AND d.currency=v_doc.currency AND d.document_day<=v_doc.document_day;
   IF v_cash<NEW.credit THEN RAISE EXCEPTION 'رصيد الصندوق أو البنك غير كافٍ؛ أدخل الرصيد الافتتاحي أولاً'; END IF;
  END IF;
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER finance_party_security BEFORE INSERT OR UPDATE ON public.finance_parties FOR EACH ROW EXECUTE FUNCTION public.finance_security_guard();
CREATE TRIGGER finance_document_security BEFORE INSERT ON public.finance_documents FOR EACH ROW EXECUTE FUNCTION public.finance_security_guard();
CREATE TRIGGER finance_line_security BEFORE INSERT ON public.finance_lines FOR EACH ROW EXECUTE FUNCTION public.finance_security_guard();
-- Management's write scope is restricted in the posting guard to confidential transactions.
CREATE OR REPLACE FUNCTION public.finance_access(p_wh uuid,p_mode text DEFAULT 'read') RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT auth.uid() IS NOT NULL AND EXISTS(SELECT 1 FROM public.user_roles r WHERE r.user_id=auth.uid() AND ((r.role::text='admin') OR (r.role::text='manager' AND p_mode IN ('read','manage','write')) OR (r.role::text='accountant' AND p_mode IN ('read','write') AND r.warehouse_id=p_wh)))
$$;