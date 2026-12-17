import { todayInput } from "@/lib/date-range";
import { useMemo, useRef, useState } from "react";
import { createFileRoute, useNavigate } from "@tanstack/react-router";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useServerFn } from "@tanstack/react-start";
import { Check, Download, Loader2, ReceiptText, X } from "lucide-react";
import { toast } from "sonner";
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { canInvoice, selectionWeight, sharedCustomer } from "@/lib/export-invoice";
import { notifyInvoice } from "@/lib/telegram.functions";
import { useCurrentStaff } from "@/lib/session";
import { AppShell } from "@/components/AppShell";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { supabase } from "@/integrations/supabase/client";
import { MovementDetails } from "@/components/MovementDetails";
import { displaySpec } from "@/lib/catalog";
import { isOperationalMovement } from "@/lib/movement-log";

export const Route = createFileRoute("/_authenticated/ledger")({
  head: () => ({
    meta: [
      { title: "سجل الحركات | مسطو ستيل" },
      { name: "description", content: "تقرير تفاعلي بالواردات والصادرات مع تصفية بالتاريخ والنوع والبحث." },
      { property: "og:title", content: "سجل الحركات | مسطو ستيل" },
      { property: "og:description", content: "جدول شامل للواردات والصادرات مع تصفية وبحث." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: Ledger,
});

type Preset = "today" | "yesterday" | "month" | "custom";

export type LedgerRow = {
  id: string;
  created_at: string;
  type: string;
  material: string;
  weight: number | null;
  ownership: string;
  party: string;
  ref: string;
  invoice: string | null;
};

function rangeFor(preset: Preset, from: string, to: string) {
  const start = new Date();
  const end = new Date();
  if (preset === "today") {
    start.setHours(0, 0, 0, 0);
  } else if (preset === "yesterday") {
    start.setDate(start.getDate() - 1);
    start.setHours(0, 0, 0, 0);
    end.setDate(end.getDate() - 1);
    end.setHours(23, 59, 59, 999);
  } else if (preset === "month") {
    start.setDate(start.getDate() - 30);
  } else {
    return {
      start: from ? new Date(from).toISOString() : new Date(0).toISOString(),
      end: to ? new Date(`${to}T23:59:59`).toISOString() : new Date().toISOString(),
    };
  }
  return { start: start.toISOString(), end: end.toISOString() };
}

function Ledger() {
  const [selected, setSelected] = useState<string | null>(null);
  const preset: Preset = "custom";
  const [from, setFrom] = useState(todayInput());
  const [to, setTo] = useState("");
  const term = "";
  const [kind, setKind] = useState("all");
  const { data: staff } = useCurrentStaff();
  const canBuildInvoice = staff?.role === "keeper";
  const navigate = useNavigate();
  const queryClient = useQueryClient();
  const notify = useServerFn(notifyInvoice);
  const [picked, setPicked] = useState<string[]>([]);
  const [formOpen, setFormOpen] = useState(false);
  const [customer, setCustomer] = useState("");
  const [vehicle, setVehicle] = useState("");
  const [driver, setDriver] = useState("");
  const pressTimer = useRef<number | null>(null);
  const longPressed = useRef(false);

  const { start, end } = useMemo(() => rangeFor(preset, from, to), [preset, from, to]);

  const { data: rows = [], isLoading } = useQuery({
    queryKey: ["ledger", start, end],
    queryFn: async (): Promise<LedgerRow[]> => {
      const movements = await supabase
        .from("movements")
        .select("id, created_at, kind, material, material_spec, weight, ownership, party_name, qr_code, invoice_number, rolling_job_id, stock_class")
        .is("rolling_job_id", null)
        .neq("stock_class", "scrap")
        .gte("created_at", start)
        .lte("created_at", end)
        .order("created_at", { ascending: false });
      if (movements.error) throw movements.error;

      const a: LedgerRow[] = (movements.data ?? []).filter(isOperationalMovement).map((m) => ({
        id: m.id,
        created_at: m.created_at,
        type: m.kind === "import" ? "وارد" : "صادر",
        material: [m.material, displaySpec(m.material, m.material_spec)].filter(Boolean).join(" · "),
        weight: m.weight === null ? null : Number(m.weight),
        ownership: "ضمن الملاك",
        party: m.party_name ?? "—",
        ref: m.qr_code,
        invoice: m.invoice_number,
      }));
      return a;
    },
  });

  const filtered = rows.filter((r) => {
    const matchKind = kind === "all" || r.type === kind;
    const t = term.trim();
    const matchTerm =
      !t ||
      [r.material, r.party, r.ref, r.type].some((v) => v.toLowerCase().includes(t.toLowerCase()));
    return matchKind && matchTerm;
  });

  const totals = filtered.reduce(
    (acc, r) => {
      if (r.type === "وارد") acc.imports += r.weight ?? 0;
      if (r.type === "صادر") acc.exports += r.weight ?? 0;
      return acc;
    },
    { imports: 0, exports: 0 },
  );

  const pickedRows = rows.filter((r) => picked.includes(r.id));
  const selecting = picked.length > 0;

  function toggle(r: LedgerRow) {
    if (!canInvoice(r)) {
      toast.warning(r.invoice ? `هذه الحركة لها فاتورة ${r.invoice}` : "يمكن تحديد حركات الصادر فقط");
      return;
    }
    setPicked((ids) => (ids.includes(r.id) ? ids.filter((id) => id !== r.id) : [...ids, r.id]));
  }

  function stopPress() {
    if (pressTimer.current !== null) window.clearTimeout(pressTimer.current);
    pressTimer.current = null;
  }

  /** Long press starts multi-select; a normal tap opens details or toggles while selecting. */
  function press(r: LedgerRow) {
    if (!canBuildInvoice) return {};
    return {
      onPointerDown: () => {
        longPressed.current = false;
        stopPress();
        pressTimer.current = window.setTimeout(() => {
          longPressed.current = true;
          toggle(r);
        }, 500);
      },
      onPointerUp: stopPress,
      onPointerLeave: stopPress,
      onPointerCancel: stopPress,
      onContextMenu: (e: React.MouseEvent) => e.preventDefault(),
    };
  }

  function tap(r: LedgerRow) {
    if (longPressed.current) {
      longPressed.current = false;
      return;
    }
    if (selecting) toggle(r);
    else setSelected(r.id);
  }

  const build = useMutation({
    mutationFn: async () => {
      if (!customer.trim()) throw new Error("أدخل اسم العميل");
      const args: { p_ids: string[]; p_customer: string; p_driver?: string; p_vehicle?: string } = { p_ids: picked, p_customer: customer.trim() };
      if (driver.trim()) args.p_driver = driver.trim();
      if (vehicle.trim()) args.p_vehicle = vehicle.trim();
      const { data, error } = await supabase.rpc("invoice_from_exports", args);
      if (error) throw new Error(error.message);
      return data;
    },
    onSuccess: async (invoiceId) => {
      notify({ data: { invoiceId } })
        .then((r) => (r.sent ? toast.success("أُرسلت الفاتورة للبوت للتسعير") : toast.warning("لم تُرسل للبوت (البوت غير مربوط)")))
        .catch(() => toast.warning("تعذر الإرسال للبوت"));
      setPicked([]);
      setFormOpen(false);
      await queryClient.invalidateQueries({ queryKey: ["ledger"] });
      await navigate({ to: "/invoice", search: { show: invoiceId } });
    },
    onError: (e: Error) => toast.error(e.message),
  });

  function openForm() {
    setCustomer(sharedCustomer(pickedRows));
    setVehicle("");
    setDriver("");
    setFormOpen(true);
  }

  function exportCsv() {
    const header = ["التاريخ والوقت", "النوع", "المادة", "الوزن", "الملكية", "السائق/العميل", "الرمز"];
    const lines = filtered.map((r) =>
      [new Date(r.created_at).toLocaleString("en-GB"), r.type, r.material, r.weight ?? "", r.ownership, r.party, r.ref]
        .map((v) => `"${String(v).replace(/"/g, '""')}"`)
        .join(","),
    );
    const csv = `\uFEFF${[header.join(","), ...lines].join("\n")}`;
    const url = URL.createObjectURL(new Blob([csv], { type: "text/csv;charset=utf-8" }));
    const link = document.createElement("a");
    link.href = url;
    link.download = `masto-ledger-${Date.now()}.csv`;
    link.click();
    URL.revokeObjectURL(url);
  }

  return (
    <AppShell title="سجل الحركات" subtitle="تقرير تفاعلي قابل للتصفية" backTo="/dashboard">
      {selecting ? (
        <div className="no-print fixed inset-x-0 top-0 z-40 border-b border-primary bg-card px-3 py-3 shadow-lg">
          <div className="mx-auto grid max-w-5xl grid-cols-[auto_minmax(0,1fr)_auto] items-center gap-3">
            <Button variant="ghost" size="icon" aria-label="إلغاء التحديد" onClick={() => setPicked([])}>
              <X className="size-5" />
            </Button>
            <p className="min-w-0 truncate text-sm font-bold">
              {picked.length} محددة · {selectionWeight(pickedRows).toLocaleString("en-GB")} كغ
            </p>
            <Button className="gap-1.5" onClick={openForm}>
              <ReceiptText className="size-4" />
              إنشاء فاتورة
            </Button>
          </div>
        </div>
      ) : null}
      <div className="panel mb-4 space-y-3 p-4">

        {(
          <div className="grid gap-3 sm:grid-cols-2">
            <div className="space-y-1.5">
              <Label htmlFor="from">من</Label>
              <Input id="from" type="date" value={from} onChange={(e) => setFrom(e.target.value)} />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="to">إلى</Label>
              <Input id="to" type="date" value={to} onChange={(e) => setTo(e.target.value)} />
            </div>
          </div>
        )}

        <div className="grid gap-3 sm:grid-cols-[180px_auto]">
          <select
            value={kind}
            onChange={(e) => setKind(e.target.value)}
            className="h-10 rounded-md border border-input bg-secondary px-3 text-sm outline-none focus-visible:ring-2 focus-visible:ring-ring"
          >
            <option value="all">كل الأنواع</option>
            <option value="وارد">وارد</option>
            <option value="صادر">صادر</option>
          </select>
          <Button variant="secondary" className="gap-1.5" onClick={exportCsv}>
            <Download className="size-4" />
            تصدير Excel
          </Button>
        </div>

        <div className="flex flex-wrap gap-4 text-sm">
          <span className="text-muted-foreground">
            السجلات: <strong className="text-foreground">{filtered.length}</strong>
          </span>
          <span className="text-muted-foreground">
            وزن الواردات: <strong className="text-primary">{totals.imports.toLocaleString("en-GB")} كغ</strong>
          </span>
          <span className="text-muted-foreground">
            وزن الصادرات: <strong className="text-accent">{totals.exports.toLocaleString("en-GB")} كغ</strong>
          </span>
        </div>
        {canBuildInvoice ? (
          <p className="text-xs text-muted-foreground">اضغط مطولاً على بطاقة صادر لتحديدها، ثم حدد غيرها واضغط «إنشاء فاتورة» بالأعلى.</p>
        ) : null}
      </div>

      <div className="space-y-2 md:hidden">
        {isLoading ? <p className="panel p-6 text-center text-sm text-muted-foreground">جارٍ التحميل…</p>
          : filtered.length === 0 ? <p className="panel p-6 text-center text-sm text-muted-foreground">لا توجد حركات في هذه الفترة</p>
          : filtered.map((r) => (
            <button type="button" key={`m-${r.type}-${r.id}`} {...press(r)} onClick={() => tap(r)} aria-pressed={picked.includes(r.id)} aria-label={`تفاصيل الحركة ${r.ref}`} className={`panel w-full select-none space-y-1 p-3 text-start text-sm ${picked.includes(r.id) ? "border-primary bg-primary/10 ring-2 ring-primary" : ""}`}>
              <div className="flex items-center justify-between gap-2">
                <span className="flex items-center gap-1.5">
                  {picked.includes(r.id) ? <span className="grid size-5 place-items-center rounded-full bg-primary text-primary-foreground"><Check className="size-3.5" /></span> : null}
                  <span className="rounded bg-secondary px-2 py-0.5 text-xs font-bold text-primary">{r.type}</span>
                  {r.invoice ? <span dir="ltr" className="rounded bg-accent/20 px-2 py-0.5 text-xs font-bold text-accent">{r.invoice}</span> : null}
                </span>
                <span className="font-mono text-xs text-primary">{r.ref}</span>
              </div>
              <div className="font-semibold">{r.material}</div>
              <div className="flex justify-between text-xs text-muted-foreground">
                <span>{r.weight === null ? "—" : `${r.weight.toLocaleString("en-GB")} كغ`} · {r.ownership}</span>
                <span>{r.party}</span>
              </div>
              <div className="text-xs text-muted-foreground">{new Date(r.created_at).toLocaleString("en-GB")}</div>
            </button>
          ))}
      </div>
      <div className="panel hidden overflow-x-auto md:block">
        <table className="w-full min-w-[820px] text-sm">
          <thead className="bg-secondary/60 text-xs text-muted-foreground">
            <tr>
              <th className="p-3 text-start">التاريخ والوقت</th>
              <th className="p-3 text-start">النوع</th>
              <th className="p-3 text-start">المادة</th>
              <th className="p-3 text-start">الوزن (كغ)</th>
              <th className="p-3 text-start">الملكية</th>
              <th className="p-3 text-start">السائق / العميل</th>
              <th className="p-3 text-start">رقم QR / الفاتورة</th>
            </tr>
          </thead>
          <tbody>
            {isLoading ? (
              <tr>
                <td colSpan={7} className="p-8 text-center text-muted-foreground">
                  جارٍ التحميل…
                </td>
              </tr>
            ) : filtered.length === 0 ? (
              <tr>
                <td colSpan={7} className="p-8 text-center text-muted-foreground">
                  لا توجد حركات في هذه الفترة
                </td>
              </tr>
            ) : (
              filtered.map((r) => (
                <tr key={`${r.type}-${r.id}`} {...press(r)} onClick={() => tap(r)} aria-selected={picked.includes(r.id)} className={`cursor-pointer select-none border-t border-border/60 hover:bg-secondary/40 ${picked.includes(r.id) ? "bg-primary/15" : ""}`}>
                  <td className="whitespace-nowrap p-3 text-xs text-muted-foreground">
                    {new Date(r.created_at).toLocaleString("en-GB")}
                  </td>
                  <td className="p-3">
                    <span
                      className={`rounded px-2 py-0.5 text-xs font-bold ${
                        r.type === "وارد"
                          ? "bg-primary/20 text-primary"
                          : r.type === "صادر"
                            ? "bg-accent/20 text-accent"
                            : "bg-secondary text-muted-foreground"
                      }`}
                    >
                      {r.type}
                    </span>
                  </td>
                  <td className="p-3">{r.material}</td>
                  <td className="p-3 font-semibold">{r.weight === null ? "—" : r.weight.toLocaleString("en-GB")}</td>
                  <td className="p-3">{r.ownership}</td>
                  <td className="p-3">{r.party}</td>
                  <td className="p-3 font-mono text-xs text-primary"><Button variant="link" aria-label={`تفاصيل الحركة ${r.ref}`} onClick={(e) => { e.stopPropagation(); tap(r); }}>{r.ref}</Button>{r.invoice ? <span dir="ltr" className="ms-1 rounded bg-accent/20 px-2 py-0.5 font-bold text-accent">{r.invoice}</span> : null}</td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>
      <MovementDetails id={selected} onClose={() => setSelected(null)} />
      <Dialog open={formOpen} onOpenChange={(o) => !build.isPending && setFormOpen(o)}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>إنشاء فاتورة</DialogTitle>
            <DialogDescription>
              {picked.length} حركة صادر · الوزن الإجمالي {selectionWeight(pickedRows).toLocaleString("en-GB")} كغ
            </DialogDescription>
          </DialogHeader>
          <form
            className="space-y-3"
            onSubmit={(e) => {
              e.preventDefault();
              build.mutate();
            }}
          >
            <div className="space-y-1.5">
              <Label htmlFor="inv-customer">اسم العميل</Label>
              <Input id="inv-customer" required value={customer} onChange={(e) => setCustomer(e.target.value)} maxLength={120} />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="inv-vehicle">رقم المركبة</Label>
              <Input id="inv-vehicle" value={vehicle} onChange={(e) => setVehicle(e.target.value)} maxLength={40} />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="inv-driver">اسم أو رقم السائق</Label>
              <Input id="inv-driver" value={driver} onChange={(e) => setDriver(e.target.value)} maxLength={120} />
            </div>
            <DialogFooter>
              <Button type="submit" className="w-full gap-2" disabled={build.isPending}>
                {build.isPending ? <Loader2 className="size-4 animate-spin" /> : <ReceiptText className="size-4" />}
                إصدار الفاتورة
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </AppShell>
  );
}

