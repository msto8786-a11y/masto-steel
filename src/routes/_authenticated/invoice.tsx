import { useMemo, useState } from "react";
import { createFileRoute } from "@tanstack/react-router";
import { useMutation } from "@tanstack/react-query";
import { Loader2, Plus, Printer, Trash2, ReceiptText } from "lucide-react";
import { AppShell } from "@/components/AppShell";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { supabase } from "@/integrations/supabase/client";
import { useCurrentStaff } from "@/lib/session";

export const Route = createFileRoute("/_authenticated/invoice")({
  head: () => ({
    meta: [
      { title: "الفوترة | ماستو ستيل" },
      { name: "description", content: "إصدار فواتير ماستو ستيل بترقيم تسلسلي مع بيانات السائق والمركبة والأوزان." },
      { property: "og:title", content: "الفوترة | ماستو ستيل" },
      { property: "og:description", content: "فاتورة بقالب الشركة وترقيم تسلسلي تلقائي." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: InvoicePage,
});

type Item = { material: string; weight: string; quantity: string; unit_price: string };
const emptyItem: Item = { material: "", weight: "", quantity: "", unit_price: "" };

type Issued = {
  invoice_number: string;
  created_at: string;
  customer_name: string;
  driver_name: string | null;
  vehicle_number: string | null;
  gross_weight: number | null;
  net_weight: number | null;
  total: number;
  items: Item[];
};

function InvoicePage() {
  const { data: staff } = useCurrentStaff();
  const [customer, setCustomer] = useState("");
  const [driver, setDriver] = useState("");
  const [vehicle, setVehicle] = useState("");
  const [gross, setGross] = useState("");
  const [net, setNet] = useState("");
  const [items, setItems] = useState<Item[]>([{ ...emptyItem }]);
  const [issued, setIssued] = useState<Issued | null>(null);
  const [error, setError] = useState<string | null>(null);

  const total = useMemo(
    () =>
      items.reduce(
        (sum, i) => sum + (Number(i.quantity || i.weight || 0) * Number(i.unit_price || 0) || 0),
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
          gross_weight: gross ? Number(gross) : null,
          net_weight: net ? Number(net) : null,
          total,
          created_by: staff.id,
          created_by_name: staff.name,
        })
        .select("id, invoice_number, created_at, customer_name, driver_name, vehicle_number, gross_weight, net_weight, total")
        .single();
      if (invErr) throw invErr;

      const { error: itemsErr } = await supabase.from("invoice_items").insert(
        valid.map((i) => ({
          invoice_id: invoice.id,
          material: i.material.trim(),
          weight: i.weight ? Number(i.weight) : null,
          quantity: i.quantity ? Number(i.quantity) : null,
          unit_price: i.unit_price ? Number(i.unit_price) : null,
          line_total: Number(i.quantity || i.weight || 0) * Number(i.unit_price || 0),
        })),
      );
      if (itemsErr) throw itemsErr;

      return { ...invoice, items: valid } as Issued;
    },
    onSuccess: (data) => {
      setIssued(data);
      setItems([{ ...emptyItem }]);
      setCustomer("");
      setDriver("");
      setVehicle("");
      setGross("");
      setNet("");
    },
    onError: (e: Error) => setError(e.message),
  });

  return (
    <AppShell title="الفوترة" subtitle="إصدار فاتورة جديدة" backTo="/services">
      <div className="grid gap-5 lg:grid-cols-2">
        <div className="panel space-y-4 p-5 no-print">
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
            <div className="space-y-1.5">
              <Label htmlFor="gross">الوزن القائم (كغ)</Label>
              <Input id="gross" type="number" step="0.01" value={gross} onChange={(e) => setGross(e.target.value)} />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="net">الوزن الصافي (كغ)</Label>
              <Input id="net" type="number" step="0.01" value={net} onChange={(e) => setNet(e.target.value)} />
            </div>
          </div>

          <div className="space-y-2">
            <Label>بنود الفاتورة</Label>
            <div className="overflow-x-auto">
              <table className="w-full min-w-[520px] text-sm">
                <thead className="text-xs text-muted-foreground">
                  <tr>
                    <th className="p-2 text-start">المادة</th>
                    <th className="p-2 text-start">الوزن</th>
                    <th className="p-2 text-start">العدد</th>
                    <th className="p-2 text-start">السعر</th>
                    <th className="p-2" />
                  </tr>
                </thead>
                <tbody>
                  {items.map((item, idx) => (
                    <tr key={idx}>
                      {(["material", "weight", "quantity", "unit_price"] as const).map((f) => (
                        <td key={f} className="p-1">
                          <Input
                            type={f === "material" ? "text" : "number"}
                            step="0.01"
                            value={item[f]}
                            onChange={(e) =>
                              setItems((is) => is.map((it, i) => (i === idx ? { ...it, [f]: e.target.value } : it)))
                            }
                          />
                        </td>
                      ))}
                      <td className="p-1">
                        <Button
                          type="button"
                          variant="ghost"
                          size="icon"
                          aria-label="حذف البند"
                          onClick={() => setItems((is) => (is.length === 1 ? is : is.filter((_, i) => i !== idx)))}
                        >
                          <Trash2 className="size-4 text-destructive" />
                        </Button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
            <Button type="button" variant="secondary" className="gap-1.5" onClick={() => setItems((is) => [...is, { ...emptyItem }])}>
              <Plus className="size-4" />
              إضافة بند
            </Button>
          </div>

          <div className="flex items-center justify-between rounded-md border border-border bg-secondary/50 px-3 py-2">
            <span className="text-sm text-muted-foreground">الإجمالي</span>
            <span className="text-lg font-bold text-primary">{total.toLocaleString("ar-EG")}</span>
          </div>

          {error ? (
            <p className="rounded-md border border-destructive/40 bg-destructive/10 px-3 py-2 text-sm">{error}</p>
          ) : null}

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

        <div className="panel print-sheet p-6">
          {issued ? (
            <div>
              <div className="flex items-start justify-between border-b border-border pb-3">
                <div>
                  <h2 className="text-xl font-extrabold">ماستو ستيل</h2>
                  <p className="text-xs text-muted-foreground">MASTO STEEL — تجارة الحديد والمعادن</p>
                </div>
                <div className="text-end">
                  <p className="text-sm font-bold text-primary">{issued.invoice_number}</p>
                  <p className="text-xs text-muted-foreground">
                    {new Date(issued.created_at).toLocaleString("ar-EG")}
                  </p>
                </div>
              </div>
              <div className="grid grid-cols-2 gap-2 py-3 text-sm">
                <p>
                  <span className="text-muted-foreground">العميل: </span>
                  <span className="font-semibold">{issued.customer_name}</span>
                </p>
                <p>
                  <span className="text-muted-foreground">السائق: </span>
                  <span className="font-semibold">{issued.driver_name ?? "—"}</span>
                </p>
                <p>
                  <span className="text-muted-foreground">رقم المركبة: </span>
                  <span className="font-semibold">{issued.vehicle_number ?? "—"}</span>
                </p>
                <p>
                  <span className="text-muted-foreground">القائم / الصافي: </span>
                  <span className="font-semibold">
                    {issued.gross_weight ?? "—"} / {issued.net_weight ?? "—"} كغ
                  </span>
                </p>
              </div>
              <table className="w-full text-sm">
                <thead className="border-y border-border text-xs text-muted-foreground">
                  <tr>
                    <th className="p-2 text-start">المادة</th>
                    <th className="p-2 text-start">الوزن</th>
                    <th className="p-2 text-start">العدد</th>
                    <th className="p-2 text-start">السعر</th>
                    <th className="p-2 text-start">الإجمالي</th>
                  </tr>
                </thead>
                <tbody>
                  {issued.items.map((it, i) => (
                    <tr key={i} className="border-b border-dashed border-border">
                      <td className="p-2">{it.material}</td>
                      <td className="p-2">{it.weight || "—"}</td>
                      <td className="p-2">{it.quantity || "—"}</td>
                      <td className="p-2">{it.unit_price || "—"}</td>
                      <td className="p-2 font-semibold">
                        {(Number(it.quantity || it.weight || 0) * Number(it.unit_price || 0)).toLocaleString("ar-EG")}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
              <div className="mt-3 flex justify-between border-t border-border pt-3 text-base font-bold">
                <span>الإجمالي النهائي</span>
                <span className="text-primary">{Number(issued.total).toLocaleString("ar-EG")}</span>
              </div>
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
