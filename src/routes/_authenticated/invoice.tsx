import { useEffect, useMemo, useRef, useState } from "react";
import { createFileRoute } from "@tanstack/react-router";
import { useMutation, useQuery } from "@tanstack/react-query";
import { Loader2, Plus, Printer, Trash2, ReceiptText } from "lucide-react";
import { AppShell } from "@/components/AppShell";
import { CompanyHeader, CompanyFooter } from "@/components/CompanyHeader";
import { weightToArabicWords } from "@/lib/weight-words";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { supabase } from "@/integrations/supabase/client";
import { useServerFn } from "@tanstack/react-start";
import { notifyInvoice } from "@/lib/telegram.functions";
import { toast } from "sonner";
import { useCurrentStaff } from "@/lib/session";
import { requireRoleHome } from "@/lib/role-guard";
import { displaySpec } from "@/lib/catalog";

export const Route = createFileRoute("/_authenticated/invoice")({
  validateSearch: (search: Record<string, unknown>): { show?: string } => {
    const show = search["show"];
    return typeof show === "string" && show ? { show } : {};
  },
  beforeLoad: () => requireRoleHome("keeper"),
  head: () => ({
    meta: [
      { title: "الفوترة | مسطو ستيل" },
      { name: "description", content: "إصدار فواتير مسطو ستيل بترقيم تسلسلي مع بيانات السائق والمركبة والوزن." },
      { property: "og:title", content: "الفوترة | مسطو ستيل" },
      { property: "og:description", content: "فاتورة بقالب الشركة وترقيم تسلسلي تلقائي." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: InvoicePage,
});

const AUTO_PRINT_KEY = "masto:auto-print-invoice";

type Item = { material: string; weight: string; quantity: string; material_spec: string };
const emptyItem: Item = { material: "", weight: "", quantity: "", material_spec: "" };

type Issued = {
  invoice_number: string;
  created_at: string;
  customer_name: string;
  driver_name: string | null;
  vehicle_number: string | null;
  total: number;
  items: Item[];
};

function InvoicePage() {
  const { data: staff } = useCurrentStaff();
  const [customer, setCustomer] = useState("");
  const [driver, setDriver] = useState("");
  const [vehicle, setVehicle] = useState("");
  const notify = useServerFn(notifyInvoice);
  const [items, setItems] = useState<Item[]>([{ ...emptyItem }]);
  const [typed, setIssued] = useState<Issued | null>(null);
  const { show } = Route.useSearch();
  /** Invoice built from selected dispatches in the ledger, shown in the same printable template. */
  const { data: built } = useQuery({
    queryKey: ["invoice-print", show],
    enabled: !!show,
    queryFn: async (): Promise<Issued> => {
      const { data, error } = await supabase
        .from("invoices")
        .select("invoice_number, created_at, customer_name, driver_name, vehicle_number, total, invoice_items(material, material_spec, weight, created_at)")
        .eq("id", show ?? "")
        .single();
      if (error) throw error;
      const lines = [...data.invoice_items].sort((a, b) => a.created_at.localeCompare(b.created_at));
      return {
        ...data,
        items: lines.map((i) => ({
          material: i.material,
          weight: i.weight === null ? "" : Number(i.weight).toLocaleString("en-GB"),
          quantity: "",
          material_spec: displaySpec(i.material, i.material_spec) || (i.material_spec ?? ""),
        })),
      };
    },
  });
  const issued = typed ?? built ?? null;
  const printedFor = useRef<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [autoPrint, setAutoPrint] = useState(true);

  useEffect(() => {
    setAutoPrint(window.localStorage.getItem(AUTO_PRINT_KEY) !== "0");
  }, []);

  useEffect(() => {
    if (!built || !show || typed || printedFor.current === show) return;
    printedFor.current = show;
    if (window.localStorage.getItem(AUTO_PRINT_KEY) !== "0") {
      requestAnimationFrame(() => requestAnimationFrame(() => window.print()));
    }
  }, [built, show, typed]);

  const total = useMemo(
    () =>
      items.reduce(
        (sum, i) => sum + (Number(i.weight) || 0),
        0,
      ),
    [items],
  );

  const issue = useMutation({
    mutationFn: async () => {
      if (!staff) throw new Error("الجلسة غير صالحة");
      if (!customer.trim()) throw new Error("أدخل اسم العميل");
      const valid = items.filter((i) => i.material.trim());
      if (valid.length === 0) throw new Error("أضف بنداً واحداً على الأقل");

      const { data: invoice, error: invErr } = await supabase
        .from("invoices")
        .insert({
          customer_name: customer.trim(),
          driver_name: driver.trim() || null,
          vehicle_number: vehicle.trim() || null,
          total,
          created_by: staff.id,
          created_by_name: staff.name,
        })
        .select("id, invoice_number, created_at, customer_name, driver_name, vehicle_number, total")
        .single();
      if (invErr) throw invErr;

      const { error: itemsErr } = await supabase.from("invoice_items").insert(
        valid.map((i) => ({
          invoice_id: invoice.id,
          material: i.material.trim(),
          weight: i.weight ? Number(i.weight) : null,
          quantity: null,
          material_spec: i.material_spec.trim() || null,
        })),
      );
      if (itemsErr) throw itemsErr;
      notify({ data: { invoiceId: invoice.id } })
        .then((r) => r.sent ? toast.success("أُرسلت الفاتورة للبوت للتسعير") : toast.warning("لم تُرسل للبوت (البوت غير مربوط)"))
        .catch(() => toast.warning("تعذر الإرسال للبوت"));

      return { ...invoice, items: valid } as Issued;
    },
    onSuccess: (data) => {
      setIssued(data);
      setItems([{ ...emptyItem }]);
      setCustomer("");
      setDriver("");
      setVehicle("");
      if (autoPrint) {
        requestAnimationFrame(() => requestAnimationFrame(() => window.print()));
      }
    },
    onError: (e: Error) => setError(e.message),
  });

  return (
    <AppShell title="الفوترة" subtitle="إصدار فاتورة جديدة" backTo="/services">
      <div className="invoice-layout grid min-w-0 gap-5 xl:grid-cols-2">
        <div className="panel min-w-0 space-y-4 p-3 sm:p-5 no-print">
          <div className="grid gap-3 sm:grid-cols-2">
            <div className="space-y-1.5">
              <Label htmlFor="customer">اسم العميل</Label>
              <Input id="customer" value={customer} onChange={(e) => setCustomer(e.target.value)} maxLength={120} />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="driver">اسم السائق</Label>
              <Input id="driver" value={driver} onChange={(e) => setDriver(e.target.value)} maxLength={120} />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="vehicle">رقم المركبة</Label>
              <Input id="vehicle" value={vehicle} onChange={(e) => setVehicle(e.target.value)} maxLength={40} />
            </div>
          </div>

          <div className="space-y-2">
            <Label>بنود الفاتورة</Label>
            <div className="space-y-3">
              {items.map((item, idx) => (
                <div key={idx} className="border-b border-border pb-3">
                  <div className="mb-2 grid grid-cols-[minmax(0,1fr)_auto] items-center gap-2">
                    <span className="min-w-0 text-sm font-semibold">البند {idx + 1}</span>
                    <Button type="button" variant="ghost" size="icon" aria-label="حذف البند" disabled={items.length === 1} onClick={() => setItems((is) => is.filter((_, i) => i !== idx))}><Trash2 className="size-4 text-destructive" /></Button>
                  </div>
                  <div className="grid min-w-0 grid-cols-2 gap-2 sm:grid-cols-3">
                    {([['material', 'المادة'], ['material_spec', 'المواصفات'], ['weight', 'الوزن (كغ)']] as const).map(([f, label]) => (
                      <div key={f} className="min-w-0 space-y-1.5">
                        <Label htmlFor={`item-${idx}-${f}`}>{label}</Label>
                        <Input id={`item-${idx}-${f}`} type={f === 'material' || f === 'material_spec' ? 'text' : 'number'} min="0" step="0.01" value={item[f]} onChange={(e) => setItems((is) => is.map((it, i) => i === idx ? { ...it, [f]: e.target.value } : it))} />
                      </div>
                    ))}
                  </div>
                </div>
              ))}
            </div>
            <Button type="button" variant="secondary" className="gap-1.5" onClick={() => setItems((is) => [...is, { ...emptyItem }])}>
              <Plus className="size-4" />
              إضافة بند
            </Button>
          </div>

          <div className="flex items-center justify-between rounded-md border border-border bg-secondary/50 px-3 py-2">
            <span className="text-sm text-muted-foreground">الوزن الإجمالي</span>
            <span className="text-lg font-bold text-primary">{total.toLocaleString("en-GB")} كغ</span>
          </div>

          {error ? (
            <p className="rounded-md border border-destructive/40 bg-destructive/10 px-3 py-2 text-sm">{error}</p>
          ) : null}

          <label className="flex items-center gap-2 text-sm">
            <input
              type="checkbox"
              className="size-4 accent-primary"
              checked={autoPrint}
              onChange={(e) => {
                setAutoPrint(e.target.checked);
                window.localStorage.setItem(AUTO_PRINT_KEY, e.target.checked ? "1" : "0");
              }}
            />
            طباعة تلقائية بعد الحفظ
          </label>

          <Button
            className="w-full gap-2"
            disabled={issue.isPending}
            onClick={() => {
              setError(null);
              issue.mutate();
            }}
          >
            {issue.isPending ? <Loader2 className="size-4 animate-spin" /> : <ReceiptText className="size-4" />}
            إصدار وحفظ الفاتورة
          </Button>
        </div>

        <div className="invoice-document panel print-sheet min-w-0 p-3 sm:p-6">
          {issued ? (
            <div>
              <CompanyHeader />
              <div className="mt-3 flex flex-wrap items-center justify-between gap-x-4 gap-y-1 rounded-md bg-secondary/50 px-3 py-2">
                <p className="text-sm font-bold text-primary">فاتورة رقم: {issued.invoice_number}</p>
                <p className="text-xs text-muted-foreground">
                  {new Date(issued.created_at).toLocaleString("en-GB")}
                </p>
              </div>
              <div className="mt-3 grid grid-cols-1 gap-x-4 gap-y-1.5 text-sm sm:grid-cols-3">
                <p className="min-w-0">
                  <span className="text-muted-foreground">العميل: </span>
                  <span className="font-semibold">{issued.customer_name}</span>
                </p>
                <p className="min-w-0">
                  <span className="text-muted-foreground">السائق: </span>
                  <span className="font-semibold">{issued.driver_name ?? "—"}</span>
                </p>
                <p className="min-w-0">
                  <span className="text-muted-foreground">رقم المركبة: </span>
                  <span className="font-semibold">{issued.vehicle_number ?? "—"}</span>
                </p>
              </div>
              <table className="mt-3 w-full table-fixed break-words text-xs sm:text-sm">
                <thead className="border-y border-border text-xs text-muted-foreground">
                  <tr>
                    <th className="p-2 text-start">المادة</th>
                    <th className="p-2 text-start">الوزن</th>
                    <th className="p-2 text-start">المواصفات</th>
                  </tr>
                </thead>
                <tbody>
                  {issued.items.map((it, i) => (
                    <tr key={i} className="border-b border-dashed border-border">
                      <td className="p-2">{it.material}</td>
                      <td className="p-2">{it.weight || "—"}</td>
                      <td className="p-2">{it.material_spec || "—"}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
              <div className="mt-3 flex justify-between border-t border-border pt-3 text-base font-bold">
                <span>الوزن الإجمالي</span>
                <span className="text-primary">{Number(issued.total).toLocaleString("en-GB")} كغ</span>
              </div>
              <p className="mt-2 rounded-md border border-border bg-secondary/40 px-3 py-2 text-center text-sm font-semibold leading-7 text-foreground">
                {weightToArabicWords(Number(issued.total))}
              </p>
              <CompanyFooter warehouseId={staff?.warehouse?.id} />
              <Button className="mt-4 w-full gap-2 no-print" onClick={() => window.print()}>
                <Printer className="size-4" />
                طباعة الفاتورة
              </Button>
            </div>
          ) : (
            <p className="flex h-full min-h-48 items-center justify-center text-center text-sm text-muted-foreground">
              قالب الفاتورة سيظهر هنا بعد الإصدار.
            </p>
          )}
        </div>
      </div>
    </AppShell>
  );
}
