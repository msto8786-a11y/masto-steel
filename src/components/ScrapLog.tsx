import { useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { supabase } from "@/integrations/supabase/client";
import { useWarehouses } from "@/lib/session";
import { scrapSnapshot } from "@/lib/manager-data";

export function ScrapLog({ showWarehouse = false }: { showWarehouse?: boolean }) {
  const [term, setTerm] = useState("");
  const [from, setFrom] = useState("");
  const [to, setTo] = useState("");
  const [warehouse, setWarehouse] = useState("all");
  const { data: warehouses = [] } = useWarehouses();
  const { data: rows = [], isLoading, error } = useQuery({
    queryKey: ["scrap-log", from, to, warehouse],
    queryFn: async () => {
      let q = supabase.from("rolling_jobs").select("id, qr_code, created_at, created_by_name, warehouse_id, scrap_weight, scrap_notes, consumed_weight, movement:movements!rolling_jobs_movement_id_fkey(material, material_spec)").gt("scrap_weight", 0).order("created_at", { ascending: false });
      if (from) q = q.gte("created_at", new Date(`${from}T00:00:00`).toISOString());
      if (to) q = q.lte("created_at", new Date(`${to}T23:59:59.999`).toISOString());
      if (warehouse !== "all") q = q.eq("warehouse_id", warehouse);
      const { data, error } = await q;
      if (error) throw error;
      return scrapSnapshot(data).rows;
    },
  });
  const filtered = rows.filter((r) => [r.qr_code, r.movement?.material, r.movement?.material_spec, r.scrap_notes, r.created_by_name].some((v) => (v ?? "").toLowerCase().includes(term.trim().toLowerCase())));
  return <>
    <div className="mb-4 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
      <div className="space-y-2"><Label htmlFor="scrap-search">بحث</Label><Input id="scrap-search" value={term} onChange={(e) => setTerm(e.target.value)} placeholder="رمز الرول أو المادة" /></div>
      <div className="space-y-2"><Label htmlFor="scrap-from">من تاريخ</Label><Input id="scrap-from" type="date" value={from} onChange={(e) => setFrom(e.target.value)} /></div>
      <div className="space-y-2"><Label htmlFor="scrap-to">إلى تاريخ</Label><Input id="scrap-to" type="date" min={from || undefined} value={to} onChange={(e) => setTo(e.target.value)} /></div>
      {showWarehouse ? <div className="space-y-2"><Label htmlFor="scrap-warehouse">المستودع</Label><select id="scrap-warehouse" className="h-10 w-full rounded-md border border-input bg-secondary px-3 text-sm" value={warehouse} onChange={(e) => setWarehouse(e.target.value)}><option value="all">كل المستودعات</option>{warehouses.map((w) => <option key={w.id} value={w.id}>{w.name}</option>)}</select></div> : null}
    </div>
    {error ? <p role="alert" className="p-4 text-destructive">تعذر تحميل سجل الهالك، أعد المحاولة</p> : isLoading ? <p className="p-4 text-muted-foreground">جارٍ التحميل…</p> : <>
      <p className="mb-4 border-b border-border pb-4 font-semibold">إجمالي الهالك: <span className="text-destructive">{scrapSnapshot(filtered).total.toLocaleString("ar-EG")} كغ</span> · العمليات: {filtered.length}</p>
      {!filtered.length ? <p className="p-4 text-muted-foreground">لا يوجد هالك في هذه الفترة</p> : <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">{filtered.map((r) => <div key={r.id} className="panel space-y-2 p-4">
        <div className="flex flex-wrap justify-between gap-2"><span dir="ltr" className="font-mono font-bold text-primary">{r.qr_code}</span><span className="text-xs text-muted-foreground">{new Date(r.created_at).toLocaleString("ar-EG")}</span></div>
        <p className="font-semibold">{r.movement?.material ?? "رول"} <span dir="ltr" className="text-sm text-muted-foreground">{r.movement?.material_spec}</span></p>
        <p className="font-bold text-destructive">الهالك: {Number(r.scrap_weight).toLocaleString("ar-EG")} كغ</p>
        <p className="text-sm">المستخدم من الرول: {Number(r.consumed_weight ?? 0).toLocaleString("ar-EG")} كغ</p>
        <p className="break-words text-sm text-muted-foreground">{r.scrap_notes || "—"}</p>
        {showWarehouse ? <p className="text-xs text-muted-foreground">المستودع: {warehouses.find((w) => w.id === r.warehouse_id)?.name ?? "—"}</p> : null}
        <p className="text-xs text-muted-foreground">المسجّل: {r.created_by_name ?? "—"}</p>
      </div>)}</div>}
    </>}
  </>;
}