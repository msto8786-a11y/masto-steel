import { createFileRoute, redirect } from "@tanstack/react-router";
import { queryOptions, useSuspenseQuery } from "@tanstack/react-query";
import { AppShell } from "@/components/AppShell";
import { FinanceWorkspace } from "@/components/FinanceWorkspace";
import { financeQueryKey, getFinanceData } from "@/lib/finance.functions";
import { supabase } from "@/integrations/supabase/client";
import { canReadFinance } from "@/lib/finance";
import { resolveRole, roleHome } from "@/lib/role-navigation";
const financeOptions = queryOptions({ queryKey: financeQueryKey, queryFn: () => getFinanceData() });
export const Route = createFileRoute("/_authenticated/accounting")({
  beforeLoad: async () => {
    const { data } = await supabase.auth.getUser();
    if (!data.user) throw redirect({ to: "/", replace: true });
    const { data: roles, error } = await supabase
      .from("user_roles")
      .select("role")
      .eq("user_id", data.user.id);
    if (error) throw error;
    const role = resolveRole(roles ?? []);
    if (!role) throw redirect({ to: "/" });
    if (!canReadFinance(role)) throw redirect({ to: roleHome(role), replace: true });
  },
  loader: ({ context }) => context.queryClient.ensureQueryData(financeOptions),
  head: () => ({
    meta: [
      { title: "الحسابات المالية | مسطو ستيل" },
      {
        name: "description",
        content: "الزبائن والموردون والسندات المالية والصناديق والتقارير المحاسبية لشركة مسطو.",
      },
      { property: "og:title", content: "الحسابات المالية | مسطو ستيل" },
      { property: "og:description", content: "مستندات مترابطة وكشوف حسابات وميزان مراجعة للشركة." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: Accounting,
});
function Accounting() {
  const { data } = useSuspenseQuery(financeOptions);
  return (
    <AppShell title="الحسابات المالية" backTo="/accountant">
      <FinanceWorkspace data={data} />
    </AppShell>
  );
}
