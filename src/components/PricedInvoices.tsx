import { Fragment, useState } from "react";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { CheckCircle2, ChevronDown, ChevronLeft, Circle } from "lucide-react";
import { toast } from "sonner";
import { displaySpec } from "@/lib/catalog";
import { supabase } from "@/integrations/supabase/client";

type PricedInvoiceItem = {
  id: string;
  material: string;
  material_spec: string | null;
  weight: number | null;
  quantity: number | null;
  unit_price: number | null;
  line_total: number | null;
};

type PricedInvoiceRow = {
  id: string;
  invoice_number: string;
  customer_name: string;
  driver_name: string | null;
  vehicle_number: string | null;
  total: number;
  priced_total: number | null;
  priced_at: string | null;
  priced_by_name: string | null;
  verified: boolean;
  verified_by_name: string | null;
  invoice_items: PricedInvoiceItem[];
};

export function PricedInvoices({ canUnverify }: { canUnverify: boolean }) {
  const qc = useQueryClient();
  const [open, setOpen] = useState<string | null>(null);
  const { data: rows = [], isLoading } = useQuery({
    queryKey: ["priced-invoices"],
    queryFn: async () => {
      const { data, error } = await (supabase as any)
        .from("invoices")
        .select("id, invoice_number, customer_name, driver_name, vehicle_number, total, priced_total, priced_at, priced_by_name, verified, verified_by_name, invoice_items(id, material, material_spec, weight, quantity, unit_price, line_total)")
        .eq("priced", true)
        .order("priced_at", { ascending: false })
        .limit(300);
      if (error) throw error;
      return (data ?? []) as PricedInvoiceRow[];
    },
  });

  async function toggle(id: string, verified: boolean) {
    if (!verified && !canUnverify) { toast.error("فك التشييك متاح للإدارة فقط"); return; }
    const { error } = await supabase.rpc("set_invoice_verified", { _id: id, _verified: verified });
    if (error) { toast.error("تعذر تحديث الحالة"); return; }
    toast.success(verified ? "تم التشييك" : "أُلغي التشييك");
    qc.invalidateQueries({ queryKey: ["priced-invoices"] });
  }

  return (
    <div className="panel overflow-x-auto">
      <table className="w-full min-w-[800px] text-sm">
        <thead className="bg-secondary/60 text-xs text-muted-foreground">
          <tr>
            <th className="p-3 text-start">تشييك</th>
            <th className="p-3" />
            <th className="p-3 text-start">الفاتورة</th>
            <th className="p-3 text-start">العميل</th>
            <th className="p-3 text-start">الوزن (كغ)</th>
            <th className="p-3 text-start">المبلغ</th>
            <th className="p-3 text-start">وقت التسعير</th>
          </tr>
        </thead>
        <tbody>
          {isLoading ? (
            <tr><td colSpan={7} className="p-8 text-center text-muted-foreground">جارٍ التحميل…</td></tr>
          ) : rows.length === 0 ? (
            <tr><td colSpan={7} className="p-8 text-center text-muted-foreground">لا توجد فواتير مسعّرة بعد — يتم التسعير من واجهة المدير</td></tr>
          ) : rows.map((r) => (
            <Fragment key={r.id}>
              <tr className={`border-t border-border/60 ${r.verified ? "bg-primary/5" : ""}`}>
                <td className="p-3">
                  <button onClick={() => toggle(r.id, !r.verified)} disabled={r.verified && !canUnverify} className="inline-flex items-center gap-1.5 text-xs font-semibold">
                    {r.verified ? <CheckCircle2 className="size-5 text-primary" /> : <Circle className="size-5 text-muted-foreground" />}
                    <span className={r.verified ? "text-primary" : "text-muted-foreground"}>{r.verified ? "مؤكدة" : "تشييك"}</span>
                  </button>
                  {r.verified && r.verified_by_name ? <p className="mt-0.5 text-[10px] text-muted-foreground">{r.verified_by_name}</p> : null}
                </td>
                <td className="cursor-pointer p-3" onClick={() => setOpen(open === r.id ? null : r.id)}>
                  {open === r.id ? <ChevronDown className="size-4" /> : <ChevronLeft className="size-4" />}
                </td>
                <td className="p-3 font-mono text-primary">{r.invoice_number}</td>
                <td className="p-3">{r.customer_name}</td>
                <td className="p-3">{Number(r.total).toLocaleString("en-GB")}</td>
                <td className="p-3 font-bold">{Number(r.priced_total ?? 0).toLocaleString("en-GB")}</td>
                <td className="p-3 text-xs text-muted-foreground">
                  {r.priced_at ? new Date(r.priced_at).toLocaleString("en-GB") : "—"}
                  {r.priced_by_name ? (
                    <p className="mt-0.5 text-[10px]">بواسطة: {r.priced_by_name}</p>
                  ) : null}
                </td>
              </tr>
              {open === r.id ? (
                <tr className="bg-secondary/20">
                  <td colSpan={7} className="p-3">
                    <table className="w-full text-xs">
                      <thead className="text-muted-foreground">
                        <tr>
                          <th className="p-1.5 text-start">المادة</th>
                          <th className="p-1.5 text-start">المواصفات</th>
                          <th className="p-1.5 text-start">الوزن</th>
                          <th className="p-1.5 text-start">سعر الطن</th>
                          <th className="p-1.5 text-start">الإجمالي</th>
                        </tr>
                      </thead>
                      <tbody>
                        {r.invoice_items.map((it) => (
                          <tr key={it.id} className="border-t border-border/40">
                            <td className="p-1.5">{it.material}</td>
                            <td className="p-1.5">{displaySpec(it.material, it.material_spec) || "—"}</td>
                            <td className="p-1.5">{it.weight ?? "—"}</td>
                            <td className="p-1.5">{it.unit_price ?? "—"}</td>
                            <td className="p-1.5 font-semibold">{Number(it.line_total ?? 0).toLocaleString("en-GB")}</td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </td>
                </tr>
              ) : null}
            </Fragment>
          ))}
        </tbody>
      </table>
    </div>
  );
}
