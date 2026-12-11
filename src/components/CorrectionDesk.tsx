import { useState } from "react";
import { useQuery, useMutation, useQueryClient } from "@tanstack/react-query";
import { supabase } from "@/integrations/supabase/client";
import { useWarehouses } from "@/lib/session";
import { CORRECTION_TABLES, CORRECTION_FIELDS, CORRECTION_LABELS, correctionPatch, type CorrectionTable } from "@/lib/corrections";
import type { Database } from "@/integrations/supabase/types";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
type Row = Record<string, unknown> & { id: string };
export function CorrectionDesk() {
  const [table, setTable] = useState<CorrectionTable>("movements");
  const [warehouse, setWarehouse] = useState("");
  const [term, setTerm] = useState("");
  const [selected, setSelected] = useState<Row | null>(null);
  const [draft, setDraft] = useState<Record<string, string>>({});
  const [reason, setReason] = useState("");
  const [history, setHistory] = useState(false);
  const qc = useQueryClient();
  const { data: warehouses = [] } = useWarehouses();
  const { data: rows = [], isLoading, error } = useQuery({ queryKey: ["corrections", table, warehouse, term], queryFn: async () => {
    const rows: Row[] = [];
    for (let from = 0; ; from += 500) {
      const q = warehouse && (table === "movements" || table === "invoices" || table === "customer_coil_orders")
        ? supabase.from(table).select("*").eq("warehouse_id", warehouse).order("created_at", { ascending: false }).order("id").range(from, from + 499)
        : supabase.from(table).select("*").order("created_at", { ascending: false }).order("id").range(from, from + 499);
      const { data, error } = await q;
      if (error) throw error;
      rows.push(...data as Row[]);
      if (data.length < 500) break;
    }
    const search = term.trim().toLowerCase();
    return rows.filter(r => (!search || Object.values(r).some(v => String(v ?? "").toLowerCase().includes(search))) && (table !== "movements" || (!r["rolling_job_id"] && r["stock_class"] !== "scrap")));
  } });
  const { data: audits = [] } = useQuery({ queryKey: ["correction-audit"], enabled: history, queryFn: async () => {
    const { data, error } = await supabase.from("audit_logs").select("*").order("created_at", { ascending: false }).limit(200);
    if (error) throw error; return data;
  } });
  const save = useMutation({ mutationFn: async () => {
    if (!selected) throw new Error("اختر سجلاً");
    const patch = correctionPatch(table, draft);
    if (!Object.keys(patch).length) throw new Error("غيّر حقلاً واحداً على الأقل");
    const { error } = await supabase.rpc("correct_record", { p_table: table, p_id: selected.id, p_patch: patch, p_expected: selected as Database["public"]["Functions"]["correct_record"]["Args"]["p_expected"], p_reason: reason });
    if (error) throw error;
  }, onSuccess: async () => { setSelected(null); setDraft({}); setReason(""); await qc.invalidateQueries(); } });
  function open(row: Row) { setSelected(row); setDraft({}); setReason(""); save.reset(); }
  return <section className="space-y-4">
    <p className="text-sm text-muted-foreground">صحح سجلات أي مستودع مع سبب واضح. لا تُحذف الحركات، ولا تُعدل تحويلات الدرفلة المثبتة منفردة.</p>
    <div className="grid grid-cols-2 gap-2 sm:grid-cols-3 lg:grid-cols-7">{CORRECTION_TABLES.map(t => <Button key={t} variant={!history && table === t ? "default" : "secondary"} onClick={() => { setTable(t); setHistory(false); setSelected(null); save.reset(); }}>{CORRECTION_LABELS[t]}</Button>)}<Button variant={history ? "default" : "secondary"} onClick={() => { setHistory(true); setSelected(null); }}>سجل التصحيحات</Button></div>
    {history ? <div className="space-y-3">{audits.map(a => <details key={a.id} className="panel p-4"><summary className="cursor-pointer text-sm">{a.actor_name} · {a.action} · {new Date(a.created_at).toLocaleString("ar-EG")}</summary><p className="mt-2 text-xs">{CORRECTION_LABELS[a.table_name as CorrectionTable] ?? a.table_name} · {a.record_id}</p><div className="grid gap-3 pt-3 sm:grid-cols-2"><div><h3 className="font-bold">قبل التصحيح</h3><pre dir="ltr" className="overflow-auto text-xs">{JSON.stringify(a.old_data, null, 2)}</pre></div><div><h3 className="font-bold">بعد التصحيح</h3><pre dir="ltr" className="overflow-auto text-xs">{JSON.stringify(a.new_data, null, 2)}</pre></div></div></details>)}{!audits.length ? <p>لا توجد تصحيحات مسجلة</p> : null}</div> : <>
      <div className="grid gap-3 sm:grid-cols-2"><Input aria-label="بحث سجلات التصحيح" placeholder="الرمز أو الاسم أو المواصفة" value={term} onChange={e => setTerm(e.target.value)} />{["movements", "invoices", "customer_coil_orders"].includes(table) ? <select aria-label="مستودع التصحيح" className="h-10 rounded-md border border-input bg-secondary px-3" value={warehouse} onChange={e => setWarehouse(e.target.value)}><option value="">كل المستودعات</option>{warehouses.map(w => <option key={w.id} value={w.id}>{w.name}</option>)}</select> : null}</div>
      {error ? <p role="alert" className="text-destructive">{error.message}</p> : null}
      {selected ? <form className="panel space-y-4 p-4" onSubmit={e => { e.preventDefault(); save.mutate(); }}><h2 className="font-bold">تصحيح {String(selected["qr_code"] ?? selected["code"] ?? selected["invoice_number"] ?? selected["name"] ?? "السجل")}</h2><div className="grid gap-3 sm:grid-cols-2">{CORRECTION_FIELDS[table].map(([key, label, type]) => <div key={key} className="space-y-1"><Label htmlFor={`correct-${key}`}>{label}</Label><Input id={`correct-${key}`} type={type} step={type === "number" ? "any" : undefined} value={draft[key] ?? String(selected[key] ?? "")} onChange={e => setDraft({ ...draft, [key]: e.target.value })} /></div>)}</div><div className="space-y-1"><Label htmlFor="correct-reason">سبب التصحيح</Label><Input id="correct-reason" required minLength={3} maxLength={500} value={reason} onChange={e => setReason(e.target.value)} /></div>{save.error ? <p role="alert" className="text-destructive">{save.error.message}</p> : null}<div className="flex gap-2"><Button disabled={save.isPending} type="submit">حفظ التصحيح</Button><Button disabled={save.isPending} type="button" variant="secondary" onClick={() => setSelected(null)}>إلغاء</Button></div></form> : null}
      {isLoading ? <p>جارٍ تحميل السجلات…</p> : <div className="divide-y divide-border">{rows.map(row => <div key={row.id} className="grid grid-cols-[minmax(0,1fr)_auto] items-center gap-3 py-3"><div className="min-w-0 break-words text-sm"><strong>{String(row["qr_code"] ?? row["code"] ?? row["invoice_number"] ?? row["name"] ?? row["material"] ?? "السجل")}</strong><p className="text-muted-foreground">{[row["owner_name"], row["customer_name"], row["material"], row["material_spec"], row["weight"] != null ? `${row["weight"]} كغ` : null, warehouses.find(w => w.id === row["warehouse_id"])?.name].filter(Boolean).join(" · ")}</p></div><Button variant="secondary" onClick={() => open(row)}>تصحيح</Button></div>)}{!rows.length ? <p className="py-4">لا توجد سجلات</p> : null}</div>}
    </>}
  </section>;
}
