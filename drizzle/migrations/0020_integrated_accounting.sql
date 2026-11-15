CREATE TABLE public.finance_accounts (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), code text NOT NULL UNIQUE, name text NOT NULL,
 kind text NOT NULL CHECK (kind IN ('asset','liability','equity','income','expense')), active boolean NOT NULL DEFAULT true
);
GRANT SELECT ON public.finance_accounts TO authenticated;
GRANT ALL ON public.finance_accounts TO service_role;
ALTER TABLE public.finance_accounts ENABLE ROW LEVEL SECURITY;
CREATE TABLE public.finance_parties (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), warehouse_id uuid NOT NULL REFERENCES public.warehouses(id),
 name text NOT NULL, kind text NOT NULL CHECK(kind IN ('customer','supplier','employee')), phone text NOT NULL DEFAULT '', address text NOT NULL DEFAULT '',
 currency text NOT NULL DEFAULT 'SYP' CHECK(currency IN ('SYP','USD','EUR')), credit_limit numeric(20,2) NOT NULL DEFAULT 0 CHECK(credit_limit>=0),
 active boolean NOT NULL DEFAULT true, created_at timestamptz NOT NULL DEFAULT now(), UNIQUE(warehouse_id,name,kind,currency)
);
GRANT SELECT ON public.finance_parties TO authenticated;
GRANT ALL ON public.finance_parties TO service_role;
ALTER TABLE public.finance_parties ENABLE ROW LEVEL SECURITY;
CREATE TABLE public.finance_documents (
 id uuid PRIMARY KEY, code bigint GENERATED ALWAYS AS IDENTITY UNIQUE, warehouse_id uuid NOT NULL REFERENCES public.warehouses(id),
 kind text NOT NULL CHECK(kind IN ('sale','purchase','receipt','payment','expense','payroll','advance','transfer','journal','opening','reversal')),
 document_day date NOT NULL, currency text NOT NULL CHECK(currency IN ('SYP','USD','EUR')), amount numeric(20,2) NOT NULL CHECK(amount>0),
 party_id uuid REFERENCES public.finance_parties(id), invoice_id uuid REFERENCES public.invoices(id),
 reversal_of uuid UNIQUE REFERENCES public.finance_documents(id), notes text NOT NULL DEFAULT '',
 created_by uuid NOT NULL, created_by_name text NOT NULL, created_at timestamptz NOT NULL DEFAULT now(), request_payload jsonb NOT NULL,
 UNIQUE(invoice_id)
);
GRANT SELECT ON public.finance_documents TO authenticated;
GRANT ALL ON public.finance_documents TO service_role;
ALTER TABLE public.finance_documents ENABLE ROW LEVEL SECURITY;
CREATE TABLE public.finance_lines (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), document_id uuid NOT NULL REFERENCES public.finance_documents(id),
 account_id uuid NOT NULL REFERENCES public.finance_accounts(id), party_id uuid REFERENCES public.finance_parties(id),
 debit numeric(20,2) NOT NULL DEFAULT 0 CHECK(debit>=0), credit numeric(20,2) NOT NULL DEFAULT 0 CHECK(credit>=0),
 CHECK((debit>0 AND credit=0) OR (credit>0 AND debit=0))
);
GRANT SELECT ON public.finance_lines TO authenticated;
GRANT ALL ON public.finance_lines TO service_role;
ALTER TABLE public.finance_lines ENABLE ROW LEVEL SECURITY;
CREATE TABLE public.finance_periods (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), warehouse_id uuid NOT NULL REFERENCES public.warehouses(id),
 from_day date NOT NULL, to_day date NOT NULL, notes text NOT NULL DEFAULT '', locked_by uuid NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(), CHECK(to_day>=from_day)
);
GRANT SELECT ON public.finance_periods TO authenticated;
GRANT ALL ON public.finance_periods TO service_role;
ALTER TABLE public.finance_periods ENABLE ROW LEVEL SECURITY;
CREATE OR REPLACE FUNCTION public.finance_access(p_wh uuid, p_mode text DEFAULT 'read') RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT auth.uid() IS NOT NULL AND EXISTS(SELECT 1 FROM public.user_roles r WHERE r.user_id=auth.uid() AND
 ((r.role::text='admin') OR (r.role::text='manager' AND p_mode IN ('read','manage')) OR
 (r.role::text='accountant' AND p_mode IN ('read','write') AND r.warehouse_id=p_wh)))
$$;
REVOKE ALL ON FUNCTION public.finance_access(uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.finance_access(uuid,text) TO authenticated;
CREATE POLICY finance_accounts_read ON public.finance_accounts FOR SELECT TO authenticated USING(EXISTS(SELECT 1 FROM public.user_roles WHERE user_id=auth.uid() AND role::text IN ('admin','manager','accountant')));
CREATE POLICY finance_parties_read ON public.finance_parties FOR SELECT TO authenticated USING(public.finance_access(warehouse_id));
CREATE POLICY finance_documents_read ON public.finance_documents FOR SELECT TO authenticated USING(public.finance_access(warehouse_id));
CREATE POLICY finance_lines_read ON public.finance_lines FOR SELECT TO authenticated USING(EXISTS(SELECT 1 FROM public.finance_documents d WHERE d.id=document_id AND public.finance_access(d.warehouse_id)));
CREATE POLICY finance_periods_read ON public.finance_periods FOR SELECT TO authenticated USING(public.finance_access(warehouse_id));
CREATE INDEX finance_documents_wh_day ON public.finance_documents(warehouse_id,document_day);
CREATE INDEX finance_lines_document ON public.finance_lines(document_id);
CREATE INDEX finance_lines_party ON public.finance_lines(party_id);
CREATE OR REPLACE FUNCTION public.finance_immutable() RETURNS trigger LANGUAGE plpgsql SET search_path=public AS $$
BEGIN RAISE EXCEPTION 'السجلات المالية محفوظة؛ استخدم قيداً عكسياً للتصحيح'; END $$;
CREATE TRIGGER finance_documents_immutable BEFORE UPDATE OR DELETE ON public.finance_documents FOR EACH ROW EXECUTE FUNCTION public.finance_immutable();
CREATE TRIGGER finance_lines_immutable BEFORE UPDATE OR DELETE ON public.finance_lines FOR EACH ROW EXECUTE FUNCTION public.finance_immutable();
CREATE TRIGGER finance_periods_immutable BEFORE UPDATE OR DELETE ON public.finance_periods FOR EACH ROW EXECUTE FUNCTION public.finance_immutable();
CREATE OR REPLACE FUNCTION public.finance_balance_guard() RETURNS trigger LANGUAGE plpgsql SET search_path=public AS $$
DECLARE v_id uuid; v_debit numeric; v_credit numeric;
BEGIN
 v_id:=CASE WHEN TG_TABLE_NAME='finance_documents' THEN NEW.id ELSE NEW.document_id END;
 SELECT COALESCE(sum(debit),0),COALESCE(sum(credit),0) INTO v_debit,v_credit FROM public.finance_lines WHERE document_id=v_id;
 IF v_debit<=0 OR v_debit<>v_credit THEN RAISE EXCEPTION 'القيد المالي غير متوازن'; END IF;
 RETURN NEW;
END $$;
CREATE CONSTRAINT TRIGGER finance_document_balance AFTER INSERT ON public.finance_documents DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.finance_balance_guard();
CREATE CONSTRAINT TRIGGER finance_line_balance AFTER INSERT ON public.finance_lines DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.finance_balance_guard();
CREATE OR REPLACE FUNCTION public.finance_action(p_action text,p_data jsonb) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE
 v_wh uuid:=(p_data->>'warehouse_id')::uuid; v_id uuid; v_day date; v_kind text; v_currency text;
 v_amount numeric; v_cost numeric; v_party public.finance_parties%ROWTYPE; v_invoice public.invoices%ROWTYPE;
 v_original public.finance_documents%ROWTYPE; v_old public.finance_documents%ROWTYPE; v_lines jsonb; v_line jsonb;
 v_debit numeric; v_credit numeric; v_account uuid; v_cash text; v_balance numeric; v_name text; v_code bigint;
BEGIN
 IF NOT public.finance_access(v_wh,'read') THEN RAISE EXCEPTION 'غير مصرح بالوصول إلى الحسابات'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('finance:'||v_wh::text,0));
 IF p_action='setup' THEN
  IF NOT (public.finance_access(v_wh,'write') OR public.finance_access(v_wh,'manage')) THEN RAISE EXCEPTION 'غير مصرح'; END IF;
  INSERT INTO public.finance_accounts(code,name,kind) VALUES
   ('1001','الصندوق','asset'),('1002','البنك','asset'),('1100','ذمم الزبائن','asset'),('1200','سلف الموظفين','asset'),('1300','مخزون مالي','asset'),
   ('2000','ذمم الموردين','liability'),('3000','رأس المال / أرصدة افتتاحية','equity'),('4000','إيرادات المبيعات','income'),
   ('5100','المصاريف التشغيلية','expense'),('5200','الرواتب','expense'),('5300','تكلفة البضاعة المباعة','expense') ON CONFLICT(code) DO NOTHING;
  RETURN jsonb_build_object('ok',true);
 ELSIF p_action='account' THEN
  IF NOT public.finance_access(v_wh,'manage') THEN RAISE EXCEPTION 'دليل الحسابات للإدارة فقط'; END IF;
  INSERT INTO public.finance_accounts(code,name,kind) VALUES(p_data->>'code',p_data->>'name',p_data->>'kind') RETURNING id INTO v_id;
  RETURN jsonb_build_object('id',v_id);
 ELSIF p_action='party' THEN
  IF NOT (public.finance_access(v_wh,'write') OR public.finance_access(v_wh,'manage')) THEN RAISE EXCEPTION 'غير مصرح'; END IF;
  IF COALESCE((p_data->>'credit_limit')::numeric,0)>0 AND NOT public.finance_access(v_wh,'manage') THEN RAISE EXCEPTION 'سقف الائتمان للإدارة فقط'; END IF;
  IF length(trim(p_data->>'name'))<2 THEN RAISE EXCEPTION 'أدخل اسم الطرف'; END IF;
  INSERT INTO public.finance_parties(warehouse_id,name,kind,phone,address,currency,credit_limit) VALUES
   (v_wh,trim(p_data->>'name'),p_data->>'kind',COALESCE(p_data->>'phone',''),COALESCE(p_data->>'address',''),p_data->>'currency',COALESCE((p_data->>'credit_limit')::numeric,0)) RETURNING id INTO v_id;
  RETURN jsonb_build_object('id',v_id);
 ELSIF p_action='credit' THEN
  IF NOT public.finance_access(v_wh,'manage') THEN RAISE EXCEPTION 'سقف الائتمان للإدارة فقط'; END IF;
  UPDATE public.finance_parties SET credit_limit=(p_data->>'credit_limit')::numeric WHERE id=(p_data->>'party_id')::uuid AND warehouse_id=v_wh RETURNING id INTO v_id;
  IF v_id IS NULL THEN RAISE EXCEPTION 'الطرف غير موجود'; END IF;
  RETURN jsonb_build_object('id',v_id);
 ELSIF p_action='lock' THEN
  IF NOT public.finance_access(v_wh,'manage') THEN RAISE EXCEPTION 'إقفال الفترة للإدارة فقط'; END IF;
  INSERT INTO public.finance_periods(warehouse_id,from_day,to_day,notes,locked_by) VALUES(v_wh,(p_data->>'from_day')::date,(p_data->>'to_day')::date,COALESCE(p_data->>'notes',''),auth.uid()) RETURNING id INTO v_id;
  RETURN jsonb_build_object('id',v_id);
 END IF;
 IF p_action NOT IN ('post','reverse') OR NOT (public.finance_access(v_wh,'write') OR (p_action='reverse' AND public.finance_access(v_wh,'manage'))) THEN RAISE EXCEPTION 'غير مصرح بتسجيل القيود'; END IF;
 v_id:=(p_data->>'request_id')::uuid;
 SELECT * INTO v_old FROM public.finance_documents WHERE id=v_id;
 IF FOUND THEN
  IF v_old.created_by<>auth.uid() OR v_old.warehouse_id<>v_wh OR v_old.request_payload<>p_data THEN RAISE EXCEPTION 'طلب مكرر ببيانات مختلفة'; END IF;
  RETURN jsonb_build_object('id',v_id,'code',v_old.code);
 END IF;
 v_day:=(p_data->>'document_day')::date;
 IF v_day IS NULL OR v_day>(now() AT TIME ZONE 'Asia/Damascus')::date THEN RAISE EXCEPTION 'تاريخ القيد غير صالح'; END IF;
 IF EXISTS(SELECT 1 FROM public.finance_periods WHERE warehouse_id=v_wh AND v_day BETWEEN from_day AND to_day) THEN RAISE EXCEPTION 'الفترة المحاسبية مقفلة'; END IF;
 SELECT full_name INTO v_name FROM public.user_roles WHERE user_id=auth.uid() ORDER BY CASE WHEN role::text='admin' THEN 0 ELSE 1 END LIMIT 1;
 IF p_action='reverse' THEN
  IF NOT public.finance_access(v_wh,'manage') THEN RAISE EXCEPTION 'عكس القيد للإدارة فقط'; END IF;
  SELECT * INTO v_original FROM public.finance_documents WHERE id=(p_data->>'document_id')::uuid AND warehouse_id=v_wh FOR UPDATE;
  IF NOT FOUND OR v_original.kind='reversal' OR EXISTS(SELECT 1 FROM public.finance_documents WHERE reversal_of=v_original.id) THEN RAISE EXCEPTION 'القيد غير موجود أو تم عكسه'; END IF;
  IF length(trim(COALESCE(p_data->>'notes','')))<3 THEN RAISE EXCEPTION 'اكتب سبب عكس القيد'; END IF;
  INSERT INTO public.finance_documents(id,warehouse_id,kind,document_day,currency,amount,party_id,reversal_of,notes,created_by,created_by_name,request_payload)
  VALUES(v_id,v_wh,'reversal',v_day,v_original.currency,v_original.amount,v_original.party_id,v_original.id,p_data->>'notes',auth.uid(),COALESCE(v_name,''),p_data) RETURNING code INTO v_code;
  INSERT INTO public.finance_lines(document_id,account_id,party_id,debit,credit) SELECT v_id,account_id,party_id,credit,debit FROM public.finance_lines WHERE document_id=v_original.id;
  RETURN jsonb_build_object('id',v_id,'code',v_code);
 END IF;
 v_kind:=p_data->>'kind'; v_currency:=p_data->>'currency'; v_amount:=round((p_data->>'amount')::numeric,2); v_cost:=COALESCE(round((p_data->>'cost')::numeric,2),0);
 IF v_amount IS NULL OR v_amount<=0 OR v_cost<0 THEN RAISE EXCEPTION 'المبلغ غير صالح'; END IF;
 IF NULLIF(p_data->>'party_id','') IS NOT NULL THEN
  SELECT * INTO v_party FROM public.finance_parties WHERE id=(p_data->>'party_id')::uuid AND warehouse_id=v_wh AND active FOR UPDATE;
  IF NOT FOUND OR v_party.currency<>v_currency THEN RAISE EXCEPTION 'اختر طرفاً من المستودع وبنفس العملة'; END IF;
 END IF;
 IF v_kind IN ('sale','receipt') AND (v_party.id IS NULL OR v_party.kind<>'customer') THEN RAISE EXCEPTION 'اختر الزبون'; END IF;
 IF v_kind IN ('purchase','payment') AND (v_party.id IS NULL OR v_party.kind<>'supplier') THEN RAISE EXCEPTION 'اختر المورد'; END IF;
 IF v_kind IN ('payroll','advance') AND (v_party.id IS NULL OR v_party.kind<>'employee') THEN RAISE EXCEPTION 'اختر الموظف'; END IF;
 IF v_kind='sale' AND v_party.credit_limit>0 THEN
  SELECT COALESCE(sum(l.debit-l.credit),0) INTO v_balance FROM public.finance_lines l JOIN public.finance_documents d ON d.id=l.document_id JOIN public.finance_accounts a ON a.id=l.account_id
   WHERE l.party_id=v_party.id AND d.currency=v_currency AND a.code='1100';
  IF v_balance+v_amount>v_party.credit_limit THEN RAISE EXCEPTION 'تجاوز سقف ائتمان الزبون'; END IF;
 END IF;
 IF NULLIF(p_data->>'invoice_id','') IS NOT NULL THEN
  IF v_kind<>'sale' THEN RAISE EXCEPTION 'ربط الفاتورة متاح للمبيعات فقط'; END IF;
  SELECT * INTO v_invoice FROM public.invoices WHERE id=(p_data->>'invoice_id')::uuid AND warehouse_id=v_wh FOR UPDATE;
  IF NOT FOUND OR NOT v_invoice.priced OR NOT v_invoice.verified OR COALESCE(v_invoice.priced_total,0)<=0 OR round(v_invoice.priced_total,2)<>v_amount THEN RAISE EXCEPTION 'يجب أن تكون الفاتورة مسعرة ومؤكدة وأن يطابق مبلغها القيد'; END IF;
  IF trim(v_invoice.customer_name)<>trim(v_party.name) THEN RAISE EXCEPTION 'اسم الزبون لا يطابق الفاتورة'; END IF;
 END IF;
 v_cash:=COALESCE(p_data->>'cash_code','1001');
 IF v_cash NOT IN ('1001','1002') THEN RAISE EXCEPTION 'اختر الصندوق أو البنك'; END IF;
 IF v_kind='sale' THEN v_lines:=jsonb_build_array(jsonb_build_object('code','1100','debit',v_amount,'party_id',v_party.id),jsonb_build_object('code','4000','credit',v_amount));
  IF v_cost>0 THEN v_lines:=v_lines||jsonb_build_array(jsonb_build_object('code','5300','debit',v_cost),jsonb_build_object('code','1300','credit',v_cost)); END IF;
 ELSIF v_kind='purchase' THEN v_lines:=jsonb_build_array(jsonb_build_object('code','1300','debit',v_amount),jsonb_build_object('code','2000','credit',v_amount,'party_id',v_party.id));
 ELSIF v_kind='receipt' THEN v_lines:=jsonb_build_array(jsonb_build_object('code',v_cash,'debit',v_amount),jsonb_build_object('code','1100','credit',v_amount,'party_id',v_party.id));
 ELSIF v_kind='payment' THEN v_lines:=jsonb_build_array(jsonb_build_object('code','2000','debit',v_amount,'party_id',v_party.id),jsonb_build_object('code',v_cash,'credit',v_amount));
 ELSIF v_kind IN ('expense','payroll','advance') THEN v_lines:=jsonb_build_array(jsonb_build_object('code',CASE v_kind WHEN 'expense' THEN '5100' WHEN 'payroll' THEN '5200' ELSE '1200' END,'debit',v_amount,'party_id',v_party.id),jsonb_build_object('code',v_cash,'credit',v_amount));
 ELSIF v_kind='transfer' THEN v_lines:=jsonb_build_array(jsonb_build_object('code',CASE v_cash WHEN '1001' THEN '1002' ELSE '1001' END,'debit',v_amount),jsonb_build_object('code',v_cash,'credit',v_amount));
 ELSIF v_kind IN ('journal','opening') THEN v_lines:=p_data->'lines';
 ELSE RAISE EXCEPTION 'نوع المستند غير صالح'; END IF;
 IF jsonb_typeof(v_lines)<>'array' OR jsonb_array_length(v_lines)<2 OR jsonb_array_length(v_lines)>100 THEN RAISE EXCEPTION 'أدخل طرفي القيد'; END IF;
 SELECT sum(COALESCE((x->>'debit')::numeric,0)),sum(COALESCE((x->>'credit')::numeric,0)) INTO v_debit,v_credit FROM jsonb_array_elements(v_lines) x;
 IF v_debit<=0 OR round(v_debit,2)<>round(v_credit,2) THEN RAISE EXCEPTION 'القيد غير متوازن'; END IF;
 IF v_kind IN ('journal','opening') THEN v_amount:=round(v_debit,2); END IF;
 INSERT INTO public.finance_documents(id,warehouse_id,kind,document_day,currency,amount,party_id,invoice_id,notes,created_by,created_by_name,request_payload)
 VALUES(v_id,v_wh,v_kind,v_day,v_currency,v_amount,v_party.id,v_invoice.id,COALESCE(p_data->>'notes',''),auth.uid(),COALESCE(v_name,''),p_data) RETURNING code INTO v_code;
 FOR v_line IN SELECT value FROM jsonb_array_elements(v_lines) LOOP
  SELECT id INTO v_account FROM public.finance_accounts WHERE code=v_line->>'code' AND active;
  IF v_account IS NULL THEN RAISE EXCEPTION 'الحساب غير موجود؛ جهز دليل الحسابات'; END IF;
  IF NULLIF(v_line->>'party_id','') IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.finance_parties WHERE id=(v_line->>'party_id')::uuid AND warehouse_id=v_wh AND currency=v_currency) THEN RAISE EXCEPTION 'طرف القيد غير صالح'; END IF;
  INSERT INTO public.finance_lines(document_id,account_id,party_id,debit,credit) VALUES(v_id,v_account,NULLIF(v_line->>'party_id','')::uuid,round(COALESCE((v_line->>'debit')::numeric,0),2),round(COALESCE((v_line->>'credit')::numeric,0),2));
 END LOOP;
 RETURN jsonb_build_object('id',v_id,'code',v_code);
END $$;
REVOKE ALL ON FUNCTION public.finance_action(text,jsonb) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.finance_action(text,jsonb) TO authenticated;