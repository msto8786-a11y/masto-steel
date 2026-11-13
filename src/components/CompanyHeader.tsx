import { COMPANY } from "@/lib/company";
import logoUrl from "@/assets/logo.svg";

/** ترويسة الشركة الموحدة للفواتير والمطبوعات — الشعار SVG برمجي خفيف التحميل. */
export function CompanyHeader({ compact = false }: { compact?: boolean }) {
  return (
    <div className={`company-header ${compact ? "company-header-compact" : ""}`}>
      <div className="company-heading">
        <img
          src={logoUrl}
          alt={`شعار ${COMPANY.name}`}
          className="company-logo"
        />
        <div className="company-name-block">
          <h2 className="company-name">
            {COMPANY.name}
          </h2>
          <p className="company-name-en" dir="ltr">
            {COMPANY.nameEn}
          </p>
        </div>
      </div>
      <div className="company-contact">
        <p className="company-address">{COMPANY.address}</p>
        <div className="company-phones" dir="ltr">
          {COMPANY.phones.map((phone) => <span key={phone}>{phone}</span>)}
        </div>
      </div>
    </div>
  );
}
