import { useQuery } from "@tanstack/react-query";
import { supabase } from "@/integrations/supabase/client";
import { Dialog, DialogContent, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { QrTicket } from "@/components/QrTicket";
import { barWeightPerMetre, specDetails } from "@/lib/catalog";
import { useWarehouses } from "@/lib/session";

export function MovementDetails({ id, onClose }: { id: string | null; onClose: () => void }) {
  const { data: warehouses = [] } = useWarehouses();
  const { data, isLoading, error } = useQuery({
    queryKey: ["movement-details", id], enabled: !!id,
    queryFn: async () => {
      if (!id) throw new Error("اختر حركة");
      const { data, error } = await supabase.from("movements")
        .select("id, qr_code, kind, material, material_spec, weight, item_count, party_name, notes, created_at, created_by_name, warehouse_id")
        .eq("id", id).single();
      if (error) throw error;
      return data;
    },
  });
  const perMetre = data ? barWeightPerMetre(data.material, data.material_spec) : null;
  return <Dialog open={!!id} onOpenChange={(open) => !open && onClose()}>
    <DialogContent className="max-h-[90vh] overflow-y-auto">
      <DialogHeader><DialogTitle>تفاصيل الحركة {data?.qr_code ?? ""}</DialogTitle></DialogHeader>
      {error ? <p role="alert" className="text-destructive">تعذر تحميل تفاصيل الحركة</p> : isLoading || !data ? <p>جارٍ التحميل…</p> :
        <QrTicket code={data.qr_code} title={data.kind === "import" ? "بطاقة وارد" : "بطاقة صادر"} lines={[
          { label: "نوع الحركة", value: data.kind === "import" ? "وارد" : "صادر" },
          { label: "المادة", value: data.material },
          ...specDetails(data.material, data.material_spec),
          ...(perMetre !== null ? [{ label: "وزن المتر المحسوب (كغ/م)", value: perMetre.toLocaleString("ar-EG", { maximumFractionDigits: 3 }) }] : []),
          { label: "الوزن الإجمالي للحركة", value: `${Number(data.weight).toLocaleString("ar-EG")} كغ` },
          { label: "عدد القطع", value: data.item_count ? String(data.item_count) : "—" },
          { label: "العميل / السائق", value: data.party_name || "—" },
          { label: "المستودع", value: warehouses.find((w) => w.id === data.warehouse_id)?.name ?? "—" },
          { label: "مسجل الحركة", value: data.created_by_name || "—" },
          { label: "التاريخ", value: new Date(data.created_at).toLocaleString("ar-EG") },
          { label: "الملاحظات", value: data.notes || "—" },
        ]} />}
    </DialogContent>
  </Dialog>;
}
