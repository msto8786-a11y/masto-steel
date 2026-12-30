import { useEffect, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Edit3, Loader2, Lock, Save, X } from "lucide-react";
import { toast } from "sonner";
import { supabase } from "@/integrations/supabase/client";
import { Dialog, DialogContent, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { QrTicket } from "@/components/QrTicket";
import { specDetails } from "@/lib/catalog";
import { useCurrentStaff, useWarehouses } from "@/lib/session";
import { keeperEditMovement } from "@/lib/keeper-edit.functions";

const KEEPER_EDIT_WINDOW_MIN = 30;

export function MovementDetails({ id, onClose }: { id: string | null; onClose: () => void }) {
  const qc = useQueryClient();
  const { data: warehouses = [] } = useWarehouses();
  const { data: staff } = useCurrentStaff();
  const [editing, setEditing] = useState(false);
  const [weight, setWeight] = useState("");
  const [material, setMaterial] = useState("");
  const [spec, setSpec] = useState("");
  const [party, setParty] = useState("");
  const [driver, setDriver] = useState("");
  const [vehicle, setVehicle] = useState("");
  const [notes, setNotes] = useState("");

  const { data, isLoading, error } = useQuery({
    queryKey: ["movement-details", id],
    enabled: !!id,
    queryFn: async () => {
      if (!id) throw new Error("اختر حركة");
      const { data, error } = await (supabase as any)
        .from("movements")
        .select(
          "id, qr_code, kind, material, material_spec, weight, item_count, party_name, driver_name, vehicle_number, notes, created_at, created_by, created_by_name, warehouse_id, image_url, verified, invoice_number, rolling_job_id, stock_class",
        )
        .eq("id", id)
        .single();
      if (error) throw error;
      return data;
    },
  });

  const { data: photoUrl } = useQuery({
    queryKey: ["movement-weight-photo", data?.image_url],
    enabled: !!data?.image_url,
    queryFn: async () => {
      const { data: signed, error: signErr } = await supabase.storage
        .from("warehouse")
        .createSignedUrl(data.image_url, 3600);
      if (signErr) return null;
      return signed?.signedUrl ?? null;
    },
  });

  useEffect(() => {
    setEditing(false);
  }, [id]);

  const isImmutable = Boolean(data?.verified || data?.invoice_number || data?.rolling_job_id || data?.stock_class === "scrap");
  const isOwner = Boolean(staff?.id && data?.created_by && staff.id === data.created_by);
  const remainingMinutes = data?.created_at
    ? Math.max(0, Math.ceil((KEEPER_EDIT_WINDOW_MIN * 60_000 - (Date.now() - new Date(data.created_at).getTime())) / 60_000))
    : 0;
  const canEdit = Boolean(
    data &&
      !isImmutable &&
      (staff?.role === "admin" || (staff?.role === "keeper" && isOwner && remainingMinutes > 0)),
  );
  const showExpiredNotice = Boolean(
    data && !isImmutable && staff?.role === "keeper" && isOwner && remainingMinutes === 0,
  );

  function startEdit() {
    if (!data) return;
    setWeight(String(data.weight ?? ""));
    setMaterial(String(data.material ?? ""));
    setSpec(String(data.material_spec ?? ""));
    setParty(String(data.party_name ?? ""));
    setDriver(String(data.driver_name ?? ""));
    setVehicle(String(data.vehicle_number ?? ""));
    setNotes(String(data.notes ?? ""));
    setEditing(true);
  }

  const saveEdit = useMutation({
    mutationFn: async () => {
      if (!data) throw new Error("اختر حركة");
      const { data: sess } = await supabase.auth.getSession();
      const accessToken = sess.session?.access_token;
      if (!accessToken) throw new Error("انتهت الجلسة، يرجى تسجيل الدخول مجدداً");
      const res = await keeperEditMovement({
        data: {
          accessToken,
          id: data.id,
          weight: Number(weight),
          material: material.trim(),
          material_spec: spec.trim() || null,
          party_name: party.trim() || null,
          driver_name: driver.trim() || null,
          vehicle_number: vehicle.trim() || null,
          notes: notes.trim() || null,
        },
      });
      if (!res.ok) throw new Error(res.error || "تعذر حفظ التعديل");
      return res;
    },
    onSuccess: () => {
      toast.success("تم تعديل بيانات الحركة بنجاح");
      setEditing(false);
      for (const key of ["movement-details", "ledger", "inventory", "export-stock", "movements", "acc-movements"]) {
        qc.invalidateQueries({ queryKey: [key] });
      }
    },
    onError: (e: Error) => toast.error(e.message || "تعذر التعديل"),
  });

  return (
    <Dialog open={!!id} onOpenChange={(open) => !open && onClose()}>
      <DialogContent className="max-h-[90vh] overflow-y-auto">
        <DialogHeader>
          <DialogTitle>تفاصيل الحركة {data?.qr_code ?? ""}</DialogTitle>
        </DialogHeader>
        {error ? (
          <p role="alert" className="text-destructive">تعذر تحميل تفاصيل الحركة</p>
        ) : isLoading || !data ? (
          <p>جارٍ التحميل…</p>
        ) : editing ? (
          <form
            className="space-y-3"
            onSubmit={(e) => {
              e.preventDefault();
              saveEdit.mutate();
            }}
          >
            <div className="space-y-1">
              <Label htmlFor="edit-weight">الوزن (كغ)</Label>
              <Input id="edit-weight" type="number" step="0.01" min="0.01" required value={weight} onChange={(e) => setWeight(e.target.value)} />
            </div>
            <div className="space-y-1">
              <Label htmlFor="edit-mat">المادة</Label>
              <Input id="edit-mat" required value={material} onChange={(e) => setMaterial(e.target.value)} />
            </div>
            <div className="space-y-1">
              <Label htmlFor="edit-spec">المواصفة</Label>
              <Input id="edit-spec" value={spec} onChange={(e) => setSpec(e.target.value)} />
            </div>
            <div className="space-y-1">
              <Label htmlFor="edit-party">{data.kind === "import" ? "المورّد" : "العميل"}</Label>
              <Input id="edit-party" value={party} onChange={(e) => setParty(e.target.value)} />
            </div>
            <div className="grid grid-cols-2 gap-2">
              <div className="space-y-1">
                <Label htmlFor="edit-driver">السائق</Label>
                <Input id="edit-driver" value={driver} onChange={(e) => setDriver(e.target.value)} />
              </div>
              <div className="space-y-1">
                <Label htmlFor="edit-vehicle">المركبة</Label>
                <Input id="edit-vehicle" value={vehicle} onChange={(e) => setVehicle(e.target.value)} />
              </div>
            </div>
            <div className="space-y-1">
              <Label htmlFor="edit-notes">ملاحظات</Label>
              <Textarea id="edit-notes" rows={2} value={notes} onChange={(e) => setNotes(e.target.value)} />
            </div>
            <div className="flex gap-2 pt-2">
              <Button type="submit" className="flex-1 gap-1.5" disabled={saveEdit.isPending}>
                {saveEdit.isPending ? <Loader2 className="size-4 animate-spin" /> : <Save className="size-4" />}
                حفظ التعديل
              </Button>
              <Button type="button" variant="outline" onClick={() => setEditing(false)}>
                <X className="size-4" />
                إلغاء
              </Button>
            </div>
          </form>
        ) : (
          <div className="space-y-4">
            <QrTicket
              code={data.qr_code}
              title={data.stock_class === "scrap" ? "بطاقة هالك" : data.kind === "import" ? "بطاقة وارد" : "بطاقة صادر"}
              lines={[
                { label: "نوع الحركة", value: data.stock_class === "scrap" ? "هالك" : data.kind === "import" ? "وارد" : "صادر" },
                { label: "المادة", value: data.material },
                ...specDetails(data.material, data.material_spec),
                { label: "الوزن الإجمالي للحركة", value: `${Number(data.weight).toLocaleString("en-GB")} كغ` },
                { label: "العميل / المورّد", value: data.party_name || "—" },
                ...(data.driver_name ? [{ label: "السائق", value: data.driver_name }] : []),
                ...(data.vehicle_number ? [{ label: "رقم المركبة", value: data.vehicle_number }] : []),
                { label: "المستودع", value: warehouses.find((w) => w.id === data.warehouse_id)?.name ?? "—" },
                { label: "مسجل الحركة", value: data.created_by_name || "—" },
                { label: "التاريخ", value: new Date(data.created_at).toLocaleString("en-GB") },
                { label: "الملاحظات", value: data.notes || "—" },
              ]}
            />

            {photoUrl ? (
              <div className="space-y-1.5 rounded-md border border-border p-3">
                <p className="text-xs font-bold text-muted-foreground">صورة الوزن (اضغط للفتح بالحجم الكامل)</p>
                <a href={photoUrl} target="_blank" rel="noreferrer" className="block">
                  <img src={photoUrl} alt="صورة الوزن" className="max-h-56 w-full rounded-md object-cover" />
                </a>
              </div>
            ) : null}

            {canEdit ? (
              <Button type="button" variant="outline" className="w-full gap-2" onClick={startEdit}>
                <Edit3 className="size-4" />
                {staff?.role === "keeper"
                  ? `تعديل البيانات (متبقي ${remainingMinutes} دقيقة)`
                  : "تعديل بيانات الحركة"}
              </Button>
            ) : showExpiredNotice ? (
              <p className="flex items-center gap-2 rounded-md bg-secondary px-3 py-2 text-xs text-muted-foreground">
                <Lock className="size-3.5 shrink-0" />
                انتهت مهلة التعديل (30 دقيقة) — لتعديل هذه الحركة تواصل مع المعدّل أو الإدارة.
              </p>
            ) : null}
          </div>
        )}
      </DialogContent>
    </Dialog>
  );
}
