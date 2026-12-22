import { useMemo, useState } from "react";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { CheckCircle2, Circle, Download, Search } from "lucide-react";
import { toast } from "sonner";
import { DateRangeFields } from "@/components/DateRangeFields";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { supabase } from "@/integrations/supabase/client";
import { displaySpec } from "@/lib/catalog";
import { exportToExcel } from "@/lib/excel";
import { rangeEndIso, rangeStartIso, todayInput } from "@/lib/date-range";

type PurchaseLogRow = {
  movement_id: string;
  unit_price: number;
  total_cost: number;
  notes: string;
  priced_by_name: string;
  priced_at: string;
  verified: boolean;
  verified_by_name: string | null;
  movements: {
    qr_code: string;
    material: string;
    material_spec: string | null;
    weight: number;
    party_name: string | null;
    driver_name: string | null;
    vehicle_number: string | null;
    created_at: string;
  } | null;
};

export function PurchasePricesLog({ canUnverify }: { canUnverify: boolean }) {
  const qc = useQueryClient();
  const [from, setFrom] = useState(todayInput());
  const [to, setTo] = useState("");
  const [status, setStatus] = useState<"all" | "pending" | "done">("all");
  const [term, setTerm] = useState("");

  const start = rangeStartIso(from) ?? new Date(0).toISOString();
  const end = rangeEndIso(to);

  const { data: rows = [], isLoading } = useQuery({
    queryKey: ["accountant-purchase-prices", start, end],
    queryFn: async () => {
      let q = (supabase as any)
        .from("import_purchase_prices")
        .select("movement_id, unit_price, total_cost, notes, priced_by_name, priced_at, verified, verified_by_name, movements(qr_code, material, material_spec, weight, party_name, driver_name, vehicle_number, created_at)")
        .gte("priced_at", start)
        .order("priced_at", { ascending: false })
        .limit(1000);
      if (end) q = q.lte("priced_at", end);
      const { data, error } = await q;
      if (error) throw error;
      return (data ?? []) as PurchaseLogRow[];
    },
  });

  const filtered = useMemo(() => {
    const t = term.trim().toLowerCase();
    return rows.filter((r) => {
      if (status === "done" && !r.verified) return false;
      if (status === "pending" && r.verified) return false;
      if (!t) return true;
      return [
        r.movements?.qr_code,
        r.movements?.material,
        r.movements?.party_name,
        r.movements?.driver_name,
        r.movements?.vehicle_number,
        r.priced_by_name,
      ]
        .filter(Boolean)
        .some((v) => String(v).toLowerCase().includes(t));
    });
  }, [rows, status, term]);

  const totalCost = filtered.reduce((s, r) => s + Number(r.total_cost || 0), 0);
  const totalWeight = filtered.reduce((s, r) => s + Number(r.movements?.weight || 0), 0);

  async function toggle(id: string, verified: boolean) {
    if (!verified && !canUnverify) {
      toast.error("فك التشييك متاح للإدارة فقط");
      return;
    }
    const { error } = await (supabase as any).rpc("set_purchase_verified", {
      p_movement_id: id,
      p_verified: verified,
    });
    if (error) {
      toast.error(error.message || "تعذر تحديث الحالة");
      return;
    }
    toast.success(verified ? "تم التشييك" : "أُلغي التشييك");
    qc.invalidateQueries({ queryKey: ["accountant-purchase-prices"] });
    qc.invalidateQueries({ queryKey: ["import-purchase-prices"] });
  }

  function exportCsv() {
    exportToExcel(
      `masto-purchases-${todayInput()}`,
      "قيم المشتريات",
      ["وقت التسعير", "الرمز", "المادة", "الوزن (كغ)", "المورّد", "السائق / المركبة", "سعر الطن", "التكلفة الإجمالية", "سعّره", "الحالة"],
      filtered.map((r) => [
        new Date(r.priced_at).toLocaleString("en-GB"),
        r.movements?.qr_code ?? "",
        [r.movements?.material, displaySpec(r.movements?.material ?? "", r.movements?.material_spec ?? null)].filter(Boolean).join(" · "),
        Number(r.movements?.weight ?? 0),
        r.movements?.party_name ?? "",
        [r.movements?.driver_name, r.movements?.vehicle_number].filter(Boolean).join(" / "),
        Number(r.unit_price),
        Number(r.total_cost),
        r.priced_by_name,
        r.verified ? "مؤكدة" : "غير مؤكدة",
      ]),
    );
  }

  return (
    <div className="space-y-4">
      <div className="panel space-y-3 p-3 sm:p-4">
        <div className="flex flex-col gap-3 sm:flex-row sm:flex-wrap sm:items-end">
          <DateRangeFields id="pur-acc" from={from} to={to} onFrom={setFrom} onTo={setTo} />
          <select
            value={status}
            onChange={(e) => setStatus(e.target.value as typeof status)}
            className="h-10 w-full rounded-md border border-input bg-secondary px-3 text-sm sm:w-auto"
          >
            <option value="all">كل الحالات</option>
            <option value="pending">غير مؤكدة</option>
            <option value="done">مؤكدة</option>
          </select>
          <div className="relative w-full min-w-[180px] sm:flex-1">
            <Search className="pointer-events-none absolute start-3 top-3 size-4 text-muted-foreground" />
            <Input value={term} onChange={(e) => setTerm(e.target.value)} placeholder="بحث بالرمز، المورّد، المركبة أو السائق..." className="ps-9" />
          </div>
          <Button variant="secondary" className="w-full gap-1.5 sm:w-auto" onClick={exportCsv}>
            <Download className="size-4" />
            تصدير Excel
          </Button>
        </div>
        <div className="flex flex-wrap gap-4 text-sm">
          <span className="text-muted-foreground">عدد الواردات: <strong className="text-foreground">{filtered.length}</strong></span>
          <span className="text-muted-foreground">إجمالي الوزن: <strong className="text-foreground">{totalWeight.toLocaleString("en-GB")} كغ</strong></span>
          <span className="text-muted-foreground">إجمالي قيمة المشتريات: <strong className="text-primary">{totalCost.toLocaleString("en-GB")}</strong></span>
        </div>
      </div>

      <div className="panel overflow-x-auto">
        <table className="w-full min-w-[940px] text-sm">
          <thead className="bg-secondary/60 text-xs text-muted-foreground">
            <tr>
              <th className="p-3 text-start">تشييك</th>
              <th className="p-3 text-start">الرمز</th>
              <th className="p-3 text-start">المادة والمواصفة</th>
              <th className="p-3 text-start">الوزن (كغ)</th>
              <th className="p-3 text-start">المورّد</th>
              <th className="p-3 text-start">السائق / المركبة</th>
              <th className="p-3 text-start">سعر الطن</th>
              <th className="p-3 text-start">التكلفة الإجمالية</th>
              <th className="p-3 text-start">وقت التسعير</th>
            </tr>
          </thead>
          <tbody>
            {isLoading ? (
              <tr><td colSpan={9} className="p-8 text-center text-muted-foreground">جارٍ التحميل…</td></tr>
            ) : filtered.length === 0 ? (
              <tr><td colSpan={9} className="p-8 text-center text-muted-foreground">لا توجد قيم مشتريات مسجلة — تُسعّر من واجهة المدير</td></tr>
            ) : (
              filtered.map((r) => (
                <tr key={r.movement_id} className={`border-t border-border/60 ${r.verified ? "bg-primary/5" : ""}`}>
                  <td className="p-3">
                    <button
                      onClick={() => toggle(r.movement_id, !r.verified)}
                      disabled={r.verified && !canUnverify}
                      className="inline-flex items-center gap-1.5 text-xs font-semibold"
                    >
                      {r.verified ? <CheckCircle2 className="size-5 text-primary" /> : <Circle className="size-5 text-muted-foreground" />}
                      <span className={r.verified ? "text-primary" : "text-muted-foreground"}>{r.verified ? "مؤكدة" : "تشييك"}</span>
                    </button>
                    {r.verified && r.verified_by_name ? <p className="mt-0.5 text-[10px] text-muted-foreground">{r.verified_by_name}</p> : null}
                  </td>
                  <td className="p-3 font-mono text-xs text-primary">{r.movements?.qr_code ?? "—"}</td>
                  <td className="p-3">{[r.movements?.material, displaySpec(r.movements?.material ?? "", r.movements?.material_spec ?? null)].filter(Boolean).join(" · ")}</td>
                  <td className="p-3 font-semibold">{Number(r.movements?.weight ?? 0).toLocaleString("en-GB")}</td>
                  <td className="p-3">{r.movements?.party_name || "—"}</td>
                  <td className="p-3 text-xs">{[r.movements?.driver_name, r.movements?.vehicle_number].filter(Boolean).join(" / ") || "—"}</td>
                  <td className="p-3">{Number(r.unit_price).toLocaleString("en-GB")}</td>
                  <td className="p-3 font-bold text-primary">{Number(r.total_cost).toLocaleString("en-GB")}</td>
                  <td className="p-3 text-xs text-muted-foreground">
                    {new Date(r.priced_at).toLocaleString("en-GB")}
                    {r.priced_by_name ? <p className="mt-0.5 text-[10px]">بواسطة: {r.priced_by_name}</p> : null}
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
