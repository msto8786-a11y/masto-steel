import { useEffect, useState } from "react";
import { createFileRoute, Link } from "@tanstack/react-router";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Loader2, Plus, Save, Search, Trash2 } from "lucide-react";
import { AppShell } from "@/components/AppShell";
import { AutoReturn } from "@/components/AutoReturn";
import { QrScanner } from "@/components/QrScanner";
import { QrTicket } from "@/components/QrTicket";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { supabase } from "@/integrations/supabase/client";
import { useCurrentStaff } from "@/lib/session";
import { emptyRollingRow, rollingTotals, validateRolling, type RollingRow } from "@/lib/rolling";

export const Route = createFileRoute("/_authenticated/rolling")({
  head: () => ({
    meta: [
      { title: "الدرفلة | ماستو ستيل" },
      { name: "description", content: "تسجيل عمليات الدرفلة وتفصيل الألواح المنتجة بالأبعاد والأعداد." },
      { property: "og:title", content: "الدرفلة | ماستو ستيل" },
      { property: "og:description", content: "مسح رمز QR وتفصيل الألواح المنتجة." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: RollingPage,
});

type Source = { id: string; qr_code: string; material: string; material_spec: string | null; available_weight: number; warehouse_id: string | null };
type Result = { job_id: string; remaining_weight: number; labels: { qr_code: string; material: string; material_spec: string | null; weight: number; item_count: number; stock_class: string }[] };
const fields = [{ key: "thickness_mm", label: "السماكة" }, { key: "width_cm", label: "العرض" }, { key: "length_cm", label: "الطول" }, { key: "sheet_count", label: "العدد" }, { key: "weight_kg", label: "وزن السطر كاملاً (كغ)" }] as const;
/** Coil spec format: "سماكة×عرض" e.g. 3×150 */
function coilDims(spec: string | null | undefined) {
  const m = (spec ?? "").match(/(\d+(?:\.\d+)?)\s*[×xX*]\s*(\d+(?:\.\d+)?)/);
  return m ? { thickness_mm: m[1], width_cm: m[2] } : null;
}
const kg = (n: number) => `${Number(n).toLocaleString("ar-EG", { maximumFractionDigits: 3 })} كغ`;

function RollingPage() {
  const { data: staff } = useCurrentStaff();
  const qc = useQueryClient();
  const [qr, setQr] = useState("");
  const [lookup, setLookup] = useState("");
  const [mode, setMode] = useState<"full" | "partial">("partial");
  const [consumed, setConsumed] = useState("");
  const [scrap, setScrap] = useState("0");
  const [notes, setNotes] = useState("");
  const [rows, setRows] = useState<RollingRow[]>([{ ...emptyRollingRow }]);
  const [error, setError] = useState<string | null>(null);
  const [result, setResult] = useState<Result | null>(null);
  const [request, setRequest] = useState<string | null>(null);
  const { data: source, isFetching, error: lookupError } = useQuery({
    queryKey: ["rolling-source", lookup], enabled: lookup.length > 0,
    queryFn: async () => {
      const { data, error } = await supabase.rpc("get_rolling_source", { p_qr: lookup });
      if (error) throw error;
      return data as unknown as Source | null;
    },
  });
  const dims = coilDims(source?.material_spec);
  const newRow = (): RollingRow => ({ ...emptyRollingRow, ...(dims ?? {}) });
  useEffect(() => { if (source) setRows([newRow()]); }, [source?.id]); // eslint-disable-line react-hooks/exhaustive-deps
  const available = Number(source?.available_weight ?? 0);
  const totals = rollingTotals(available, mode, consumed, scrap, rows);
  const validation = validateRolling(available, totals, rows);
  const save = useMutation({
    mutationFn: async () => {
      if (!source || !staff || !request) throw new Error("اختر رولاً موجوداً أولاً");
      if (validation) throw new Error(validation);
      const { data, error } = await supabase.rpc("commit_rolling", {
        p_source: source.id, p_mode: mode, p_consumed: totals.used, p_scrap: totals.waste,
        p_scrap_notes: notes, p_request: request,
        p_rows: rows.map((r) => Object.fromEntries(Object.entries(r).map(([k,v]) => [k, Number(v)]))),
      });
      if (error) throw error;
      return data as unknown as Result;
    },
    onSuccess: (data) => {
      setResult(data);
      for (const key of ["inventory", "rolling-log", "rolling-source", "scrap", "movements"]) qc.invalidateQueries({ queryKey: [key] });
    },
    onError: (e: Error) => setError(e.message),
  });
  function find(code: string) {
    setQr(code.trim().toUpperCase()); setLookup(code.trim().toUpperCase());
    setRequest(crypto.randomUUID()); setResult(null); setError(null);
  }
  return (
    <AppShell title="الدرفلة" subtitle={staff?.warehouse?.name ?? "تحويل الرول إلى ألواح"} backTo="/services">
      {result ? <div className="space-y-4">
        <div role="status" className="rounded-md border border-success/40 bg-success/10 p-4">
          <p className="font-bold">تم تحويل المخزون بنجاح</p>
          <p className="mt-2 text-sm">المتبقي على رمز {lookup}: {kg(result.remaining_weight)}</p>
        </div>
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">{result.labels.map((l) => <QrTicket key={l.qr_code} code={l.qr_code} title={l.stock_class === "scrap" ? "بطاقة هالك" : "بطاقة ألواح"} lines={[
          { label: "المادة", value: l.material }, { label: "المواصفة", value: l.material_spec ?? "—" },
          { label: "الوزن", value: kg(l.weight) }, { label: "العدد", value: String(l.item_count) },
        ]} />)}</div>
        <AutoReturn active={!!result} seconds={60} />
      </div> : <form onSubmit={(e) => { e.preventDefault(); setError(null); save.mutate(); }} className="space-y-5">
        <section className="space-y-3 border-b border-border pb-5">
          <Label htmlFor="qr">رمز QR للرول</Label>
          <div className="flex flex-wrap gap-2">
            <Input id="qr" value={qr} onChange={(e) => {setQr(e.target.value.toUpperCase()); setLookup("");}} placeholder="MST-1000" className="min-w-40 flex-1" disabled={save.isPending} />
            <Button type="button" variant="secondary" onClick={() => find(qr)} disabled={save.isPending || !qr.trim()} className="gap-2">{isFetching ? <Loader2 className="size-4 animate-spin"/> : <Search className="size-4"/>}بحث</Button>
            <QrScanner onResult={find} />
          </div>
          {lookupError ? <p role="alert" className="text-sm text-destructive">تعذر قراءة الرول، أعد المحاولة</p> : null}
          {lookup && !isFetching && !source ? <p role="alert" className="text-sm text-destructive">لا يوجد وارد صالح بهذا الرمز في مستودعك</p> : null}
          {source ? <div className="grid grid-cols-2 gap-3 bg-secondary/40 p-3 text-sm sm:grid-cols-3"><div><p className="text-muted-foreground">المادة</p><p className="font-bold">{source.material}</p></div><div><p className="text-muted-foreground">المواصفة</p><p>{source.material_spec ?? "—"}</p></div><div><p className="text-muted-foreground">رصيد الرول المتاح</p><p className="font-bold text-primary">{kg(available)}</p></div></div> : null}
        </section>
        <fieldset disabled={save.isPending} className="space-y-4">
          <div className="grid grid-cols-2 gap-2">{([['partial','درفلة جزئية'],['full','درفلة كاملة']] as const).map(([v,label]) => <Button key={v} type="button" variant={mode === v ? "default" : "secondary"} aria-pressed={mode===v} onClick={() => setMode(v)}>{label}</Button>)}</div>
          {mode === "partial" ? <div className="space-y-2"><Label htmlFor="consumed">وزن الرول المستخدم (كغ)</Label><Input id="consumed" type="number" min="0.001" step="0.001" max={available} value={consumed} onChange={(e) => setConsumed(e.target.value)} /></div> : null}
          <h2 className="text-lg font-bold">الألواح المنتجة</h2>
          <div className="space-y-3">{rows.map((row,idx) => <div key={idx} className="rounded-md border border-border p-3">
            <div className="mb-3 flex items-center justify-between"><h3 className="text-sm font-bold">ألواح — {idx+1}</h3><Button type="button" variant="ghost" size="icon" aria-label="حذف السطر" disabled={rows.length===1} onClick={() => setRows((rs) => rs.filter((_,i) => i!==idx))}><Trash2 className="size-4 text-destructive"/></Button></div>
            <div className="grid grid-cols-2 gap-3 sm:grid-cols-3 lg:grid-cols-5">{fields.map(({key,label}) => { const locked = !!dims && (key === "thickness_mm" || key === "width_cm"); return <div key={key} className="space-y-2"><Label htmlFor={`${key}-${idx}`}>{label}{locked ? <span className="ms-1 text-xs text-muted-foreground">(من الرول)</span> : null}</Label><Input id={`${key}-${idx}`} type="number" min={key==='sheet_count' ? 1 : 0.001} step={key==='sheet_count' ? 1 : 0.001} required value={row[key]} readOnly={locked} aria-readonly={locked} className={locked ? "bg-secondary/60 text-muted-foreground" : undefined} onChange={(e) => setRows((rs) => rs.map((r,i) => i===idx ? {...r,[key]:e.target.value} : r))} /></div>; })}</div>
          </div>)}</div>
          <Button type="button" variant="secondary" className="gap-2" disabled={rows.length>=100} onClick={() => setRows((rs) => [...rs,newRow()])}><Plus className="size-4"/>إضافة سطر</Button>
          <section className="space-y-3 border-y border-border py-4"><div className="flex items-center justify-between"><h2 className="text-lg font-bold">الهالك</h2><Link to="/scrap" className="text-sm text-primary underline">سجل الهالك</Link></div>
            <div className="grid gap-3 sm:grid-cols-2"><div className="space-y-2"><Label htmlFor="scrap">وزن الهالك (كغ)</Label><Input id="scrap" type="number" min="0" step="0.001" value={scrap} onChange={(e) => setScrap(e.target.value)} /></div><div className="space-y-2"><Label htmlFor="scrap-notes">ملاحظات الهالك</Label><Textarea id="scrap-notes" value={notes} onChange={(e) => setNotes(e.target.value)} maxLength={1000}/></div></div>
          </section>
          <dl className="grid grid-cols-2 gap-3 bg-secondary/40 p-4 sm:grid-cols-4">{[{label:'المستخدم',value:totals.used},{label:'الألواح',value:totals.output},{label:'الهالك',value:totals.waste},{label:'المتبقي من الرول',value:totals.remaining}].map((v) => <div key={v.label}><dt className="text-xs text-muted-foreground">{v.label}</dt><dd className="mt-1 font-bold">{kg(v.value)}</dd></div>)}</dl>
          {source && consumed && validation ? <p className="text-sm text-muted-foreground">{validation}</p> : null}
          {error ? <p role="alert" className="rounded-md border border-destructive/40 bg-destructive/10 p-3 text-sm">{error}</p> : null}
          <Button type="submit" className="w-full gap-2" disabled={save.isPending || isFetching || !source || !!validation || !staff?.services.includes("rolling")} >{save.isPending ? <Loader2 className="size-4 animate-spin"/> : <Save className="size-4"/>}حفظ الدرفلة وتحويل المخزون</Button>
        </fieldset>
      </form>}
    </AppShell>
  );
}
