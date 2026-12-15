import { Link } from "@tanstack/react-router";
import { ArrowDownToLine, ArrowUpFromLine, Home, Table2, Undo2, ShieldCheck } from "lucide-react";
import type { Role } from "@/lib/role-navigation";
import { roleHome } from "@/lib/role-navigation";

const item = "flex min-w-0 flex-1 flex-col items-center justify-center gap-1 rounded-lg py-1.5 text-[11px] font-semibold text-muted-foreground transition-colors active:scale-95";
const active = { className: `${item} text-primary bg-secondary` };

/** Phone-only bottom navigation; links follow the signed-in role. */
export function MobileNav({ role }: { role: Role | undefined }) {
  if (!role) return null;
  return (
    <nav aria-label="التنقل السريع" className="no-print fixed inset-x-0 bottom-0 z-40 border-t border-border bg-card/95 px-2 pb-[max(env(safe-area-inset-bottom),0.5rem)] pt-1.5 backdrop-blur md:hidden">
      <div className="mx-auto flex max-w-lg items-stretch gap-1">
        {role === "keeper" || role === "admin" ? (
          <>
            <Link to="/dashboard" className={item} activeProps={active}><Home className="size-6" />الرئيسية</Link>
            <Link to="/movement/$kind" params={{ kind: "import" }} className={item} activeProps={active}><ArrowDownToLine className="size-6" />وارد</Link>
            <Link to="/movement/$kind" params={{ kind: "export" }} className={item} activeProps={active}><ArrowUpFromLine className="size-6" />صادر</Link>
            <Link to="/returns" className={item} activeProps={active}><Undo2 className="size-6" />مرتجع</Link>
            {role === "admin" ? (
              <Link to="/admin" className={item} activeProps={active}><ShieldCheck className="size-6" />الإدارة</Link>
            ) : (
              <Link to="/ledger" className={item} activeProps={active}><Table2 className="size-6" />السجل</Link>
            )}
          </>
        ) : (
          <>
            <Link to={roleHome(role)} className={item} activeProps={active}><Home className="size-6" />الرئيسية</Link>
            <Link to="/returns" className={item} activeProps={active}><Undo2 className="size-6" />المرتجعات</Link>
          </>
        )}
      </div>
    </nav>
  );
}
