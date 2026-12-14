import { useQuery } from "@tanstack/react-query";
import { COMPANY } from "@/lib/company";
import { supabase } from "@/integrations/supabase/client";
import logoUrl from "@/assets/logo.svg";

/** ترويسة الفاتورة: اسم الشركة أعلى اليمين، والشعار أعلى اليسار. */
export function CompanyHeader({ compact = false }: { compact?: boolean }) {
  return (
    <div className={`company-header ${compact ? "company-header-compact" : ""}`}>
      <div className="company-heading">
        <div className="company-name-block">
          <h2 className="company-name">{COMPANY.name}</h2>
          <p className="company-name-en" dir="ltr">{COMPANY.nameEn}</p>
        </div>
        <img src={logoUrl} alt={`شعار ${COMPANY.name}`} className="company-logo" />
      </div>
    </div>
  );
}

/** تذييل الفاتورة: عنوان وأرقام المستودع كما تحددها الإدارة، مع بيانات الشركة كبديل. */
export function CompanyFooter({ warehouseId }: { warehouseId: string | null | undefined }) {
  const { data } = useQuery({
    queryKey: ["invoice-footer", warehouseId],
    enabled: !!warehouseId,
    queryFn: async () => {
      const { data, error } = await supabase.from("warehouses").select("name, invoice_address, invoice_phones, invoice_footer_note").eq("id", warehouseId ?? "").maybeSingle();
      if (error) throw error;
      return data;
    },
  });
  const address = data?.invoice_address?.trim() || COMPANY.address;
  const phones = data?.invoice_phones?.trim() ? data.invoice_phones.split(/[\n,،]+/).map((p) => p.trim()).filter(Boolean) : [...COMPANY.phones];
  return (
    <footer className="company-footer">
      <p className="company-address">{address}</p>
      <div className="company-phones" dir="ltr">{phones.map((phone) => <span key={phone}>{phone}</span>)}</div>
      {data?.invoice_footer_note?.trim() ? <p className="company-footer-note">{data.invoice_footer_note}</p> : null}
    </footer>
  );
}
