import { CustomerCoilLog } from "./CustomerCoilLog";
import { useState } from "react";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { Save, CheckCircle2, LogOut } from "lucide-react";
import { supabase } from "@/integrations/supabase/client";
import { useCurrentStaff, useWarehouses } from "@/lib/session";
import { customerStatus, customerOwners, type CustomerSheet } from "@/lib/customer-coils";
import type { Database } from "@/integrations/supabase/types";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { QrScanner } from "@/components/QrScanner";
import { QrTicket } from "@/components/QrTicket";

type Order = Database["public"]["Tables"]["customer_coil_orders"]["Row"];
const NEW = "__new__";
const empty = { owner: "", newOwner: "", thickness: "", width: "", weight: "", notes: "" };
const sel = "h-10 w-full rounded-md border border-input bg-secondary px-3 text-sm";
const when = (v: string | null) => (v ? new Date(v).toLocaleString("ar-EG") : "—");

export function CustomerCoils() {
  const { data: staff } = useCurrentStaff();
  const { data: warehouses = [] } = useWarehouses();
  const qc = useQueryClient();
  const [showHistory, setShowHistory] = useState(false);
  const [draft, setDraft] = useState(empty);
  const [warehouse, setWarehouse] = useState("");
  const [term, setTerm] = useState("");
  const [status, setStatus] = useState("all");
  const [selected, setSelected] = useState<string | null>(null);
  const [output, setOutput] = useState("");
  const [recipient, setRecipient] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const canWrite = staff?.role === "keeper" || staff?.role === "admin";
  const canVerify = staff?.role === "accountant" || staff?.role === "admin";
  const { data: rows = [], isLoading, error: readError } = useQuery({
    queryKey: ["customer-coils"],
    queryFn: async () => {
      const rows: Order[] = [];
      for (let from = 0; ; from += 500) {
        const { data, error } = await supabase.from("customer_coil_orders").select("*").order("created_at", { ascending: false }).order("id").range(from, from + 499);
        if (error) throw error;
        rows.push(...data);
        if (data.length < 500) return rows;
      }
    },
  });
  const owners = customerOwners(rows);
  const order = rows.find((r) => r.id === selected);
  const filtered = rows.filter((r) => (status === "all" || (status === "pending" ? !r.verified_at : r.status === status)) && (!warehouse || r.warehouse_id === warehouse) && [r.code, r.owner_name].some((v) => v.toLowerCase().includes(term.trim().toLowerCase())));
  async function action(kind: string, data: Record<string, unknown>) {
    setBusy(true); setError(null);
    try {
      const { data: id, error } = await supabase.rpc("customer_coil_action", { _action: kind, _data: data as Database["public"]["Tables"]["customer_coil_events"]["Row"]["details"] });
      if (error) throw error;
      await qc.invalidateQueries({ queryKey: ["customer-coils"] });
      await qc.invalidateQueries({ queryKey: ["customer-coil-events"] });
      setSelected(id);
      if (kind === "receive") setDraft(empty);
      setOutput(""); setRecipient("");
    } catch (e) { setError(e instanceof Error ? e.message : (e as { message?: string }).message || "تعذر الحفظ"); } finally { setBusy(false); }
  }
  const ownerName = draft.owner === NEW ? draft.newOwner.trim() : draft.owner;
  if (showHistory) return <div className="space-y-4"><Button size="sm" variant="secondary" onClick={() => setShowHistory(false)}>رجوع إلى الأمانات</Button><CustomerCoilLog /></div>;
  return <section className="space-y-5">
    <h2 className="text-lg font-bold">أمانات التفريد للغير · خارج مخزون الشركة</h2>
    <Button size="sm" variant="outline" onClick={() => setShowHistory(true)}>سجل درفلة الأمانات</Button>
    {canWrite ? <form className="space-y-3 border-b border-border pb-5" onSubmit={(e) => { e.preventDefault(); if (!ownerName) { setError("اختر صاحب الأمانة أو أضف اسماً جديداً"); return; } action("receive", { owner_name: ownerName, material: "رول", thickness: draft.thickness, width: draft.width, weight: draft.weight, notes: draft.notes, warehouse_id: staff?.role === "admin" ? warehouse : staff?.warehouse?.id }); }}>
      <h3 className="font-semibold">إدخال أمانة جديدة</h3>
      {staff?.role === "admin" ? <div className="space-y-1"><Label htmlFor="trust-warehouse">المستودع</Label><select required id="trust-warehouse" value={warehouse} onChange={(e) => setWarehouse(e.target.value)} className={sel}><option value="">اختر المستودع</option>{warehouses.filter((w) => w.active).map((w) => <option key={w.id} value={w.id}>{w.name}</option>)}</select></div> : null}
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
        <div className="space-y-1"><Label htmlFor="trust-owner">1. صاحب الأمانة</Label><select id="trust-owner" required value={draft.owner} onChange={(e) => setDraft({ ...draft, owner: e.target.value })} className={sel}><option value="">اختر صاحب الأمانة</option>{owners.map((o) => <option key={o} value={o}>{o}</option>)}<option value={NEW}>+ إضافة اسم جديد</option></select></div>
        {draft.owner === NEW ? <div className="space-y-1"><Label htmlFor="trust-new-owner">اسم صاحب الأمانة الجديد</Label><Input id="trust-new-owner" required maxLength={120} value={draft.newOwner} onChange={(e) => setDraft({ ...draft, newOwner: e.target.value })} /></div> : null}
      </div>
      {draft.owner && (draft.owner !== NEW || draft.newOwner.trim()) ? <>
        <div className="space-y-1"><Label htmlFor="trust-kind">2. النوع</Label><select id="trust-kind" className={sel} value="رول" disabled><option value="رول">رول</option></select></div>
        <div className="grid grid-cols-3 gap-3">
          <div className="min-w-0 space-y-1"><Label htmlFor="trust-thickness">3. السماكة (مم)</Label><Input id="trust-thickness" type="number" step="any" min="0.001" required value={draft.thickness} onChange={(e) => setDraft({ ...draft, thickness: e.target.value })} /></div>
          <div className="min-w-0 space-y-1"><Label htmlFor="trust-width">العرض (م)</Label><Input id="trust-width" type="number" step="any" min="0.001" required value={draft.width} onChange={(e) => setDraft({ ...draft, width: e.target.value })} /></div>
          <div className="min-w-0 space-y-1"><Label htmlFor="trust-weight">الوزن (كغ)</Label><Input id="trust-weight" type="number" step="any" min="0.001" required value={draft.weight} onChange={(e) => setDraft({ ...draft, weight: e.target.value })} /></div>
        </div>
        <div className="space-y-1"><Label htmlFor="trust-notes">ملاحظات (اختياري)</Label><Input id="trust-notes" maxLength={1000} value={draft.notes} onChange={(e) => setDraft({ ...draft, notes: e.target.value })} /></div>
        <Button disabled={busy || (!staff?.warehouse?.id && staff?.role !== "admin")} type="submit"><Save className="size-4" />حفظ الأمانة وإصدار QR</Button>
      </> : null}
    </form> : null}
    <div className="flex flex-wrap gap-2"><Input aria-label="بحث الأمانات" placeholder="رمز الأمانة أو صاحبها" className="min-w-40 flex-1" value={term} onChange={(e) => setTerm(e.target.value)} /><QrScanner onResult={(code) => { setTerm(code); const found = rows.find((r) => r.code === code); if (found) setSelected(found.id); }} /><select aria-label="حالة الأمانة" value={status} onChange={(e) => setStatus(e.target.value)} className="h-10 rounded-md border border-input bg-secondary px-3 text-sm"><option value="all">كل الحالات</option><option value="received">داخل المستودع</option><option value="delivered">تم الإخراج</option>{canVerify ? <option value="pending">بانتظار متابعة المحاسب</option> : null}</select>{!canWrite ? <select aria-label="مستودع الأمانة" value={warehouse} onChange={(e) => setWarehouse(e.target.value)} className="h-10 rounded-md border border-input bg-secondary px-3 text-sm"><option value="">كل المستودعات</option>{warehouses.map((w) => <option key={w.id} value={w.id}>{w.name}</option>)}</select> : null}</div>
    {error || readError ? <p role="alert" className="text-sm text-destructive">{error || readError?.message}</p> : null}
    <div className="divide-y divide-border">{isLoading ? <p>جارٍ التحميل…</p> : !filtered.length ? <p className="py-4 text-muted-foreground">لا توجد أمانات</p> : filtered.map((r) => <div key={r.id} className="grid grid-cols-[minmax(0,1fr)_auto] items-center gap-2 py-3"><div className="min-w-0"><strong dir="ltr" className="text-primary">{r.code}</strong> · {r.owner_name}<p className="text-sm text-muted-foreground">رول <bdi>{r.thickness}×{r.width}</bdi> · {r.weight} كغ · {customerStatus[r.status as keyof typeof customerStatus]} · {r.verified_at ? "مؤكدة ✓" : "غير مؤكدة"}</p></div><Button variant="secondary" onClick={() => { setSelected(r.id); setError(null); }}>التفاصيل</Button></div>)}</div>
    {order ? <div className="space-y-3 border-t border-border pt-5">
      <h3 className="font-bold">تفاصيل {order.code} · {order.owner_name}</h3>
      <p className="text-sm">{order.material} · <bdi>{order.thickness} مم × {order.width} م</bdi> · {order.weight} كغ</p>
      {order.notes ? <p className="break-words text-sm text-muted-foreground">{order.notes}</p> : null}
      <p className="text-xs text-muted-foreground">الدخول: {order.created_by_name} · {when(order.created_at)} · {warehouses.find((w) => w.id === order.warehouse_id)?.name}</p>
      {order.status !== "delivered" && canWrite ? <form className="space-y-2" onSubmit={(e) => { e.preventDefault(); action("release", { id: order.id, output_notes: output, recipient }); }}>
        <h4 className="font-semibold">إخراج الأمانة</h4>
        <Label htmlFor="trust-output">ماذا خرج منها (ملاحظة)</Label>
        <textarea id="trust-output" required maxLength={2000} rows={3} placeholder="مثال: 20 لوح 3 مم × 1.5 م × 6 م" value={output} onChange={(e) => setOutput(e.target.value)} className="w-full rounded-md border border-input bg-secondary p-3 text-sm" />
        <Input aria-label="اسم المستلم" placeholder="اسم المستلم (اختياري)" maxLength={120} value={recipient} onChange={(e) => setRecipient(e.target.value)} />
        <Button disabled={busy} type="submit"><LogOut className="size-4" />إخراج الأمانة</Button>
      </form> : null}
      {order.status === "delivered" ? <div className="rounded-md bg-secondary p-3 text-sm space-y-1">
        <p className="font-semibold">الخروج: {when(order.delivered_at)}{order.recipient ? ` · المستلم: ${order.recipient}` : ""}</p>
        {order.output_notes ? <p className="whitespace-pre-wrap break-words">{order.output_notes}</p> : null}
        {(order.sheets as unknown as CustomerSheet[]).map((s, i) => <p key={i}><bdi>{order.thickness}×{order.width}×{s.length}</bdi> · {s.weight} كغ · العدد {s.count || "—"}</p>)}
      </div> : null}
      {order.verified_at ? <p className="text-sm text-primary">أكد متابعة الأمانة المحاسب {order.verified_by_name} · {when(order.verified_at)}</p> : canVerify ? <Button disabled={busy} onClick={() => action("verify", { id: order.id })}><CheckCircle2 className="size-4" />تأكيد متابعة</Button> : <p className="text-sm text-muted-foreground">بانتظار متابعة المحاسب</p>}
      <div className="max-w-sm"><QrTicket code={order.code} title={order.status === "delivered" ? "إيصال إخراج أمانة" : "أمانة تفريد للغير — خارج المخزون"} lines={[{ label: "صاحب الأمانة", value: order.owner_name }, { label: "النوع", value: order.material }, { label: "المواصفة", value: `${order.thickness}×${order.width}` }, { label: "الوزن", value: `${order.weight} كغ` }, ...(order.output_notes ? [{ label: "الناتج", value: order.output_notes }] : []), ...(order.recipient ? [{ label: "المستلم", value: order.recipient }] : [])]} /></div>
    </div> : null}
  </section>;
}
