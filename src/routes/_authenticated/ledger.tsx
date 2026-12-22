import { todayInput } from "@/lib/date-range";
import { useMemo, useRef, useState } from "react";
import { createFileRoute, useNavigate } from "@tanstack/react-router";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useServerFn } from "@tanstack/react-start";
import { Check, Download, Loader2, Paperclip, ReceiptText, Search, Upload, X } from "lucide-react";
import { toast } from "sonner";
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Textarea } from "@/components/ui/textarea";
import { canInvoice, selectionWeight, sharedCustomer } from "@/lib/export-invoice";
import { exportToExcel } from "@/lib/excel";
import { notifyInvoice } from "@/lib/telegram.functions";
import { useCurrentStaff } from "@/lib/session";
import { AppShell } from "@/components/AppShell";
import { DirectorySelect } from "@/components/DirectorySelect";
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
  warehouse_id: string | null;
  driver_name: string | null;
  vehicle_number: string | null;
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
  const [term, setTerm] = useState("");
  const [kind, setKind] = useState("all");
  const { data: staff } = useCurrentStaff();
  const canSelect = staff?.role === "keeper" || staff?.role === "admin";
  const canBuildInvoice = canSelect;
  const navigate = useNavigate();
  const queryClient = useQueryClient();
  const notify = useServerFn(notifyInvoice);
  const [picked, setPicked] = useState<string[]>([]);
  const [pickMode, setPickMode] = useState<"export" | "import" | null>(null);
  const [formOpen, setFormOpen] = useState(false);
  const [attachOpen, setAttachOpen] = useState(false);
  const [attachFiles, setAttachFiles] = useState<File[]>([]);
  const [attachNotes, setAttachNotes] = useState("");
  const [customer, setCustomer] = useState("");
  const [vehicle, setVehicle] = useState("");
  const [driver, setDriver] = useState("");
  const pressTimer = useRef<number | null>(null);
  const longPressed = useRef(false);

  const { start, end } = useMemo(() => rangeFor(preset, from, to), [preset, from, to]);

  const { data: rows = [], isLoading } = useQuery({
    queryKey: ["ledger", start, end],
    queryFn: async (): Promise<LedgerRow[]> => {
      const movements = await (supabase as any)
        .from("movements")
        .select("id, created_at, kind, material, material_spec, weight, ownership, party_name, qr_code, invoice_number, rolling_job_id, stock_class, warehouse_id, driver_name, vehicle_number")
        .is("rolling_job_id", null)
        .neq("stock_class", "scrap")
        .gte("created_at", start)
        .lte("created_at", end)
        .order("created_at", { ascending: false });
      if (movements.error) throw movements.error;

      const a: LedgerRow[] = ((movements.data ?? []) as any[]).filter(isOperationalMovement).map((m) => ({
        id: m.id,
        created_at: m.created_at,
        type: m.kind === "import" ? "وارد" : "صادر",
        material: [m.material, displaySpec(m.material, m.material_spec)].filter(Boolean).join(" · "),
        weight: m.weight === null ? null : Number(m.weight),
        ownership: "ضمن الملاك",
        party: m.party_name ?? "—",
        ref: m.qr_code,
        invoice: m.invoice_number,
        warehouse_id: m.warehouse_id ?? null,
        driver_name: m.driver_name ?? null,
        vehicle_number: m.vehicle_number ?? null,
      }));
      return a;
    },
  });

  const filtered = rows.filter((r) => {
    const matchKind = kind === "all" || r.type === kind;
    const t = term.trim();
    const matchTerm =
      !t ||
      [r.material, r.party, r.ref, r.type, r.driver_name ?? "", r.vehicle_number ?? "", r.invoice ?? ""].some((v) =>
        v.toLowerCase().includes(t.toLowerCase()),
      );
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

  function canPick(r: LedgerRow) {
    return canInvoice(r) || r.type === "وارد";
  }

  function clearPick() {
    setPicked([]);
    setPickMode(null);
  }

  function toggle(r: LedgerRow) {
    const mode: "export" | "import" | null = canInvoice(r) ? "export" : r.type === "وارد" ? "import" : null;
    if (!mode) {
      toast.warning(r.invoice ? `هذه الحركة لها فاتورة ${r.invoice}` : "لا يمكن تحديد هذه الحركة");
      return;
    }
    setPicked((ids) => {
      if (ids.includes(r.id)) {
        const next = ids.filter((id) => id !== r.id);
        if (next.length === 0) setPickMode(null);
        return next;
      }
      if (pickMode && pickMode !== mode) {
        toast.warning(pickMode === "export" ? "لا يمكن دمج وارد مع صادر في عملية واحدة" : "لا يمكن دمج صادر مع وارد في عملية واحدة");
        return ids;
      }
      const first = rows.find((x) => x.id === ids[0]);
      if (first && r.warehouse_id && first.warehouse_id && first.warehouse_id !== r.warehouse_id) {
        toast.warning("يجب أن تكون كل الحركات المحددة من نفس المستودع");
        return ids;
      }
      setPickMode(mode);
      return [...ids, r.id];
    });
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
        .then((r) => {
          if (r.sent) toast.success("أُرسلت الفاتورة للتسعير");
          else if (r.reason === "disabled_manager_ui") toast.success("تم إصدار الفاتورة — جاهزة للتسعير في واجهة المدير");
        })
        .catch(() => {});
      clearPick();
      setFormOpen(false);
      await queryClient.invalidateQueries({ queryKey: ["ledger"] });
      await navigate({ to: "/invoice", search: { show: invoiceId } });
    },
    onError: (e: Error) => toast.error(e.message),
  });

  const uploadBatch = useMutation({
    mutationFn: async () => {
      if (picked.length === 0) throw new Error("حدد حركة وارد واحدة على الأقل");
      if (attachFiles.length === 0) throw new Error("اختر صورة واحدة على الأقل");
      const whId = pickedRows[0]?.warehouse_id ?? staff?.warehouse?.id ?? "shared";
      const uploaded: { name: string; path: string }[] = [];
      for (const file of attachFiles) {
        const ext = (file.name.split(".").pop() || "jpg").toLowerCase().replace(/[^a-z0-9]/g, "") || "jpg";
        const path = `attachments/${whId}/${crypto.randomUUID()}.${ext}`;
        const { error: upErr } = await supabase.storage.from("warehouse").upload(path, file, { upsert: false, contentType: file.type || "image/jpeg" });
        if (upErr) throw new Error(`تعذر رفع الصورة ${file.name}: ${upErr.message}`);
        uploaded.push({ name: file.name, path });
      }
      const { data, error } = await (supabase as any).rpc("create_import_attachment_batch", {
        p_ids: picked,
        p_images: uploaded,
        p_driver: driver.trim() || null,
        p_vehicle: vehicle.trim() || null,
        p_notes: attachNotes.trim(),
      });
      if (error) throw new Error(error.message);
      return data as { batch_code: string };
    },
    onSuccess: async (res) => {
      toast.success(`تم إرسال المرفقات (${res.batch_code}) إلى تقرير المركبات في واجهة المحاسب`);
      clearPick();
      setAttachOpen(false);
      setAttachFiles([]);
      setAttachNotes("");
      await queryClient.invalidateQueries({ queryKey: ["import-attachment-batches"] });
      await queryClient.invalidateQueries({ queryKey: ["acc-badges"] });
    },
    onError: (e: Error) => toast.error(e.message),
  });

  function openForm() {
    setCustomer(sharedCustomer(pickedRows));
    const firstVehicle = pickedRows.find((r) => r.vehicle_number)?.vehicle_number ?? "";
    const firstDriver = pickedRows.find((r) => r.driver_name)?.driver_name ?? "";
    setVehicle(firstVehicle);
    setDriver(firstDriver);
    setFormOpen(true);
  }

  function openAttach() {
    const firstVehicle = pickedRows.find((r) => r.vehicle_number)?.vehicle_number ?? "";
    const firstDriver = pickedRows.find((r) => r.driver_name)?.driver_name ?? "";
    setVehicle(firstVehicle);
    setDriver(firstDriver);
    setAttachFiles([]);
    setAttachNotes("");
    setAttachOpen(true);
  }

  function exportExcelFile() {
    exportToExcel(
      `masto-ledger-${todayInput()}`,
      "سجل الحركات",
      ["التاريخ والوقت", "النوع", "المادة", "الوزن (كغ)", "الملكية", "المورّد / العميل", "السائق", "المركبة", "الرمز", "الفاتورة"],
      filtered.map((r) => [
        new Date(r.created_at).toLocaleString("en-GB"),
        r.type,
        r.material,
        r.weight ?? "",
        r.ownership,
        r.party,
        r.driver_name ?? "",
        r.vehicle_number ?? "",
        r.ref,
        r.invoice ?? "",
      ]),
    );
  }

  return (
    <AppShell title="سجل الحركات" subtitle="تقرير تفاعلي قابل للتصفية" backTo="/dashboard">
      {selecting ? (
        <div className="no-print fixed inset-x-0 top-0 z-40 border-b border-primary bg-card px-3 py-3 shadow-lg">
          <div className="mx-auto grid max-w-5xl grid-cols-[auto_minmax(0,1fr)_auto] items-center gap-3">
            <Button variant="ghost" size="icon" aria-label="إلغاء التحديد" onClick={clearPick}>
              <X className="size-5" />
            </Button>
            <p className="min-w-0 truncate text-sm font-bold">
              {picked.length} {pickMode === "import" ? "وارد" : "صادر"} محدد · {selectionWeight(pickedRows).toLocaleString("en-GB")} كغ
            </p>
            {pickMode === "import" ? (
              <Button className="gap-1.5" onClick={openAttach}>
                <Paperclip className="size-4" />
                إرفاق
              </Button>
            ) : (
              <Button className="gap-1.5" onClick={openForm}>
                <ReceiptText className="size-4" />
                إنشاء فاتورة
              </Button>
            )}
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

        <div className="grid gap-3 sm:grid-cols-[180px_1fr_auto]">
          <select
            value={kind}
            onChange={(e) => setKind(e.target.value)}
            className="h-10 rounded-md border border-input bg-secondary px-3 text-sm outline-none focus-visible:ring-2 focus-visible:ring-ring"
          >
            <option value="all">كل الأنواع</option>
            <option value="وارد">وارد</option>
            <option value="صادر">صادر</option>
          </select>
          <div className="relative">
            <Search className="pointer-events-none absolute start-3 top-3 size-4 text-muted-foreground" />
            <Input value={term} onChange={(e) => setTerm(e.target.value)} placeholder="بحث بالمادة، المورّد/العميل، السائق، المركبة أو الرمز..." className="ps-9" />
          </div>
          <Button variant="secondary" className="gap-1.5" onClick={exportExcelFile}>
            <Download className="size-4" />
            تصدير Excel (.xlsx)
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
          <p className="text-xs text-muted-foreground">حدّد حركات الصادر للضغط على «إنشاء فاتورة»، أو حدّد حركات الوارد للضغط على «إرفاق» وإرسال المستندات للمحاسب.</p>
        ) : null}
      </div>

      <div className="space-y-2 md:hidden">
        {isLoading ? <p className="panel p-6 text-center text-sm text-muted-foreground">جارٍ التحميل…</p>
          : filtered.length === 0 ? <p className="panel p-6 text-center text-sm text-muted-foreground">لا توجد حركات في هذه الفترة</p>
          : filtered.map((r) => (
            <button type="button" key={`m-${r.type}-${r.id}`} {...press(r)} onClick={() => tap(r)} aria-pressed={picked.includes(r.id)} aria-label={`تفاصيل الحركة ${r.ref}`} className={`panel w-full select-none space-y-1 p-3 text-start text-sm ${picked.includes(r.id) ? "border-primary bg-primary/10 ring-2 ring-primary" : ""}`}>
              <div className="flex items-center justify-between gap-2">
                <span className="flex items-center gap-1.5">
                  {canBuildInvoice && canPick(r) ? (
                    <span
                      role="checkbox"
                      aria-checked={picked.includes(r.id)}
                      onClick={(e) => { e.stopPropagation(); toggle(r); }}
                      className={`grid size-5 place-items-center rounded border ${picked.includes(r.id) ? "border-primary bg-primary text-primary-foreground" : "border-input bg-secondary"}`}
                    >
                      {picked.includes(r.id) ? <Check className="size-3.5" /> : null}
                    </span>
                  ) : null}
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
              {canBuildInvoice ? <th className="w-10 p-3 text-center">تحديد</th> : null}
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
                <td colSpan={canBuildInvoice ? 8 : 7} className="p-8 text-center text-muted-foreground">
                  جارٍ التحميل…
                </td>
              </tr>
            ) : filtered.length === 0 ? (
              <tr>
                <td colSpan={canBuildInvoice ? 8 : 7} className="p-8 text-center text-muted-foreground">
                  لا توجد حركات في هذه الفترة
                </td>
              </tr>
            ) : (
              filtered.map((r) => (
                <tr key={`${r.type}-${r.id}`} {...press(r)} onClick={() => tap(r)} aria-selected={picked.includes(r.id)} className={`cursor-pointer select-none border-t border-border/60 hover:bg-secondary/40 ${picked.includes(r.id) ? "bg-primary/15" : ""}`}>
                  {canBuildInvoice ? (
                    <td className="p-3 text-center" onClick={(e) => { e.stopPropagation(); if (canPick(r)) toggle(r); }}>
                      {canPick(r) ? (
                        <input
                          type="checkbox"
                          checked={picked.includes(r.id)}
                          onChange={() => {}}
                          aria-label={`تحديد الحركة ${r.ref}`}
                          className="size-4 cursor-pointer accent-primary"
                        />
                      ) : null}
                    </td>
                  ) : null}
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
            <DirectorySelect id="inv-customer" kind="customer" label="اسم العميل" value={customer} onChange={setCustomer} required />
            <DirectorySelect id="inv-vehicle" kind="vehicle" label="رقم المركبة" value={vehicle} onChange={setVehicle} />
            <DirectorySelect id="inv-driver" kind="driver" label="اسم أو رقم السائق" value={driver} onChange={setDriver} />
            <DialogFooter>
              <Button type="submit" className="w-full gap-2" disabled={build.isPending}>
                {build.isPending ? <Loader2 className="size-4 animate-spin" /> : <ReceiptText className="size-4" />}
                إصدار الفاتورة
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>

      <Dialog open={attachOpen} onOpenChange={(o) => !uploadBatch.isPending && setAttachOpen(o)}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>إرفاق مستندات الوارد</DialogTitle>
            <DialogDescription>
              {picked.length} حركة وارد · الوزن الإجمالي {selectionWeight(pickedRows).toLocaleString("en-GB")} كغ — تُرسل تلقائياً إلى تقرير المركبات في واجهة المحاسب.
            </DialogDescription>
          </DialogHeader>
          <form
            className="space-y-3"
            onSubmit={(e) => {
              e.preventDefault();
              uploadBatch.mutate();
            }}
          >
            <DirectorySelect id="att-driver" kind="driver" label="اسم السائق" value={driver} onChange={setDriver} />
            <DirectorySelect id="att-vehicle" kind="vehicle" label="رقم المركبة" value={vehicle} onChange={setVehicle} />
            <div className="space-y-1.5">
              <Label htmlFor="att-files">صور المستندات (ميزان، بيان جمركي، وغيرها) *</Label>
              <Input
                id="att-files"
                type="file"
                accept="image/*"
                multiple
                required
                onChange={(e) => setAttachFiles(Array.from(e.target.files ?? []))}
              />
              {attachFiles.length > 0 ? (
                <p className="text-xs text-primary">{attachFiles.length} صورة محددة: {attachFiles.map((f) => f.name).join("، ")}</p>
              ) : null}
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="att-notes">ملاحظات (اختياري)</Label>
              <Textarea id="att-notes" value={attachNotes} onChange={(e) => setAttachNotes(e.target.value)} rows={2} maxLength={1000} />
            </div>
            <DialogFooter>
              <Button type="submit" className="w-full gap-2" disabled={uploadBatch.isPending}>
                {uploadBatch.isPending ? <Loader2 className="size-4 animate-spin" /> : <Upload className="size-4" />}
                رفع وإرسال للمحاسب
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </AppShell>
  );
}

