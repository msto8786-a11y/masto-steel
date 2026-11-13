import { useState } from "react";
import { createFileRoute } from "@tanstack/react-router";
import { useQuery } from "@tanstack/react-query";
import { AppShell } from "@/components/AppShell";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { supabase } from "@/integrations/supabase/client";
import { hasRollingScrap } from "@/lib/movement-log";

export const Route = createFileRoute("/_authenticated/scrap-log")({
  head: () => ({ meta: [
    { title: "سجل الهالك | ماستو ستيل" },
    { name: "description", content: "هالك عمليات درفلة الرول في مستودعات ماستو ستيل حسب الرمز والتاريخ." },
    { property: "og:title", content: "سجل الهالك | ماستو ستيل" },
    { property: "og:description", content: "تفاصيل وزن الهالك وملاحظاته لكل رول مدرفل." },
    { property: "og:type", content: "website" },
    { name: "twitter:card", content: "summary_large_image" },
  ] }),
  component: ScrapLog,
});

function ScrapLog() {
  const [term, setTerm] = useState("");
  const [from, setFrom] = useState("");
  const [to, setTo] = useState("");
  const { data: rows = [], isLoading, error } = useQuery({
    queryKey: ["scrap-log", from, to],
    queryFn: async () => {
      let q = supabase.from("rolling_jobs").select("id, qr_code, created_at, created_by_name, scrap_weight, scrap_notes, consumed_weight, movement:movements!rolling_jobs_movement_id_fkey(material, material_spec)").gt("scrap_weight", 0).order("created_at", { ascending: false });
      if (from) q = q.gte("created_at", new Date(`${from}T00:00:00`).toISOString());
      if (to) q = q.lte("created_at", new Date(`${to}T23:59:59.999`).toISOString());
      const { data, error } = await q;
      if (error) throw error;
      return data.filter(hasRollingScrap);
    },
  });
  const filtered = rows.filter((r) => [r.qr_code, r.movement?.material, r.movement?.material_spec, r.scrap_notes, r.created_by_name].some((v) => (v ?? "").toLowerCase().includes(term.trim().toLowerCase())));
  return <AppShell title="سجل الهالك" backTo="/services">
    <div className="mb-4 grid gap-3 sm:grid-cols-3">
      <div className="space-y-2"><Label htmlFor="scrap-search">بحث</Label><Input id="scrap-search" value={term} onChange={(e) => setTerm(e.target.value)} placeholder="رمز الرول أو المادة" /></div>
      <div className="space-y-2"><Label htmlFor="scrap-from">من تاريخ</Label><Input id="scrap-from" type="date" value={from} onChange={(e) => setFrom(e.target.value)} /></div>
      <div className="space-y-2"><Label htmlFor="scrap-to">إلى تاريخ</Label><Input id="scrap-to" type="date" min={from || undefined} value={to} onChange={(e) => setTo(e.target.value)} /></div>
    </div>
    <p className="mb-4 border-b border-border pb-4 font-semibold">إجمالي الهالك: <span className="text-destructive">{filtered.reduce((sum, r) => sum + Number(r.scrap_weight), 0).toLocaleString("ar-EG")} كغ</span> · العمليات: {filtered.length}</p>
    {error ? <p role="alert" className="p-4 text-destructive">تعذر تحميل سجل الهالك، أعد المحاولة</p> : isLoading ? <p className="p-4 text-muted-foreground">جارٍ التحميل…</p> : !filtered.length ? <p className="p-4 text-muted-foreground">لا يوجد هالك في هذه الفترة</p> : <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
      {filtered.map((r) => <div key={r.id} className="panel space-y-2 p-4">
        <div className="flex flex-wrap justify-between gap-2"><span dir="ltr" className="font-mono font-bold text-primary">{r.qr_code}</span><span className="text-xs text-muted-foreground">{new Date(r.created_at).toLocaleString("ar-EG")}</span></div>
        <p className="font-semibold">{r.movement?.material ?? "رول"} <span dir="ltr" className="text-sm text-muted-foreground">{r.movement?.material_spec}</span></p>
        <p className="font-bold text-destructive">الهالك: {Number(r.scrap_weight).toLocaleString("ar-EG")} كغ</p>
        <p className="text-sm">المستخدم من الرول: {Number(r.consumed_weight ?? 0).toLocaleString("ar-EG")} كغ</p>
        <p className="break-words text-sm text-muted-foreground">{r.scrap_notes || "—"}</p>
        <p className="text-xs text-muted-foreground">المسجّل: {r.created_by_name ?? "—"}</p>
      </div>)}
    </div>}
  </AppShell>;
}