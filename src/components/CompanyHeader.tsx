import { useQuery } from "@tanstack/react-query";
import { Globe, Instagram, Mail } from "lucide-react";
import { COMPANY } from "@/lib/company";
import { supabase } from "@/integrations/supabase/client";
import logoUrl from "@/assets/logo.svg";

/** ترويسة الفاتورة المطابقة للنموذج: اسم الشركة يميناً مع زخرفة الزاوية، والشعار يساراً، وخط نحاسي فاصل. */
export function CompanyHeader({ compact = false }: { compact?: boolean }) {
  return (
    <header className={`masto-inv-header ${compact ? "masto-inv-header-compact" : ""}`}>
      <div className="masto-inv-corner" aria-hidden="true">
        <span className="masto-inv-corner-copper" />
        <span className="masto-inv-corner-navy" />
      </div>
      <div className="masto-inv-head-grid">
        <div className="masto-inv-company">
          <h2 className="masto-inv-name">{COMPANY.nameLine1}</h2>
          <p className="masto-inv-sub">{COMPANY.nameLine2}</p>
          <p className="masto-inv-en" dir="ltr">{COMPANY.nameEn}</p>
        </div>
        <div className="masto-inv-logo-wrap">
          <img src={logoUrl} alt={`شعار ${COMPANY.name}`} className="masto-inv-logo" />
        </div>
      </div>
      <div className="masto-inv-rule" aria-hidden="true" />
    </header>
  );
}

/** تذييل الفاتورة الكحلي العريض: عنوان وأرقام المستودع المخصصة، أو بيانات الشركة الافتراضية. */
export function CompanyFooter({ warehouseId }: { warehouseId: string | null | undefined }) {
  const { data } = useQuery({
    queryKey: ["invoice-footer", warehouseId],
    enabled: !!warehouseId,
    queryFn: async () => {
      const { data, error } = await supabase
        .from("warehouses")
        .select("name, invoice_address, invoice_phones, invoice_footer_note")
        .eq("id", warehouseId ?? "")
        .maybeSingle();
      if (error) throw error;
      return data;
    },
  });
  const address = data?.invoice_address?.trim() || COMPANY.address;
  const phones = data?.invoice_phones?.trim()
    ? data.invoice_phones.split(/[\n,،|]+/).map((p) => p.trim()).filter(Boolean)
    : [...COMPANY.phones];
  return (
    <footer className="masto-inv-footer">
      <div className="masto-inv-footer-accent" aria-hidden="true" />
      <div className="masto-inv-footer-body">
        <p className="masto-inv-footer-address">{address}</p>
        <div className="masto-inv-footer-phones" dir="ltr">
          {phones.map((phone, i) => (
            <span key={phone} className="masto-inv-phone-item">
              {i > 0 ? <span className="masto-inv-sep" aria-hidden="true">|</span> : null}
              <span>{phone}</span>
            </span>
          ))}
        </div>
        <div className="masto-inv-footer-social" dir="ltr">
          <span><Globe className="masto-inv-icon" />{COMPANY.website}</span>
          <span><Mail className="masto-inv-icon" />{COMPANY.email}</span>
          <span><Instagram className="masto-inv-icon" />{COMPANY.instagram}</span>
        </div>
        {data?.invoice_footer_note?.trim() ? (
          <p className="masto-inv-footer-note">{data.invoice_footer_note}</p>
        ) : null}
      </div>
    </footer>
  );
}
