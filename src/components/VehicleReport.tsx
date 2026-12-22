import { useMemo, useState } from "react";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { CheckCircle2, Circle, Download, Eye, Paperclip, Search, Truck } from "lucide-react";
import { toast } from "sonner";
import { DateRangeFields } from "@/components/DateRangeFields";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { supabase } from "@/integrations/supabase/client";
import { rangeEndIso, rangeStartIso, todayInput } from "@/lib/date-range";
import { exportToExcel } from "@/lib/excel";

type AttachmentImage = { name: string; path: string };

type BatchRow = {
  id: string;
  batch_code: string;
  warehouse_id: string;
  movement_ids: string[];
  total_weight: number;
  driver_name: string;
  vehicle_number: string;
  notes: string;
  images: AttachmentImage[];
  created_by_name: string;
  created_at: string;
  reviewed: boolean;
  reviewed_by_name: string | null;
};

/**
 * Accountant Vehicle Report: shows import attachment batches ("إرفاق") with driver, vehicle,
 * total weight, linked import count, image viewer (signed URLs from private `warehouse` bucket),
 * review/verify action, search, filters, and true Excel (.xlsx) export.
 */
export function VehicleReport({ canUnverify = false }: { canUnverify?: boolean }) {
  const qc = useQueryClient();
  const [from, setFrom] = useState(todayInput());
  const [to, setTo] = useState("");
  const [selectedVehicle, setSelectedVehicle] = useState("");
  const [status, setStatus] = useState<"all" | "pending" | "done">("all");
  const [term, setTerm] = useState("");
  const [viewer, setViewer] = useState<{ title: string; urls: { name: string; url: string }[] } | null>(null);
  const [loadingImgs, setLoadingImgs] = useState(false);

  const start = rangeStartIso(from) ?? new Date(0).toISOString();
  const end = rangeEndIso(to);

  const { data: batches = [], isLoading } = useQuery({
    queryKey: ["import-attachment-batches", start, end],
    queryFn: async () => {
      let q = (supabase as any)
        .from("import_attachment_batches")
        .select("*")
        .gte("created_at", start)
        .order("created_at", { ascending: false })
        .limit(500);
      if (end) q = q.lte("created_at", end);
      const { data, error } = await q;
      if (error) throw error;
      return (data ?? []) as BatchRow[];
    },
  });

  const vehicles = useMemo(() => {
    const s = new Set<string>();
    for (const b of batches) if (b.vehicle_number?.trim()) s.add(b.vehicle_number.trim());
    return [...s].sort((a, b) => a.localeCompare(b, "ar"));
  }, [batches]);

  const filtered = useMemo(() => {
    const t = term.trim().toLowerCase();
    return batches.filter((b) => {
      if (selectedVehicle && b.vehicle_number.trim() !== selectedVehicle) return false;
      if (status === "done" && !b.reviewed) return false;
      if (status === "pending" && b.reviewed) return false;
      if (!t) return true;
      return [b.batch_code, b.vehicle_number, b.driver_name, b.notes, b.created_by_name]
        .filter(Boolean)
        .some((v) => String(v).toLowerCase().includes(t));
    });
  }, [batches, selectedVehicle, status, term]);

  const grouped = useMemo(() => {
    const map = new Map<string, { vehicle: string; count: number; weight: number; drivers: Set<string>; images: number }>();
    for (const b of filtered) {
      const key = b.vehicle_number.trim() || "غير محدد";
      const cur = map.get(key) ?? { vehicle: key, count: 0, weight: 0, drivers: new Set<string>(), images: 0 };
      cur.count += 1;
      cur.weight += Number(b.total_weight || 0);
      cur.images += Array.isArray(b.images) ? b.images.length : 0;
      if (b.driver_name.trim()) cur.drivers.add(b.driver_name.trim());
      map.set(key, cur);
    }
    return [...map.values()].sort((a, b) => b.weight - a.weight);
  }, [filtered]);

  const totalWeight = filtered.reduce((s, b) => s + Number(b.total_weight || 0), 0);

  async function toggleReviewed(id: string, reviewed: boolean) {
    if (!reviewed && !canUnverify) {
      toast.error("فك التشييك متاح للإدارة فقط");
      return;
    }
    const { error } = await (supabase as any).rpc("set_attachment_batch_reviewed", { p_id: id, p_reviewed: reviewed });
    if (error) {
      toast.error(error.message || "تعذر تحديث الحالة");
      return;
    }
    toast.success(reviewed ? "تم تأكيد مراجعة المرفقات" : "أُلغي التأكيد");
    qc.invalidateQueries({ queryKey: ["import-attachment-batches"] });
    qc.invalidateQueries({ queryKey: ["acc-badges"] });
  }

  async function openImages(b: BatchRow) {
    const imgs = Array.isArray(b.images) ? b.images : [];
    if (imgs.length === 0) return;
    setLoadingImgs(true);
    try {
      const urls: { name: string; url: string }[] = [];
      for (const img of imgs) {
        const { data, error } = await supabase.storage.from("warehouse").createSignedUrl(img.path, 3600);
        if (!error && data?.signedUrl) urls.push({ name: img.name, url: data.signedUrl });
      }
      if (urls.length === 0) toast.error("تعذر فتح الصور المرفقة");
      else setViewer({ title: `مرفقات الدفعة ${b.batch_code} — ${b.vehicle_number || "—"}`, urls });
    } finally {
      setLoadingImgs(false);
    }
  }

  function handleExport() {
    exportToExcel(
      `masto-vehicle-report-${todayInput()}`,
      "تقرير المركبات",
      ["رمز الدفعة", "التاريخ والوقت", "رقم المركبة", "اسم السائق", "عدد الواردات", "إجمالي الوزن (كغ)", "عدد المرفقات", "الحالة", "ملاحظات", "المرسل"],
      filtered.map((b) => [
        b.batch_code,
        new Date(b.created_at).toLocaleString("en-GB"),
        b.vehicle_number || "—",
        b.driver_name || "—",
        b.movement_ids?.length ?? 0,
        Number(b.total_weight),
        Array.isArray(b.images) ? b.images.length : 0,
        b.reviewed ? "مؤكدة" : "بانتظار المراجعة",
        b.notes || "",
        b.created_by_name || "",
      ]),
    );
  }

  return (
    <div className="space-y-4">
      <div className="panel space-y-3 p-3 sm:p-4">
        <div className="flex flex-col gap-3 sm:flex-row sm:flex-wrap sm:items-end">
          <DateRangeFields id="veh" from={from} to={to} onFrom={setFrom} onTo={setTo} />
          <div className="grid grid-cols-2 gap-2 sm:flex sm:items-end sm:gap-3">
            <div className="min-w-0 space-y-1.5 sm:min-w-[160px]">
              <label htmlFor="veh-select" className="text-xs text-muted-foreground">رقم المركبة</label>
              <select
                id="veh-select"
                value={selectedVehicle}
                onChange={(e) => setSelectedVehicle(e.target.value)}
                className="h-10 w-full rounded-md border border-input bg-secondary px-3 text-sm"
              >
                <option value="">كل المركبات</option>
                {vehicles.map((v) => <option key={v} value={v}>{v}</option>)}
              </select>
            </div>
            <div className="min-w-0 space-y-1.5">
              <label htmlFor="veh-status" className="text-xs text-muted-foreground">الحالة</label>
              <select
                id="veh-status"
                value={status}
                onChange={(e) => setStatus(e.target.value as typeof status)}
                className="h-10 w-full rounded-md border border-input bg-secondary px-3 text-sm sm:w-auto"
              >
                <option value="all">كل الحالات</option>
                <option value="pending">غير مراجَعة</option>
                <option value="done">مؤكدة</option>
              </select>
            </div>
          </div>
          <div className="relative w-full min-w-[180px] sm:flex-1">
            <Search className="pointer-events-none absolute start-3 top-3 size-4 text-muted-foreground" />
            <Input value={term} onChange={(e) => setTerm(e.target.value)} placeholder="بحث بالرمز، السيارة، السائق أو الملاحظات..." className="ps-9" />
          </div>
          <Button variant="secondary" className="w-full gap-1.5 sm:w-auto" onClick={handleExport}>
            <Download className="size-4" />
            تصدير Excel (.xlsx)
          </Button>
        </div>
        <div className="flex flex-wrap gap-4 text-sm">
          <span className="text-muted-foreground">الدفعات المرفقة: <strong className="text-foreground">{filtered.length}</strong></span>
          <span className="text-muted-foreground">عدد المركبات: <strong className="text-foreground">{grouped.length}</strong></span>
          <span className="text-muted-foreground">إجمالي الوزن: <strong className="text-primary">{totalWeight.toLocaleString("en-GB")} كغ</strong></span>
        </div>
      </div>

      {grouped.length > 0 ? (
        <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
          {grouped.map((g) => (
            <button
              type="button"
              key={g.vehicle}
              onClick={() => setSelectedVehicle((cur) => (cur === g.vehicle || g.vehicle === "غير محدد" ? "" : g.vehicle))}
              className={`panel flex items-start gap-3 p-4 text-start transition-colors hover:border-primary ${selectedVehicle === g.vehicle ? "border-primary bg-primary/10" : ""}`}
            >
              <span className="grid size-10 shrink-0 place-items-center rounded-lg bg-primary/15 text-primary">
                <Truck className="size-5" />
              </span>
              <div className="min-w-0 flex-1">
                <p className="truncate font-bold">{g.vehicle}</p>
                <p className="text-xs text-muted-foreground">
                  {g.count} دفعة · {g.images} صورة · <strong className="text-primary">{g.weight.toLocaleString("en-GB")} كغ</strong>
                </p>
                {g.drivers.size > 0 ? (
                  <p className="mt-1 truncate text-xs text-muted-foreground">السائقون: {[...g.drivers].join("، ")}</p>
                ) : null}
              </div>
            </button>
          ))}
        </div>
      ) : null}

      <div className="panel overflow-x-auto">
        <table className="w-full min-w-[920px] text-sm">
          <thead className="bg-secondary/60 text-xs text-muted-foreground">
            <tr>
              <th className="p-3 text-start">تشييك</th>
              <th className="p-3 text-start">الرمز</th>
              <th className="p-3 text-start">التاريخ والوقت</th>
              <th className="p-3 text-start">رقم المركبة</th>
              <th className="p-3 text-start">اسم السائق</th>
              <th className="p-3 text-start">الحركات / الوزن</th>
              <th className="p-3 text-start">ملاحظات</th>
              <th className="p-3 text-start">المرفقات</th>
            </tr>
          </thead>
          <tbody>
            {isLoading ? (
              <tr><td colSpan={8} className="p-8 text-center text-muted-foreground">جارٍ التحميل…</td></tr>
            ) : filtered.length === 0 ? (
              <tr><td colSpan={8} className="p-8 text-center text-muted-foreground">لا توجد مرفقات واردات في هذه الفترة — استخدم زر «إرفاق» من سجل الحركات</td></tr>
            ) : (
              filtered.map((b) => (
                <tr key={b.id} className={`border-t border-border/60 ${b.reviewed ? "bg-primary/5" : ""}`}>
                  <td className="p-3">
                    <button
                      onClick={() => toggleReviewed(b.id, !b.reviewed)}
                      disabled={b.reviewed && !canUnverify}
                      className="inline-flex items-center gap-1.5 text-xs font-semibold"
                    >
                      {b.reviewed ? <CheckCircle2 className="size-5 text-primary" /> : <Circle className="size-5 text-muted-foreground" />}
                      <span className={b.reviewed ? "text-primary" : "text-muted-foreground"}>{b.reviewed ? "مؤكدة" : "تشييك"}</span>
                    </button>
                    {b.reviewed && b.reviewed_by_name ? <p className="mt-0.5 text-[10px] text-muted-foreground">{b.reviewed_by_name}</p> : null}
                  </td>
                  <td className="p-3 font-mono text-xs font-bold text-primary">{b.batch_code}</td>
                  <td className="whitespace-nowrap p-3 text-xs text-muted-foreground">{new Date(b.created_at).toLocaleString("en-GB")}</td>
                  <td className="p-3 font-semibold">{b.vehicle_number || "—"}</td>
                  <td className="p-3">{b.driver_name || "—"}</td>
                  <td className="p-3 text-xs">
                    <strong className="text-primary">{Number(b.total_weight).toLocaleString("en-GB")} كغ</strong>
                    <span className="block text-muted-foreground">{b.movement_ids?.length ?? 0} حركة وارد</span>
                  </td>
                  <td className="max-w-[180px] truncate p-3 text-xs text-muted-foreground">{b.notes || "—"}</td>
                  <td className="p-3">
                    <Button size="sm" variant="secondary" className="gap-1.5" disabled={loadingImgs} onClick={() => openImages(b)}>
                      <Paperclip className="size-4" />
                      <Eye className="size-3.5" />
                      {Array.isArray(b.images) ? b.images.length : 0} صورة
                    </Button>
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>

      <Dialog open={!!viewer} onOpenChange={(o) => !o && setViewer(null)}>
        <DialogContent className="max-h-[90vh] max-w-3xl overflow-y-auto">
          <DialogHeader>
            <DialogTitle>{viewer?.title}</DialogTitle>
          </DialogHeader>
          <div className="grid gap-4 sm:grid-cols-2">
            {viewer?.urls.map((u, i) => (
              <a key={i} href={u.url} target="_blank" rel="noreferrer" className="panel block overflow-hidden p-2 hover:border-primary">
                <img src={u.url} alt={u.name} className="max-h-72 w-full rounded object-contain" />
                <p className="mt-1 truncate text-center text-xs text-muted-foreground">{u.name}</p>
              </a>
            ))}
          </div>
        </DialogContent>
      </Dialog>
    </div>
  );
}
