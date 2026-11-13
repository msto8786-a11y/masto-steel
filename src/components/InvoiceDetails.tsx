import { useQuery } from "@tanstack/react-query";
import { supabase } from "@/integrations/supabase/client";
import { Dialog, DialogContent, DialogHeader, DialogTitle } from "@/components/ui/dialog";

export function InvoiceDetails({ id, onClose }: { id: string | null; onClose: () => void }) {
  const { data, isLoading, error } = useQuery({
    queryKey: ["invoice-details", id],
    enabled: !!id,
    queryFn: async () => {
      if (!id) throw new Error("اختر فاتورة");
      const { data, error } = await supabase
        .from("invoices")
        .select("invoice_number, created_at, customer_name, driver_name, vehicle_number, total, priced, priced_total, invoice_items(material, material_spec, weight, quantity, unit_price, line_total)")
        .eq("id", id)
        .single();
      if (error) throw error;
      return data;
    },
  });
  return (
    <Dialog open={!!id} onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="max-h-[90vh] overflow-y-auto">
        <DialogHeader>
          <DialogTitle>تفاصيل الفاتورة {data?.invoice_number ?? ""}</DialogTitle>
        </DialogHeader>
        {error ? <p role="alert" className="text-sm text-destructive">تعذر تحميل تفاصيل الفاتورة، أعد المحاولة</p> : isLoading || !data ? (
          <p className="text-sm text-muted-foreground">جارٍ التحميل…</p>
        ) : (
          <div className="space-y-3 text-sm">
            <div className="grid grid-cols-2 gap-2">
              <div><span className="text-muted-foreground">العميل: </span>{data.customer_name}</div>
              <div><span className="text-muted-foreground">التاريخ: </span>{new Date(data.created_at).toLocaleString("ar-EG")}</div>
              <div><span className="text-muted-foreground">السائق: </span>{data.driver_name || "—"}</div>
              <div><span className="text-muted-foreground">رقم السيارة: </span>{data.vehicle_number || "—"}</div>
            </div>
            <div className="space-y-2">
              {(data.invoice_items ?? []).map((it, i) => (
                <div key={i} className="rounded-md border border-border p-2">
                  <div className="font-semibold">{it.material} <span className="font-mono text-xs text-muted-foreground">{it.material_spec ?? ""}</span></div>
                  <div className="text-xs text-muted-foreground">
                    الوزن: {it.weight != null ? `${Number(it.weight).toLocaleString("ar-EG")} كغ` : "—"} · العدد: {it.quantity || "-"}
                    {it.unit_price ? ` · السعر/طن: ${Number(it.unit_price).toLocaleString("ar-EG")} · المبلغ: ${Number(it.line_total ?? 0).toLocaleString("ar-EG")}` : ""}
                  </div>
                </div>
              ))}
            </div>
            <div className="flex justify-between border-t border-border pt-2 font-bold">
              <span>الإجمالي: {Number(data.total ?? 0).toLocaleString("ar-EG")} كغ</span>
              {data.priced ? <span className="text-primary">المبلغ: {Number(data.priced_total ?? 0).toLocaleString("ar-EG")}</span> : <span className="text-muted-foreground">غير مسعّرة</span>}
            </div>
          </div>
        )}
      </DialogContent>
    </Dialog>
  );
}
