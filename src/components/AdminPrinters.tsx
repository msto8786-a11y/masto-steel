import { useEffect, useState } from "react";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { Pencil, Plus, Printer, Save, Trash2, X } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { supabase } from "@/integrations/supabase/client";
import { useWarehouses } from "@/lib/session";

const sel = "h-10 w-full rounded-md border border-input bg-secondary px-3 text-sm";
type Conn = "wifi" | "bluetooth" | "usb";
type Paper = "A4" | "80mm" | "58mm";
type Purpose = "invoice" | "label" | "all";
type PrinterDraft = { id?: string; name: string; model: string; connection: Conn; address: string; paper: Paper; purpose: Purpose; is_default: boolean; active: boolean; notes: string };
const blank: PrinterDraft = { name: "", model: "", connection: "wifi", address: "", paper: "A4", purpose: "invoice", is_default: false, active: true, notes: "" };
const CONN: Record<Conn, string> = { wifi: "Wi‑Fi / شبكة", bluetooth: "بلوتوث", usb: "USB" };
const PURPOSE: Record<Purpose, string> = { invoice: "الفواتير", label: "بطاقات QR", all: "الكل" };

/** طابعات كل مستودع وتذييل فاتورته — تحكم كامل للإدارة فقط. */
export function PrintersManager() {
  const qc = useQueryClient();
  const { data: warehouses = [] } = useWarehouses();
  const [wh, setWh] = useState("");
  const [draft, setDraft] = useState<PrinterDraft | null>(null);
  const [footer, setFooter] = useState({ invoice_address: "", invoice_phones: "", invoice_footer_note: "" });
  useEffect(() => { if (!wh && warehouses[0]) setWh(warehouses[0].id); }, [warehouses, wh]);

  const { data: printers = [], isLoading } = useQuery({
    queryKey: ["printers", wh], enabled: !!wh,
    queryFn: async () => {
      const { data, error } = await supabase.from("warehouse_printers").select("*").eq("warehouse_id", wh).order("created_at", { ascending: false });
      if (error) throw error;
      return data;
    },
  });
  const { data: whFooter } = useQuery({
    queryKey: ["invoice-footer", wh], enabled: !!wh,
    queryFn: async () => {
      const { data, error } = await supabase.from("warehouses").select("name, invoice_address, invoice_phones, invoice_footer_note").eq("id", wh).maybeSingle();
      if (error) throw error;
      return data;
    },
  });
  useEffect(() => { if (whFooter) setFooter({ invoice_address: whFooter.invoice_address, invoice_phones: whFooter.invoice_phones, invoice_footer_note: whFooter.invoice_footer_note }); }, [whFooter]);

  async function saveFooter() {
    const { error } = await supabase.from("warehouses").update(footer).eq("id", wh);
    if (error) { toast.error("تعذر حفظ التذييل"); return; }
    qc.invalidateQueries({ queryKey: ["invoice-footer", wh] });
    toast.success("حُفظ تذييل الفاتورة لهذا المستودع");
  }
  async function savePrinter() {
    if (!draft || !draft.name.trim()) { toast.error("أدخل اسم الطابعة"); return; }
    const { id, ...fields } = draft;
    const row = { ...fields, name: fields.name.trim(), warehouse_id: wh };
    if (row.is_default) await supabase.from("warehouse_printers").update({ is_default: false }).eq("warehouse_id", wh).eq("purpose", row.purpose);
    const { error } = id ? await supabase.from("warehouse_printers").update(row).eq("id", id) : await supabase.from("warehouse_printers").insert(row);
    if (error) { toast.error("تعذر حفظ الطابعة"); return; }
    setDraft(null);
    qc.invalidateQueries({ queryKey: ["printers", wh] });
    toast.success("حُفظت الطابعة");
  }
  async function remove(id: string) {
    if (!confirm("حذف هذه الطابعة من المستودع؟")) return;
    const { error } = await supabase.from("warehouse_printers").delete().eq("id", id);
    if (error) { toast.error("تعذر الحذف"); return; }
    qc.invalidateQueries({ queryKey: ["printers", wh] });
  }
  async function toggle(id: string, active: boolean) {
    const { error } = await supabase.from("warehouse_printers").update({ active }).eq("id", id);
    if (error) { toast.error("تعذر التحديث"); return; }
    qc.invalidateQueries({ queryKey: ["printers", wh] });
  }

  return (
    <div className="space-y-4">
      <div className="panel space-y-2 p-4">
        <Label htmlFor="printer-wh">المستودع</Label>
        <select id="printer-wh" className={sel} value={wh} onChange={(e) => { setWh(e.target.value); setDraft(null); }}>
          {warehouses.map((w) => <option key={w.id} value={w.id}>{w.name}</option>)}
        </select>
      </div>

      <section className="panel space-y-3 p-4">
        <div className="flex items-center justify-between gap-2">
          <h3 className="flex items-center gap-2 text-lg font-bold"><Printer className="size-5 text-primary" /> طابعات المستودع</h3>
          <Button size="sm" className="gap-1.5" onClick={() => setDraft({ ...blank })}><Plus className="size-4" /> إضافة طابعة</Button>
        </div>
        {draft ? (
          <div className="animate-in fade-in slide-in-from-top-2 grid gap-3 rounded-lg border border-primary/40 bg-secondary/40 p-3 sm:grid-cols-2">
            <div className="space-y-1.5"><Label htmlFor="p-name">اسم الطابعة</Label><Input id="p-name" value={draft.name} maxLength={80} onChange={(e) => setDraft({ ...draft, name: e.target.value })} placeholder="طابعة الفواتير — المكتب" /></div>
            <div className="space-y-1.5"><Label htmlFor="p-model">الموديل</Label><Input id="p-model" value={draft.model} maxLength={80} onChange={(e) => setDraft({ ...draft, model: e.target.value })} placeholder="HP LaserJet M111w" /></div>
            <div className="space-y-1.5"><Label htmlFor="p-conn">طريقة الاتصال</Label><select id="p-conn" className={sel} value={draft.connection} onChange={(e) => setDraft({ ...draft, connection: e.target.value as Conn })}>{(Object.keys(CONN) as Conn[]).map((k) => <option key={k} value={k}>{CONN[k]}</option>)}</select></div>
            <div className="space-y-1.5"><Label htmlFor="p-addr">العنوان (IP أو اسم الجهاز)</Label><Input id="p-addr" dir="ltr" value={draft.address} maxLength={120} onChange={(e) => setDraft({ ...draft, address: e.target.value })} placeholder="192.168.1.50" /></div>
            <div className="space-y-1.5"><Label htmlFor="p-paper">مقاس الورق</Label><select id="p-paper" className={sel} value={draft.paper} onChange={(e) => setDraft({ ...draft, paper: e.target.value as Paper })}><option value="A4">A4</option><option value="80mm">حراري 80mm</option><option value="58mm">حراري 58mm</option></select></div>
            <div className="space-y-1.5"><Label htmlFor="p-purpose">الاستخدام</Label><select id="p-purpose" className={sel} value={draft.purpose} onChange={(e) => setDraft({ ...draft, purpose: e.target.value as Purpose })}>{(Object.keys(PURPOSE) as Purpose[]).map((k) => <option key={k} value={k}>{PURPOSE[k]}</option>)}</select></div>
            <div className="space-y-1.5 sm:col-span-2"><Label htmlFor="p-notes">ملاحظات الإعداد</Label><Textarea id="p-notes" rows={2} value={draft.notes} maxLength={500} onChange={(e) => setDraft({ ...draft, notes: e.target.value })} placeholder="مثلاً: مضافة على هاتف أمين المستودع عبر Mopria" /></div>
            <label className="flex items-center gap-2 text-sm"><input type="checkbox" className="size-4 accent-primary" checked={draft.is_default} onChange={(e) => setDraft({ ...draft, is_default: e.target.checked })} /> الطابعة الافتراضية</label>
            <label className="flex items-center gap-2 text-sm"><input type="checkbox" className="size-4 accent-primary" checked={draft.active} onChange={(e) => setDraft({ ...draft, active: e.target.checked })} /> فعّالة</label>
            <div className="flex gap-2 sm:col-span-2"><Button className="flex-1 gap-1.5" onClick={savePrinter}><Save className="size-4" /> حفظ</Button><Button variant="secondary" className="gap-1.5" onClick={() => setDraft(null)}><X className="size-4" /> إلغاء</Button></div>
          </div>
        ) : null}
        {isLoading ? <p className="text-muted-foreground">جارٍ التحميل…</p> : !printers.length ? <p className="text-sm text-muted-foreground">لا توجد طابعات لهذا المستودع بعد.</p> : (
          <ul className="grid gap-2 md:grid-cols-2">{printers.map((p) => (
            <li key={p.id} className={`rounded-lg border p-3 transition-colors ${p.active ? "border-border" : "border-dashed border-border opacity-60"}`}>
              <div className="grid grid-cols-[minmax(0,1fr)_auto] items-start gap-2">
                <div className="min-w-0">
                  <p className="truncate font-bold">{p.name}{p.is_default ? <span className="ms-2 rounded bg-primary px-1.5 py-0.5 text-[10px] text-primary-foreground">افتراضية</span> : null}</p>
                  <p className="text-xs text-muted-foreground">{p.model || "—"} · {CONN[p.connection as Conn]} · {p.paper} · {PURPOSE[p.purpose as Purpose]}</p>
                  {p.address ? <p dir="ltr" className="text-start font-mono text-xs">{p.address}</p> : null}
                  {p.notes ? <p className="mt-1 break-words text-xs text-muted-foreground">{p.notes}</p> : null}
                </div>
                <div className="flex shrink-0 gap-1">
                  <Button size="icon" variant="ghost" aria-label={`تعديل ${p.name}`} onClick={() => setDraft({ id: p.id, name: p.name, model: p.model, connection: p.connection as Conn, address: p.address, paper: p.paper as Paper, purpose: p.purpose as Purpose, is_default: p.is_default, active: p.active, notes: p.notes })}><Pencil className="size-4" /></Button>
                  <Button size="icon" variant="ghost" aria-label={`حذف ${p.name}`} onClick={() => remove(p.id)}><Trash2 className="size-4 text-destructive" /></Button>
                </div>
              </div>
              <label className="mt-2 flex items-center gap-2 text-xs"><input type="checkbox" className="size-4 accent-primary" checked={p.active} onChange={(e) => toggle(p.id, e.target.checked)} /> فعّالة</label>
            </li>
          ))}</ul>
        )}
      </section>

      <section className="panel space-y-3 p-4">
        <h3 className="text-lg font-bold">تذييل فاتورة {whFooter?.name ?? "المستودع"}</h3>
        <p className="text-xs text-muted-foreground">يظهر أسفل كل فاتورة تصدر من هذا المستودع. اتركه فارغاً لاستخدام بيانات الشركة العامة.</p>
        <div className="space-y-1.5"><Label htmlFor="f-addr">العنوان</Label><Input id="f-addr" value={footer.invoice_address} maxLength={200} onChange={(e) => setFooter({ ...footer, invoice_address: e.target.value })} /></div>
        <div className="space-y-1.5"><Label htmlFor="f-phones">أرقام الهاتف (افصل بينها بفاصلة)</Label><Input id="f-phones" dir="ltr" value={footer.invoice_phones} maxLength={200} onChange={(e) => setFooter({ ...footer, invoice_phones: e.target.value })} placeholder="+963 9xx xxx xxx, +963 9xx xxx xxx" /></div>
        <div className="space-y-1.5"><Label htmlFor="f-note">ملاحظة إضافية</Label><Input id="f-note" value={footer.invoice_footer_note} maxLength={200} onChange={(e) => setFooter({ ...footer, invoice_footer_note: e.target.value })} /></div>
        <Button className="gap-1.5" onClick={saveFooter}><Save className="size-4" /> حفظ التذييل</Button>
      </section>
    </div>
  );
}
