import { createFileRoute } from "@tanstack/react-router";
import { useQuery } from "@tanstack/react-query";
import { useMemo, useState } from "react";
import { Printer } from "lucide-react";
import { supabase } from "@/integrations/supabase/client";
import { AppShell } from "@/components/AppShell";
import { trustBalances, trustClassLabel, type TrustRow } from "@/lib/trust";

export const Route = createFileRoute("/_authenticated/trust")({
  head: () => ({
    meta: [
      { title: "كشف الأمانات | ماستو ستيل" },
      { name: "description", content: "كشف حساب وجرد بضائع الأمانات لكل صاحب أمانة: الوارد والصادر والرصيد المتبقي." },
      { property: "og:title", content: "كشف الأمانات | ماستو ستيل" },
      { property: "og:description", content: "رصيد وحركات بضائع الأمانات لكل تاجر." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: Page,
});

type Mv = TrustRow & { id: string; created_at: string; qr_code: string; notes: string | null; rolling_job_id: string | null };

const kg = (n: number) => n.toLocaleString("ar", { maximumFractionDigits: 2 });

function Page() {
  const [party, setParty] = useState("");
  const { data: rows = [], isLoading } = useQuery({
    queryKey: ["trust-ledger"],
    queryFn: async () => {
      const { data, error } = await supabase
        .from("movements")
        .select("id, created_at, kind, weight, material, material_spec, party_name, stock_class, item_count, qr_code, notes, rolling_job_id")
        .eq("ownership", "trust")
        .order("created_at", { ascending: true })
        .limit(10000);
      if (error) throw error;
      return (data ?? []) as Mv[];
    },
  });

  const parties = useMemo(() => [...new Set(rows.map((r) => (r.party_name ?? "").trim()).filter(Boolean))].sort(), [rows]);
  const mine = rows.filter((r) => (r.party_name ?? "").trim() === party && r.stock_class !== "scrap");
  const balances = party ? trustBalances(rows, party) : [];
  const total = balances.reduce((s, b) => s + b.balance, 0);
  const typeOf = (r: Mv) =>
    r.kind === "import" ? (r.rolling_job_id ? "ناتج درفلة" : "إيداع") : r.rolling_job_id ? "استهلاك درفلة" : "تسليم / صادر";

  return (
    <AppShell title="كشف الأمانات" subtitle="رصيد وحركات كل صاحب أمانة" backTo="/services">
      <div className="panel mb-4 flex flex-wrap items-end gap-3 p-4 print:hidden">
        <label className="flex min-w-60 flex-1 flex-col gap-1 text-sm">
          صاحب الأمانة
          <select className="h-11 rounded-md border border-input bg-background px-3" value={party} onChange={(e) => setParty(e.target.value)}>
            <option value="">— اختر —</option>
            {parties.map((p) => <option key={p} value={p}>{p}</option>)}
          </select>
        </label>
        <button disabled={!party} onClick={() => window.print()} className="inline-flex h-11 items-center gap-2 rounded-md bg-primary px-4 font-bold text-primary-foreground disabled:opacity-50">
          <Printer className="size-4" /> طباعة / PDF
        </button>
      </div>

      {isLoading ? <div className="panel p-6 text-center text-sm text-muted-foreground">جارٍ التحميل…</div> : null}
      {!isLoading && !party ? <div className="panel p-6 text-center text-sm text-muted-foreground">{parties.length ? "اختر صاحب أمانة لعرض كشفه." : "لا توجد أمانات مسجلة بعد."}</div> : null}

      {party ? (
        <div className="space-y-4">
          <div className="panel p-4">
            <h2 className="text-lg font-bold">كشف أمانات: {party}</h2>
            <p className="text-xs text-muted-foreground">تاريخ الكشف: {new Date().toLocaleString("ar")}</p>
            <p className="mt-2 text-2xl font-bold text-primary">{kg(total)} كغ <span className="text-sm text-muted-foreground">رصيد متبقٍ بالمستودع</span></p>
          </div>

          <div className="panel overflow-x-auto p-0">
            <h3 className="p-3 font-bold">الرصيد المتبقي</h3>
            <table className="w-full text-sm">
              <thead className="bg-secondary"><tr><th className="p-2 text-right">المادة</th><th className="p-2 text-right">المواصفات</th><th className="p-2 text-right">الصنف</th><th className="p-2 text-right">وارد</th><th className="p-2 text-right">صادر</th><th className="p-2 text-right">الرصيد (كغ)</th></tr></thead>
              <tbody>
                {balances.length === 0 ? <tr><td colSpan={6} className="p-3 text-center text-muted-foreground">لا يوجد رصيد متبقٍ</td></tr> : null}
                {balances.map((b) => (
                  <tr key={b.material + b.spec + b.cls} className="border-t border-border">
                    <td className="p-2">{b.material}</td><td className="p-2" dir="ltr">{b.spec || "-"}</td><td className="p-2">{trustClassLabel(b.cls)}</td>
                    <td className="p-2">{kg(b.inW)}</td><td className="p-2">{kg(b.outW)}</td><td className="p-2 font-bold">{kg(b.balance)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>

          <div className="panel overflow-x-auto p-0">
            <h3 className="p-3 font-bold">الحركات بالتفصيل</h3>
            <table className="w-full text-sm">
              <thead className="bg-secondary"><tr><th className="p-2 text-right">التاريخ</th><th className="p-2 text-right">الحركة</th><th className="p-2 text-right">الرمز</th><th className="p-2 text-right">المادة</th><th className="p-2 text-right">المواصفات</th><th className="p-2 text-right">العدد</th><th className="p-2 text-right">الوزن (كغ)</th></tr></thead>
              <tbody>
                {mine.map((r) => (
                  <tr key={r.id} className="border-t border-border">
                    <td className="p-2 whitespace-nowrap">{new Date(r.created_at).toLocaleString("ar")}</td>
                    <td className={`p-2 ${r.kind === "import" ? "text-primary" : "text-destructive"}`}>{typeOf(r)}</td>
                    <td className="p-2 font-mono" dir="ltr">{r.qr_code}</td>
                    <td className="p-2">{r.material}</td><td className="p-2" dir="ltr">{r.material_spec || "-"}</td>
                    <td className="p-2">{r.item_count && r.item_count > 0 ? r.item_count : "-"}</td>
                    <td className="p-2 font-bold">{r.kind === "import" ? "+" : "−"}{kg(Number(r.weight))}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      ) : null}
    </AppShell>
  );
}
