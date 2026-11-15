import { useMemo, useState } from "react";
import { createFileRoute, Link } from "@tanstack/react-router";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { CalendarDays, CheckCircle2, Circle, Search, Table2, BadgeDollarSign } from "lucide-react";
import { PricedInvoices } from "@/components/PricedInvoices";
import { CustomerCoils } from "@/components/CustomerCoils";
import { Button } from "@/components/ui/button";
import { useCurrentStaff } from "@/lib/session";
import { toast } from "sonner";
import { AppShell } from "@/components/AppShell";
import { Input } from "@/components/ui/input";
import { isOperationalMovement } from "@/lib/movement-log";
import { supabase } from "@/integrations/supabase/client";
import { requireRoleHome } from "@/lib/role-guard";

export const Route = createFileRoute("/_authenticated/accountant")({
  beforeLoad: () => requireRoleHome("accountant"),
  head: () => ({
    meta: [
      { title: "واجهة المحاسب | ماستو ستيل" },
      {
        name: "description",
        content: "مراجعة وتأكيد الحركات اليومية وسجل الحركات في مستودع ماستو ستيل.",
      },
      { property: "og:title", content: "واجهة المحاسب | ماستو ستيل" },
      { property: "og:description", content: "تشييك الواردات والصادرات اليومية وسجل الحركات." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: Accountant,
});

type Tab = "daily" | "ledger" | "prices" | "customer-coils";
type MoveType = "import" | "export";
const TYPE_LABEL: Record<MoveType, string> = { import: "وارد", export: "صادر" };
const TYPE_CLASS: Record<MoveType, string> = {
  import: "bg-primary/20 text-primary",
  export: "bg-accent/20 text-accent",
};
/** One type per movement. */
function moveType(r: { kind: string; ownership: string; stock_class: string }): MoveType {
  if (r.kind === "export") return "export";
  return "import";
}

function Accountant() {
  const [tab, setTab] = useState<Tab>("daily");
  const [term, setTerm] = useState("");
  const [status, setStatus] = useState("all");
  const [type, setType] = useState<"all" | MoveType>("all");
  const qc = useQueryClient();
  const { data: staff } = useCurrentStaff();
  const canUnverify = staff?.role === "admin";

  const start = useMemo(() => {
    const d = new Date();
    if (tab === "daily") d.setHours(0, 0, 0, 0);
    else d.setDate(d.getDate() - 90);
    return d.toISOString();
  }, [tab]);

  const { data: rows = [], isLoading } = useQuery({
    queryKey: ["acc-movements", tab, start],
    queryFn: async () => {
      const { data, error } = await supabase
        .from("movements")
        .select(
          "id, created_at, kind, ownership, weight, material, material_spec, party_name, notes, qr_code, stock_class, rolling_job_id, created_by_name, verified, verified_by_name, verified_at",
        )
        .is("rolling_job_id", null)
        .neq("stock_class", "scrap")
        .gte("created_at", start)
        .order("created_at", { ascending: false });
      if (error) throw error;
      return data.filter(isOperationalMovement);
    },
  });

  async function toggle(id: string, verified: boolean) {
    if (!verified && !canUnverify) {
      toast.error("فك التشييك متاح للإدارة فقط");
      return;
    }
    const { error } = await supabase.rpc("set_movement_verified", { _id: id, _verified: verified });
    if (error) {
      toast.error("تعذر تحديث الحالة");
      return;
    }
    toast.success(verified ? "تم التشييك" : "أُلغي التشييك");
    qc.invalidateQueries({ queryKey: ["acc-movements"] });
  }

  const filtered = rows.filter((r) => {
    if (status === "done" && !r.verified) return false;
    if (status === "pending" && r.verified) return false;
    if (type !== "all" && moveType(r) !== type) return false;
    const t = term.trim().toLowerCase();
    return (
      !t ||
      [r.material, r.material_spec, r.party_name, r.qr_code].some((v) =>
        (v ?? "").toLowerCase().includes(t),
      )
    );
  });
  const done = rows.filter((r) => r.verified).length;

  return (
    <AppShell title="واجهة المحاسب" subtitle="مراجعة وتأكيد الحركات">
      <Button className="mb-4 w-full" asChild>
        <Link to="/accounting">
          <BadgeDollarSign className="size-5" />
          الحسابات المالية — الزبائن والسندات والصناديق
        </Link>
      </Button>
      <div className="mb-4 grid grid-cols-2 gap-3">
        {(
          [
            ["daily", "الحركات اليومية", CalendarDays],
            ["ledger", "سجل الحركات", Table2],
            ["prices", "الفواتير المسعّرة", BadgeDollarSign],
            ["customer-coils", "أمانات التفريد", Table2],
          ] as const
        ).map(([v, l, Icon]) => (
          <Button
            variant="secondary"
            key={v}
            onClick={() => setTab(v)}
            className={`panel flex items-center justify-center gap-2 p-4 text-lg font-bold transition-all ${
              tab === v
                ? "border-primary text-primary shadow-glow"
                : "text-muted-foreground hover:text-foreground"
            }`}
          >
            <Icon className="size-5" />
            {l}
          </Button>
        ))}
      </div>

      {tab === "customer-coils" ? (
        <CustomerCoils />
      ) : tab === "prices" ? (
        <PricedInvoices canUnverify={canUnverify} />
      ) : (
        <>
          <div className="panel mb-4 flex flex-wrap items-center gap-3 p-4">
            <div className="relative min-w-[200px] flex-1">
              <Search className="pointer-events-none absolute end-3 top-1/2 size-4 -translate-y-1/2 text-muted-foreground" />
              <Input
                value={term}
                onChange={(e) => setTerm(e.target.value)}
                placeholder="بحث بالمادة، الطرف، أو الرمز"
                className="pe-9"
              />
            </div>
            <select
              value={status}
              onChange={(e) => setStatus(e.target.value)}
              className="h-10 rounded-md border border-input bg-secondary px-3 text-sm"
            >
              <option value="all">كل الحالات</option>
              <option value="pending">غير مؤكدة</option>
              <option value="done">مؤكدة</option>
            </select>
            <select
              value={type}
              onChange={(e) => setType(e.target.value as typeof type)}
              className="h-10 rounded-md border border-input bg-secondary px-3 text-sm"
              aria-label="نوع الحركة"
            >
              <option value="all">كل الأنواع</option>
              {(Object.keys(TYPE_LABEL) as MoveType[]).map((k) => (
                <option key={k} value={k}>
                  {TYPE_LABEL[k]}
                </option>
              ))}
            </select>
            <span className="text-sm text-muted-foreground">
              مؤكدة: <strong className="text-primary">{done}</strong> / {rows.length}
            </span>
          </div>

          <div className="panel overflow-x-auto">
            <table className="w-full min-w-[900px] text-sm">
              <thead className="bg-secondary/60 text-xs text-muted-foreground">
                <tr>
                  <th className="p-3 text-start">تشييك</th>
                  <th className="p-3 text-start">التاريخ والوقت</th>
                  <th className="p-3 text-start">النوع</th>
                  <th className="p-3 text-start">المادة</th>
                  <th className="p-3 text-start">الوزن (كغ)</th>
                  <th className="p-3 text-start">الطرف</th>
                  <th className="p-3 text-start">ملاحظات</th>
                  <th className="p-3 text-start">الرمز</th>
                </tr>
              </thead>
              <tbody>
                {isLoading ? (
                  <tr>
                    <td colSpan={8} className="p-8 text-center text-muted-foreground">
                      جارٍ التحميل…
                    </td>
                  </tr>
                ) : filtered.length === 0 ? (
                  <tr>
                    <td colSpan={8} className="p-8 text-center text-muted-foreground">
                      لا توجد حركات
                    </td>
                  </tr>
                ) : (
                  filtered.map((r) => (
                    <tr
                      key={r.id}
                      className={`border-t border-border/60 ${r.verified ? "bg-primary/5" : ""}`}
                    >
                      <td className="p-3">
                        <button
                          onClick={() => toggle(r.id, !r.verified)}
                          disabled={r.verified && !canUnverify}
                          className="inline-flex items-center gap-1.5 text-xs font-semibold"
                          aria-label={r.verified ? "إلغاء التشييك" : "تشييك"}
                        >
                          {r.verified ? (
                            <CheckCircle2 className="size-5 text-primary" />
                          ) : (
                            <Circle className="size-5 text-muted-foreground" />
                          )}
                          <span className={r.verified ? "text-primary" : "text-muted-foreground"}>
                            {r.verified ? "مؤكدة" : "تشييك"}
                          </span>
                        </button>
                        {r.verified && r.verified_by_name ? (
                          <p className="mt-0.5 text-[10px] text-muted-foreground">
                            {r.verified_by_name}
                          </p>
                        ) : null}
                      </td>
                      <td className="whitespace-nowrap p-3 text-xs text-muted-foreground">
                        {new Date(r.created_at).toLocaleString("ar-EG")}
                      </td>
                      <td className="p-3">
                        <span
                          className={`rounded px-2 py-0.5 text-xs font-bold ${TYPE_CLASS[moveType(r)]}`}
                        >
                          {TYPE_LABEL[moveType(r)]}
                        </span>
                      </td>
                      <td className="p-3">
                        {[r.material, r.material_spec].filter(Boolean).join(" · ")}
                      </td>
                      <td className="p-3 font-semibold">
                        {Number(r.weight).toLocaleString("ar-EG")}
                      </td>
                      <td className="p-3">{r.party_name ?? "—"}</td>
                      <td className="max-w-[180px] truncate p-3 text-xs text-muted-foreground">
                        {r.notes ?? "—"}
                      </td>
                      <td className="p-3 font-mono text-xs text-primary">{r.qr_code}</td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </>
      )}
    </AppShell>
  );
}
