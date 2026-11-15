import { Link, useNavigate } from "@tanstack/react-router";
import { useQueryClient } from "@tanstack/react-query";
import { ArrowRight, LogOut, Warehouse } from "lucide-react";
import { Button } from "@/components/ui/button";
import { supabase } from "@/integrations/supabase/client";
import { useCurrentStaff } from "@/lib/session";
import { roleBackTo } from "@/lib/role-navigation";

export function BrandMark({ className = "" }: { className?: string }) {
  return (
    <span
      className={`inline-flex items-center justify-center rounded-md bg-primary font-black text-primary-foreground ${className}`}
    >
      MS
    </span>
  );
}

export function AppShell({
  title,
  subtitle,
  backTo,
  children,
}: {
  title: string;
  subtitle?: string;
  backTo?: string;
  children: React.ReactNode;
}) {
  const navigate = useNavigate();
  const queryClient = useQueryClient();
  const { data: staff } = useCurrentStaff();

  async function handleSignOut() {
    await queryClient.cancelQueries();
    queryClient.clear();
    await supabase.auth.signOut();
    navigate({ to: "/", replace: true });
  }

  const roleLabel =
    staff?.role === "admin"
      ? "الإدارة"
      : staff?.role === "manager"
        ? "مدير الشركة"
        : staff?.role === "accountant"
          ? "المحاسب"
          : "أمين المستودع";

  return (
    <div className="min-h-screen">
      <div className="hazard-bar h-1.5 w-full no-print" />
      <header className="no-print sticky top-0 z-30 border-b border-border bg-card/85 backdrop-blur">
        <div className="mx-auto grid max-w-7xl grid-cols-[auto_minmax(0,1fr)_auto] items-center gap-3 px-4 py-3 md:px-6">
          {backTo ? (
            <Link
              to={roleBackTo(staff?.role, backTo)}
              className="inline-flex size-10 shrink-0 items-center justify-center rounded-md border border-border text-muted-foreground transition-colors hover:bg-secondary hover:text-foreground"
              aria-label="رجوع"
            >
              <ArrowRight className="size-5" />
            </Link>
          ) : (
            <BrandMark className="size-10 shrink-0 text-sm" />
          )}
          <div className="min-w-0">
            <h1 className="truncate text-base font-bold leading-tight md:text-lg">{title}</h1>
            {subtitle ? <p className="truncate text-xs text-muted-foreground">{subtitle}</p> : null}
          </div>
          <div className="flex shrink-0 items-center gap-3">
            {staff && ["admin", "manager", "accountant"].includes(staff.role) ? (
              <Button variant="outline" size="sm" asChild>
                <Link to="/accounting">المحاسبة</Link>
              </Button>
            ) : null}
            <Button variant="outline" size="sm" asChild>
              <Link to="/offline">العمل المحلي</Link>
            </Button>
            <div className="hidden text-left md:block">
              <p className="text-xs font-semibold">
                {staff?.name} · {roleLabel}
              </p>
              <p className="flex items-center justify-end gap-1 text-[11px] text-muted-foreground">
                <Warehouse className="size-3" />
                {staff?.role === "admin" ? "كل المستودعات" : (staff?.warehouse?.name ?? "—")}
              </p>
            </div>
            <Button variant="outline" size="sm" onClick={handleSignOut} className="h-10 gap-1.5">
              <LogOut className="size-4" />
              <span className="hidden sm:inline">خروج</span>
            </Button>
          </div>
        </div>
      </header>
      <main className="mx-auto max-w-7xl px-4 py-5 md:px-6 md:py-6">{children}</main>
    </div>
  );
}
