import { useEffect, useMemo, useRef, useState } from "react";
import { createFileRoute } from "@tanstack/react-router";
import { useMutation, useQuery } from "@tanstack/react-query";
import { Loader2, Plus, Printer, Trash2, ReceiptText, Scale } from "lucide-react";
import { AppShell } from "@/components/AppShell";
import { CompanyHeader, CompanyFooter } from "@/components/CompanyHeader";
import { DirectorySelect } from "@/components/DirectorySelect";
import { weightToArabicWords } from "@/lib/weight-words";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { supabase } from "@/integrations/supabase/client";
import { useServerFn } from "@tanstack/react-start";
import { sendInvoiceToIpPrinter } from "@/lib/printer.functions";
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
      { title: "مذكرة إخراج | مسطو ستيل" },
      { name: "description", content: "إصدار مذكرة إخراج بترقيم تسلسلي مع بيانات السائق والمركبة والوزن." },
      { property: "og:title", content: "مذكرة إخراج | مسطو ستيل" },
      { property: "og:description", content: "مذكرة إخراج بقالب الشركة وترقيم تسلسلي تلقائي." },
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
  const printToIp = useServerFn(sendInvoiceToIpPrinter);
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
    void printToIp({ data: { invoiceId: show } }).then((res) => {
      if (res.sent) toast.success(`أُرسلت الفاتورة مباشرة للطابعة (${res.address})`);
      else if (res.reason === "no_printer") toast.info("تم فتح الفاتورة — لم تُضبط طابعة IP لهذا المستودع");
      else if (res.reason === "unreachable" || res.reason === "http_error") toast.warning(`تعذر الوصول للطابعة على ${res.address}`);
    }).catch(() => {});
  }, [built, show, typed, printToIp]);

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
      toast.success(`تم حفظ الفاتورة ${invoice.invoice_number} — جاهزة للتسعير في واجهة المدير`);
      if (autoPrint) {
        void printToIp({ data: { invoiceId: invoice.id } })
          .then((res) => {
            if (res.sent) toast.success(`أُرسلت للطباعة مباشرة عبر الطابعة (${res.address})`);
            else if (res.reason === "no_printer") toast.warning("لم يتم ضبط عنوان IP للطابعة في الإدارة → الطابعات والفاتورة");
            else if (res.reason === "unreachable" || res.reason === "http_error") toast.warning(`تعذر الوصول للطابعة على العنوان ${res.address} — يمكنك الطباعة يدوياً بالزر أدناه`);
          })
          .catch(() => toast.warning("تعذر إرسال أمر الطباعة المباشر"));
      }

      return { ...invoice, warehouse_id: staff.warehouse?.id ?? null, items: valid } as Issued & { warehouse_id?: string | null };
    },
    onSuccess: (data) => {
      setIssued(data);
      setItems([{ ...emptyItem }]);
      setCustomer("");
      setDriver("");
      setVehicle("");
    },
    onError: (e: Error) => setError(e.message),
  });

  return (
    <AppShell title="مذكرة إخراج" subtitle="إصدار مذكرة إخراج جديدة" backTo="/services">
      <div className="invoice-layout grid min-w-0 gap-5 xl:grid-cols-2">
        <div className="panel min-w-0 space-y-4 p-3 sm:p-5 no-print">
          <div className="grid gap-3 sm:grid-cols-2">
            <DirectorySelect id="customer" kind="customer" label="السيد" value={customer} onChange={setCustomer} required />
            <DirectorySelect id="driver" kind="driver" label="اسم السائق" value={driver} onChange={setDriver} />
            <DirectorySelect id="vehicle" kind="vehicle" label="رقم المركبة" value={vehicle} onChange={setVehicle} />
          </div>

          <div className="space-y-2">
            <Label>بنود مذكرة الإخراج</Label>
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
            طباعة تلقائية مباشرة على طابعة IP بعد الحفظ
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
            إصدار وحفظ مذكرة الإخراج
          </Button>
        </div>

        <div className="invoice-document print-sheet min-w-0">
          {issued ? (
            <div className="masto-inv-page">
              <div className="masto-inv-content">
                <CompanyHeader />

                <div className="masto-inv-meta">
                  <p className="masto-inv-number">مذكرة إخراج رقم: <span dir="ltr">{issued.invoice_number}</span></p>
                  <p className="masto-inv-date" dir="ltr">
                    {new Date(issued.created_at).toLocaleDateString("en-GB")} - {new Date(issued.created_at).toLocaleTimeString("en-GB", { hour12: false })}
                  </p>
                </div>

                <div className="masto-inv-party-bar">
                  <p><span className="masto-inv-label">السيد: </span><strong>{issued.customer_name}</strong></p>
                  <p><span className="masto-inv-label">السائق: </span><strong>{issued.driver_name || "—"}</strong></p>
                  <p><span className="masto-inv-label">رقم المركبة: </span><strong dir="ltr">{issued.vehicle_number || "—"}</strong></p>
                </div>

                <table className="masto-inv-table">
                  <thead>
                    <tr>
                      <th>المادة</th>
                      <th>المواصفات</th>
                      <th>الوزن (كغ)</th>
                    </tr>
                  </thead>
                  <tbody>
                    {issued.items.map((it, i) => (
                      <tr key={i}>
                        <td>{it.material}</td>
                        <td dir="ltr">{it.material_spec || "—"}</td>
                        <td className="masto-inv-weight">{it.weight ? Number(String(it.weight).replace(/,/g, "")).toLocaleString("en-GB") : "—"}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>

                <div className="masto-inv-totals">
                  <div className="masto-inv-total-pill">
                    <Scale className="size-4 shrink-0" />
                    <span>الوزن الإجمالي: {Number(issued.total).toLocaleString("en-GB")} كغ</span>
                  </div>
                  <p className="masto-inv-words">
                    {weightToArabicWords(Number(issued.total))}
                  </p>
                </div>

                <div className="masto-inv-sign-row">
                  <div className="masto-inv-sign-box">
                    <div className="masto-inv-sign-line" />
                    <span>توقيع المستودع</span>
                  </div>
                </div>
              </div>

              <CompanyFooter warehouseId={staff?.warehouse?.id} />

              <div className="mt-3 flex gap-2 p-3 no-print">
                <Button
                  variant="secondary"
                  className="flex-1 gap-2"
                  disabled={!show}
                  onClick={() => {
                    if (!show) return;
                    void printToIp({ data: { invoiceId: show } }).then((res) => {
                      if (res.sent) toast.success(`أُرسلت للطابعة (${res.address})`);
                      else toast.warning(res.address ? `تعذر الوصول للطابعة ${res.address}` : "لم تُضبط طابعة IP");
                    });
                  }}
                >
                  <Printer className="size-4" />
                  إرسال لطابعة IP
                </Button>
                <Button className="flex-1 gap-2" onClick={() => window.print()}>
                  <Printer className="size-4" />
                  طباعة احتياطية
                </Button>
              </div>
            </div>
          ) : (
            <div className="panel flex h-full min-h-48 items-center justify-center p-6 text-center text-sm text-muted-foreground">
              قالب الفاتورة سيظهر هنا بعد الإصدار.
            </div>
          )}
        </div>
      </div>
    </AppShell>
  );
}
