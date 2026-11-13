import { Fragment, useMemo, useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { ChevronDown, ChevronLeft, Download, Search } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { supabase } from "@/integrations/supabase/client";
import { useWarehouses } from "@/lib/session";

type Range = "today" | "week" | "month" | "all";

export function RollingLog({ showWarehouse = false }: { showWarehouse?: boolean }) {
  const [range, setRange] = useState<Range>("month");
  const [term, setTerm] = useState("");
  const [wh, setWh] = useState("all");
  const [open, setOpen] = useState<string | null>(null);
  const { data: warehouses = [] } = useWarehouses();

  const since = useMemo(() => {
    const d = new Date();
    if (range === "today") d.setHours(0, 0, 0, 0);
    else if (range === "week") d.setDate(d.getDate() - 7);
    else if (range === "month") d.setMonth(d.getMonth() - 1);
    else return null;
    return d.toISOString();
  }, [range]);

  const { data: jobs = [], isLoading, error: readError } = useQuery({
    queryKey: ["rolling-log", since],
    queryFn: async () => {
      let q = supabase
        .from("rolling_jobs")
        .select("id, qr_code, notes, created_at, created_by_name, warehouse_id, mode, consumed_weight, output_weight, remaining_weight, scrap_weight, scrap_notes, movement:movements!rolling_jobs_movement_id_fkey(material, material_spec, weight), sheets:rolling_sheets!rolling_sheets_job_id_fkey(id, sheet_count, length_cm, width_cm, thickness_mm, weight_kg, output_movement:movements!rolling_sheets_output_movement_id_fkey(qr_code))")
        .order("created_at", { ascending: false })
        .limit(1000);
      if (since) q = q.gte("created_at", since);
      const { data, error } = await q;
      if (error) throw error;
      return data as any[];
    },
  });

  const whName = (id: string | null) => warehouses.find((w) => w.id === id)?.name ?? "—";
  const t = term.trim().toLowerCase();
  const rows = jobs.filter(
    (j) =>
      (wh === "all" || j.warehouse_id === wh) &&
      (!t || [j.qr_code, j.created_by_name, j.movement?.material, j.notes].some((v: string | null) => v?.toLowerCase().includes(t))),
  );
  const totalSheets = rows.reduce((s, j) => s + j.sheets.reduce((a: number, x: any) => a + Number(x.sheet_count), 0), 0);

  function exportCsv() {
    const lines = [["التاريخ", "المستودع", "رمز QR", "المادة", "المواصفة", "وزن الرول الأصلي", "عدد", "الطول سم", "العرض سم", "السماكة مم", "المسجّل", "ملاحظات", "نوع الدرفلة", "المستخدم كغ", "الألواح كغ", "المتبقي كغ", "الهالك كغ", "ملاحظة الهالك", "وزن السطر كغ", "رمز الألواح"]];
    for (const j of rows)
      for (const s of j.sheets.length ? j.sheets : [{}])
        lines.push([
          new Date(j.created_at).toLocaleString("ar-EG"), whName(j.warehouse_id), j.qr_code, j.movement?.material ?? "",
          j.movement?.material_spec ?? "", j.movement?.weight ?? "", (s.sheet_count > 0 ? s.sheet_count : "-"), s.length_cm ?? "", s.width_cm ?? "",
          s.thickness_mm ?? "", j.created_by_name ?? "", j.notes ?? "",
          j.mode === "full" ? "كاملة" : j.mode === "partial" ? "جزئية" : "سجل قديم", j.consumed_weight ?? "", j.output_weight ?? "", j.remaining_weight ?? "", j.scrap_weight ?? 0, j.scrap_notes ?? "", s.weight_kg ?? "", s.output_movement?.qr_code ?? "",
        ]);
    const csv = "\uFEFF" + lines.map((l) => l.map((c) => `"${String(c).replace(/"/g, '""')}"`).join(",")).join("\n");
    const a = document.createElement("a");
    a.href = URL.createObjectURL(new Blob([csv], { type: "text/csv" }));
    a.download = `rolling-log-${Date.now()}.csv`;
    a.click();
  }

  return (
    <div className="space-y-4">
      <div className="grid grid-cols-2 gap-3 md:grid-cols-3">
        <div className="panel p-4"><p className="text-xs text-muted-foreground">عمليات الدرفلة</p><p className="text-2xl font-bold text-primary">{rows.length}</p></div>
        <div className="panel p-4"><p className="text-xs text-muted-foreground">إجمالي الألواح المنتجة</p><p className="text-2xl font-bold text-accent">{totalSheets}</p></div>
      </div>
      <div className="panel flex flex-wrap items-center gap-3 p-4">
        <div className="relative min-w-[200px] flex-1">
          <Search className="pointer-events-none absolute end-3 top-1/2 size-4 -translate-y-1/2 text-muted-foreground" />
          <Input value={term} onChange={(e) => setTerm(e.target.value)} placeholder="بحث برمز QR، المادة، أو الموظف" className="pe-9" />
        </div>
        <select value={range} onChange={(e) => setRange(e.target.value as Range)} className="h-10 rounded-md border border-input bg-secondary px-3 text-sm">
          <option value="today">اليوم</option>
          <option value="week">آخر 7 أيام</option>
          <option value="month">آخر شهر</option>
          <option value="all">الكل</option>
        </select>
        {showWarehouse ? (
          <select value={wh} onChange={(e) => setWh(e.target.value)} className="h-10 rounded-md border border-input bg-secondary px-3 text-sm">
            <option value="all">كل المستودعات</option>
            {warehouses.map((w) => <option key={w.id} value={w.id}>{w.name}</option>)}
          </select>
        ) : null}
        <Button variant="secondary" className="gap-2" onClick={exportCsv}><Download className="size-4" /> تصدير</Button>
      </div>
      <div className="panel overflow-x-auto">
        <table className="w-full min-w-[720px] text-sm">
          <thead className="bg-secondary/60 text-xs text-muted-foreground">
            <tr>
              <th className="p-3" />
              <th className="p-3 text-start">التاريخ والوقت</th>
              <th className="p-3 text-start">رمز QR</th>
              <th className="p-3 text-start">المادة</th>
              <th className="p-3 text-start">الألواح</th>
              <th className="p-3 text-start">الهالك (كغ)</th>
              {showWarehouse ? <th className="p-3 text-start">المستودع</th> : null}
              <th className="p-3 text-start">المسجّل</th>
            </tr>
          </thead>
          <tbody>
            {readError ? (
              <tr><td colSpan={showWarehouse ? 8 : 7} role="alert" className="p-8 text-center text-destructive">تعذر تحميل سجل الدرفلة، أعد المحاولة</td></tr>
            ) : isLoading ? (
              <tr><td colSpan={showWarehouse ? 8 : 7} className="p-8 text-center text-muted-foreground">جارٍ التحميل…</td></tr>
            ) : rows.length === 0 ? (
              <tr><td colSpan={showWarehouse ? 8 : 7} className="p-8 text-center text-muted-foreground">لا توجد عمليات درفلة</td></tr>
            ) : rows.map((j) => {
              const isOpen = open === j.id;
              const count = j.sheets.reduce((a: number, x: any) => a + Number(x.sheet_count), 0);
              return (
                <Fragment key={j.id}>
                  <tr className="cursor-pointer border-t border-border/60 hover:bg-secondary/40" onClick={() => setOpen(isOpen ? null : j.id)}>
                    <td className="p-3">{isOpen ? <ChevronDown className="size-4" /> : <ChevronLeft className="size-4" />}</td>
                    <td className="whitespace-nowrap p-3">{new Date(j.created_at).toLocaleString("ar-EG")}</td>
                    <td className="p-3 font-mono text-primary">{j.qr_code}</td>
                    <td className="p-3">{j.movement ? `${j.movement.material}${j.movement.material_spec ? " · " + j.movement.material_spec : ""} (${j.movement.weight} كغ)` : "—"}</td>
                    <td className="p-3 font-bold">{count > 0 ? count : "---"} <span className="text-xs font-normal text-muted-foreground">({j.sheets.length} صف)</span></td>
                    <td className="p-3 font-semibold text-destructive">{Number(j.scrap_weight ?? 0).toLocaleString("ar-EG")}</td>
                    {showWarehouse ? <td className="p-3">{whName(j.warehouse_id)}</td> : null}
                    <td className="p-3">{j.created_by_name ?? "—"}</td>
                  </tr>
                  {isOpen ? (
                    <tr className="bg-secondary/20">
                      <td colSpan={showWarehouse ? 8 : 7} className="p-3">
                         {j.mode ? <div className="mb-3 grid grid-cols-2 gap-2 text-xs sm:grid-cols-4">
                           <p>الدرفلة: <strong>{j.mode === "full" ? "كاملة" : "جزئية"}</strong></p>
                           <p>المستخدم: <strong>{j.consumed_weight} كغ</strong></p>
                           <p>الألواح: <strong>{j.output_weight} كغ</strong></p>
                           <p>الهالك: <strong>{Number(j.scrap_weight ?? 0).toLocaleString("ar-EG")} كغ</strong></p>
                           <p>المتبقي وقت العملية: <strong>{j.remaining_weight} كغ</strong></p>
                         </div> : <p className="mb-2 text-xs text-muted-foreground">سجل قديم — لم ينفّذ تحويل مخزون</p>}
                        <table className="w-full text-xs">
                          <thead className="text-muted-foreground">
                             <tr><th className="p-1.5 text-start">#</th><th className="p-1.5 text-start">العدد</th><th className="p-1.5 text-start">الطول (سم)</th><th className="p-1.5 text-start">العرض (سم)</th><th className="p-1.5 text-start">السماكة (مم)</th><th className="p-1.5 text-start">وزن السطر (كغ)</th><th className="p-1.5 text-start">QR الألواح</th></tr>
                          </thead>
                          <tbody>
                            {j.sheets.map((s: any, i: number) => (
                              <tr key={s.id} className="border-t border-border/40">
                                <td className="p-1.5">{i + 1}</td><td className="p-1.5">{s.sheet_count > 0 ? s.sheet_count : "---"}</td><td className="p-1.5">{s.length_cm ?? "—"}</td><td className="p-1.5">{s.width_cm ?? "—"}</td><td className="p-1.5">{s.thickness_mm ?? "—"}</td>
                                 <td className="p-1.5">{s.weight_kg ?? "—"}</td><td className="p-1.5 font-mono text-primary">{s.output_movement?.qr_code ?? "—"}</td>
                              </tr>
                            ))}
                          </tbody>
                        </table>
                        {j.scrap_notes ? <p className="mt-2 text-xs text-muted-foreground">ملاحظة الهالك: {j.scrap_notes}</p> : null}
                        {j.notes ? <p className="mt-2 text-xs text-muted-foreground">ملاحظات: {j.notes}</p> : null}
                      </td>
                    </tr>
                  ) : null}
                </Fragment>
              );
            })}
          </tbody>
        </table>
      </div>
    </div>
  );
}
