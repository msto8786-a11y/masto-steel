CREATE OR REPLACE FUNCTION public.finance_balance_guard() RETURNS trigger LANGUAGE plpgsql SET search_path=public AS $$
DECLARE v_id uuid; v_debit numeric; v_credit numeric;
BEGIN
 IF TG_TABLE_NAME='finance_documents' THEN v_id:=NEW.id; ELSE v_id:=NEW.document_id; END IF;
 SELECT COALESCE(sum(debit),0),COALESCE(sum(credit),0) INTO v_debit,v_credit FROM public.finance_lines WHERE document_id=v_id;
 IF v_debit<=0 OR v_debit<>v_credit THEN RAISE EXCEPTION 'القيد المالي غير متوازن'; END IF;
 RETURN NEW;
END $$;