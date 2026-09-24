import { Link, useNavigate } from "@tanstack/react-router";
import { useQueryClient } from "@tanstack/react-query";
import { ArrowRight, LogOut, Factory } from "lucide-react";
import { Button } from "@/components/ui/button";
import { supabase } from "@/integrations/supabase/client";
import { useCurrentStaff } from "@/lib/session";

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

  return (
    <div className="min-h-screen">
      <div className="hazard-bar h-1.5 w-full no-print" />
      <header className="no-print border-b border-border bg-card/70 backdrop-blur">
        <div className="mx-auto flex max-w-7xl items-center gap-3 px-4 py-3">
          {backTo ? (
            <Link
              to={backTo}
              className="inline-flex size-9 items-center justify-center rounded-md border border-border text-muted-foreground transition-colors hover:bg-secondary hover:text-foreground"
              aria-label="رجوع"
            >
              <ArrowRight className="size-4" />
            </Link>
          ) : (
            <span className="inline-flex size-9 items-center justify-center rounded-md bg-primary text-primary-foreground">
              <Factory className="size-4" />
            </span>
          )}
          <div className="flex-1">
            <h1 className="text-base font-bold leading-tight sm:text-lg">{title}</h1>
            {subtitle ? <p className="text-xs text-muted-foreground">{subtitle}</p> : null}
          </div>
          <div className="hidden text-left sm:block">
            <p className="text-xs font-semibold">{staff?.name}</p>
            <p className="text-[11px] text-muted-foreground">
              {staff?.role === "admin" ? "الإدارة" : staff?.role === "accountant" ? "المحاسب" : "أمين المستودع"}
            </p>
          </div>
          <Button variant="outline" size="sm" onClick={handleSignOut} className="gap-1.5">
            <LogOut className="size-4" />
            خروج
          </Button>
        </div>
      </header>
      <main className="mx-auto max-w-7xl px-4 py-5">{children}</main>
    </div>
  );
}
