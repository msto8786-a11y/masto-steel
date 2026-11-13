import { COMPANY } from "@/lib/company";
import logoUrl from "@/assets/logo.svg";

/** ترويسة الشركة الموحدة للفواتير والمطبوعات — الشعار SVG برمجي خفيف التحميل. */
export function CompanyHeader({ compact = false }: { compact?: boolean }) {
  return (
    <div className="flex flex-col gap-2 border-b-2 border-primary/60 pb-3 sm:flex-row sm:items-start sm:justify-between sm:gap-3">
      <div className="flex min-w-0 items-center gap-3">
        <img
          src={logoUrl}
          alt={`شعار ${COMPANY.name}`}
          className={compact ? "h-12 w-auto shrink-0" : "h-14 w-auto shrink-0 sm:h-16"}
        />
        <div className="min-w-0">
          <h2 className={`font-extrabold leading-tight ${compact ? "text-base sm:text-lg" : "text-lg sm:text-2xl"}`}>
            {COMPANY.name}
          </h2>
          <p className="text-[11px] font-semibold tracking-wide text-muted-foreground sm:text-xs">
            {COMPANY.nameEn}
          </p>
        </div>
      </div>
      <div className="text-[11px] leading-relaxed text-muted-foreground sm:shrink-0 sm:text-end sm:text-xs">
        <p>{COMPANY.address}</p>
        <p dir="ltr" className="font-mono">
          {COMPANY.phones.join(" · ")}
        </p>
      </div>
    </div>
  );
}
