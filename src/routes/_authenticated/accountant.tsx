import { DateRangeFields } from "@/components/DateRangeFields";
import { rangeEndIso, rangeStartIso, todayInput } from "@/lib/date-range";
import { useMemo, useState } from "react";
import { createFileRoute, Link } from "@tanstack/react-router";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { Archive, BadgeDollarSign, CalendarDays, CheckCircle2, Circle, Download, Search, Table2, Truck, Undo2 } from "lucide-react";
import { PricedInvoices } from "@/components/PricedInvoices";
import { PurchasePricesLog } from "@/components/PurchasePricesLog";
import { CustomerCoils } from "@/components/CustomerCoils";
import { VehicleReport } from "@/components/VehicleReport";
import { Button } from "@/components/ui/button";
import { useCurrentStaff } from "@/lib/session";
import { toast } from "sonner";
import { MovementDetails } from "@/components/MovementDetails";
import { displaySpec } from "@/lib/catalog";
import { AppShell } from "@/components/AppShell";
import { Input } from "@/components/ui/input";
import { exportToExcel } from "@/lib/excel";
import { isOperationalMovement } from "@/lib/movement-log";
import { supabase } from "@/integrations/supabase/client";
import { requireRoleHome } from "@/lib/role-guard";

export const Route = createFileRoute("/_authenticated/accountant")({
  beforeLoad: () => requireRoleHome("accountant"),
  head: () => ({
    meta: [
      { title: "واجهة المحاسب | مسطو ستيل" },
      { name: "description", content: "مراجعة وتأكيد الحركات اليومية وسجل الحركات في مستودع مسطو ستيل." },
      { property: "og:title", content: "واجهة المحاسب | مسطو ستيل" },
      { property: "og:description", content: "تشييك الواردات والصادرات اليومية وسجل الحركات." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: Accountant,
});

type Tab = "daily" | "ledger" | "vehicles" | "prices" | "purchases" | "customer-coils";
type MoveType = "import" | "export" | "return";
const TYPE_LABEL: Record<MoveType, string> = { import: "وارد", export: "صادر", return: "وارد مرتجع" };
const TYPE_CLASS: Record<MoveType, string> = {
  import: "bg-primary/20 text-primary",
  export: "bg-accent/20 text-accent",
  return: "bg-amber-500/20 text-amber-700 dark:text-amber-300",
};
/** One type per movement; returns get their own distinct badge. */
function moveType(r: { kind: string; return_of?: string | null }): MoveType {
  if (r.return_of) return "return";
  if (r.kind === "export") return "export";
  return "import";
}

function Accountant() {
  const [movementId, setMovementId] = useState<string | null>(null);
  const [tab, setTab] = useState<Tab>("daily");
  const [from, setFrom] = useState(todayInput());
  const [to, setTo] = useState("");
  const [status, setStatus] = useState("all");
  const [type, setType] = useState<"all" | MoveType>("all");
  const [term, setTerm] = useState("");
  const qc = useQueryClient();
  const { data: staff } = useCurrentStaff();
  const canUnverify = staff?.role === "admin";

  const start = rangeStartIso(from) ?? new Date(0).toISOString();
  const end = rangeEndIso(to);

  const { data: badges = { moves: 0, returns: 0, vehicles: 0, invoices: 0, purchases: 0, coils: 0 } } = useQuery({
    queryKey: ["acc-badges"],
    refetchInterval: 30000,
    queryFn: async () => {
      const [moves, returns, vehicles, invoices, purchases, coils] = await Promise.all([
        supabase.from("movements").select("id", { count: "exact", head: true }).eq("verified", false).is("rolling_job_id", null).neq("stock_class", "scrap"),
        supabase.from("movements").select("id", { count: "exact", head: true }).eq("verified", false).not("return_of", "is", null),
        (supabase as any).from("import_attachment_batches").select("id", { count: "exact", head: true }).eq("reviewed", false),
        supabase.from("invoices").select("id", { count: "exact", head: true }).eq("priced", true).eq("verified", false),
        (supabase as any).from("import_purchase_prices").select("movement_id", { count: "exact", head: true }).eq("verified", false),
        supabase.from("customer_coil_orders").select("id", { count: "exact", head: true }).is("verified_at", null),
      ]);
      return {
        moves: moves.count ?? 0,
        returns: returns.count ?? 0,
        vehicles: vehicles.count ?? 0,
        invoices: invoices.count ?? 0,
        purchases: purchases.count ?? 0,
        coils: coils.count ?? 0,
      };
    },
  });

  const { data: rows = [], isLoading } = useQuery({
    queryKey: ["acc-movements", tab, start, end],
    queryFn: async () => {
      const { data, error } = await supabase
        .from("movements")
        .select("id, created_at, kind, ownership, weight, material, material_spec, party_name, notes, qr_code, stock_class, rolling_job_id, created_by_name, verified, verified_by_name, verified_at, return_of")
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
    qc.invalidateQueries({ queryKey: ["acc-badges"] });
  }

  const filtered = useMemo(() => {
    const t = term.trim().toLowerCase();
    return rows.filter((r) => {
      if (status === "done" && !r.verified) return false;
      if (status === "pending" && r.verified) return false;
      if (type !== "all" && moveType(r) !== type) return false;
      if (end && r.created_at > end) return false;
      if (!t) return true;
      return [r.material, r.material_spec, r.party_name, r.notes, r.qr_code, TYPE_LABEL[moveType(r)]]
        .filter(Boolean)
        .some((v) => String(v).toLowerCase().includes(t));
    });
  }, [rows, status, type, end, term]);
  const done = rows.filter((r) => r.verified).length;

  function handleExport() {
    exportToExcel(
      `masto-accountant-${todayInput()}`,
      "سجل المحاسب",
      ["التاريخ والوقت", "النوع", "المادة", "الوزن (كغ)", "الطرف", "ملاحظات", "الرمز", "الحالة", "المؤكّد"],
      filtered.map((r) => [
        new Date(r.created_at).toLocaleString("en-GB"),
        TYPE_LABEL[moveType(r)],
        [r.material, displaySpec(r.material, r.material_spec)].filter(Boolean).join(" · "),
        Number(r.weight),
        r.party_name ?? "",
        r.notes ?? "",
        r.qr_code,
        r.verified ? "مؤكدة" : "غير مؤكدة",
        r.verified_by_name ?? "",
      ]),
    );
  }

  const Badge = ({ count }: { count: number }) =>
    count > 0 ? (
      <span className="inline-flex min-w-5 items-center justify-center rounded-full bg-destructive px-1.5 text-[11px] font-black text-destructive-foreground">
        {count}
      </span>
    ) : null;

  return (
    <AppShell title="واجهة المحاسب" subtitle="مراجعة وتأكيد الحركات">
      <div className="mb-4 grid grid-cols-2 gap-2.5 sm:grid-cols-3 lg:grid-cols-4">
        {([
          ["daily", "الحركات اليومية", CalendarDays, badges.moves],
          ["ledger", "سجل الحركات", Table2, 0],
          ["vehicles", "تقرير المركبات", Truck, badges.vehicles],
          ["prices", "الفواتير المسعّرة", BadgeDollarSign, badges.invoices],
          ["purchases", "قيم المشتريات", BadgeDollarSign, badges.purchases],
          ["customer-coils", "أمانات التفريد", Table2, badges.coils],
        ] as const).map(([v, l, Icon, count]) => (
          <Button variant="secondary"
            key={v}
            onClick={() => setTab(v)}
            className={`panel relative flex h-auto min-h-14 flex-wrap items-center justify-center gap-1.5 px-2.5 py-3 text-center text-sm font-bold transition-all sm:gap-2 sm:p-4 sm:text-base ${
              tab === v ? "border-primary text-primary shadow-glow" : "text-muted-foreground hover:text-foreground"
            }`}
          >
            <Icon className="size-4 shrink-0 sm:size-5" />
            <span className="leading-tight">{l}</span>
            <Badge count={count} />
          </Button>
        ))}
        <Button variant="secondary" asChild className="panel flex h-auto min-h-14 items-center justify-center gap-1.5 px-2.5 py-3 text-sm font-bold text-amber-700 dark:text-amber-300 sm:gap-2 sm:p-4 sm:text-base">
          <Link to="/returns">
            <Undo2 className="size-4 shrink-0 sm:size-5" />
            <span className="leading-tight">المرتجعات</span>
            <Badge count={badges.returns} />
          </Link>
        </Button>
        <Button variant="secondary" asChild className="panel flex h-auto min-h-14 items-center justify-center gap-1.5 px-2.5 py-3 text-sm font-bold text-muted-foreground hover:text-foreground sm:gap-2 sm:p-4 sm:text-base">
          <Link to="/archive">
            <Archive className="size-4 shrink-0 sm:size-5" />
            <span className="leading-tight">الأرشيف الداخلي</span>
          </Link>
        </Button>
      </div>

      {tab === "purchases" ? <PurchasePricesLog canUnverify={canUnverify} /> : tab === "vehicles" ? <VehicleReport canUnverify={canUnverify} /> : tab === "customer-coils" ? <CustomerCoils /> : tab === "prices" ? <PricedInvoices canUnverify={canUnverify} /> : (<>
      <div className="panel mb-4 flex flex-col gap-3 p-3 sm:flex-row sm:flex-wrap sm:items-center sm:p-4">
        <DateRangeFields id="acc" from={from} to={to} onFrom={setFrom} onTo={setTo} />
        <div className="grid grid-cols-2 gap-2 sm:flex sm:gap-3">
          <select
            value={status}
            onChange={(e) => setStatus(e.target.value)}
            className="h-10 w-full rounded-md border border-input bg-secondary px-3 text-sm sm:w-auto"
          >
            <option value="all">كل الحالات</option>
            <option value="pending">غير مؤكدة</option>
            <option value="done">مؤكدة</option>
          </select>
          <select
            value={type}
            onChange={(e) => setType(e.target.value as typeof type)}
            className="h-10 w-full rounded-md border border-input bg-secondary px-3 text-sm sm:w-auto"
            aria-label="نوع الحركة"
          >
            <option value="all">كل الأنواع</option>
            {(Object.keys(TYPE_LABEL) as MoveType[]).map((k) => (
              <option key={k} value={k}>{TYPE_LABEL[k]}</option>
            ))}
          </select>
        </div>
        <div className="relative w-full min-w-[180px] sm:flex-1">
          <Search className="pointer-events-none absolute start-3 top-3 size-4 text-muted-foreground" />
          <Input value={term} onChange={(e) => setTerm(e.target.value)} placeholder="بحث بالمادة، الطرف، الرمز أو الملاحظات..." className="ps-9" />
        </div>
        <Button variant="secondary" className="w-full gap-1.5 sm:w-auto" onClick={handleExport}>
          <Download className="size-4" />
          تصدير Excel (.xlsx)
        </Button>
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
              <tr><td colSpan={8} className="p-8 text-center text-muted-foreground">جارٍ التحميل…</td></tr>
            ) : filtered.length === 0 ? (
              <tr><td colSpan={8} className="p-8 text-center text-muted-foreground">لا توجد حركات</td></tr>
            ) : (
              filtered.map((r) => (
                <tr key={r.id} className={`border-t border-border/60 ${r.verified ? "bg-primary/5" : ""}`}>
                  <td className="p-3">
                    <button
                      onClick={() => toggle(r.id, !r.verified)}
                      disabled={r.verified && !canUnverify}
                      className="inline-flex items-center gap-1.5 text-xs font-semibold"
                      aria-label={r.verified ? "إلغاء التشييك" : "تشييك"}
                    >
                      {r.verified ? <CheckCircle2 className="size-5 text-primary" /> : <Circle className="size-5 text-muted-foreground" />}
                      <span className={r.verified ? "text-primary" : "text-muted-foreground"}>
                        {r.verified ? "مؤكدة" : "تشييك"}
                      </span>
                    </button>
                    {r.verified && r.verified_by_name ? (
                      <p className="mt-0.5 text-[10px] text-muted-foreground">{r.verified_by_name}</p>
                    ) : null}
                  </td>
                  <td className="whitespace-nowrap p-3 text-xs text-muted-foreground">{new Date(r.created_at).toLocaleString("en-GB")}</td>
                  <td className="p-3">
                    <span className={`inline-flex items-center gap-1 rounded px-2 py-0.5 text-xs font-bold ${TYPE_CLASS[moveType(r)]}`}>
                      {moveType(r) === "return" ? <Undo2 className="size-3.5" /> : null}
                      {TYPE_LABEL[moveType(r)]}
                    </span>
                  </td>
                  <td className="p-3">{[r.material, displaySpec(r.material, r.material_spec)].filter(Boolean).join(" · ")}</td>
                  <td className="p-3 font-semibold">{Number(r.weight).toLocaleString("en-GB")}</td>
                  <td className="p-3">{r.party_name ?? "—"}</td>
                  <td className="max-w-[180px] truncate p-3 text-xs text-muted-foreground">{r.notes ?? "—"}</td>
                  <td className="p-3 font-mono text-xs text-primary"><Button variant="link" onClick={() => setMovementId(r.id)}>{r.qr_code}</Button></td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>
      </>)}
      <MovementDetails id={movementId} onClose={() => setMovementId(null)} />
    </AppShell>
  );
}
