import { useState } from "react";
import { COMPANY } from "@/lib/company";

/**
 * ترويسة الشركة الموحدة للفواتير والمطبوعات.
 * الشعار يظهر تلقائياً عند توفر الملف، ويُخفى بصمت إن لم يوجد.
 */
export function CompanyHeader({ compact = false }: { compact?: boolean }) {
  const [logoOk, setLogoOk] = useState(true);
  return (
    <div className="flex items-start justify-between gap-3 border-b-2 border-primary/60 pb-3">
      <div className="flex min-w-0 items-start gap-3">
        {logoOk ? (
          <img
            src={COMPANY.logo}
            alt={`شعار ${COMPANY.name}`}
            className={compact ? "h-12 w-12 shrink-0 object-contain" : "h-16 w-16 shrink-0 object-contain"}
            onError={() => setLogoOk(false)}
          />
        ) : null}
        <div className="min-w-0">
          <h2 className={`font-extrabold leading-tight ${compact ? "text-base sm:text-lg" : "text-lg sm:text-2xl"}`}>
            {COMPANY.name}
          </h2>
          <p className="text-[11px] font-semibold tracking-wide text-muted-foreground sm:text-xs">
            {COMPANY.nameEn}
          </p>
        </div>
      </div>
      <div className="shrink-0 text-end text-[11px] leading-relaxed text-muted-foreground sm:text-xs">
        <p>{COMPANY.address}</p>
        <p dir="ltr" className="font-mono">
          {COMPANY.phones.join(" · ")}
        </p>
      </div>
    </div>
  );
}
