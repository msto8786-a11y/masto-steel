import { useMemo, useRef, useState } from "react";
import { createFileRoute, notFound } from "@tanstack/react-router";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Camera, Loader2, Save, Trash2 } from "lucide-react";
import { AppShell } from "@/components/AppShell";
import { CatalogPicker } from "@/components/CatalogPicker";
import { DirectorySelect } from "@/components/DirectorySelect";
import { QrTicket } from "@/components/QrTicket";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { supabase } from "@/integrations/supabase/client";
import { useCurrentStaff } from "@/lib/session";
import { toast } from "sonner";
import { requireRoleHome } from "@/lib/role-guard";
import { inventoryCategory, displaySpec } from "@/lib/catalog";
import { groupInventory, type InvRow } from "@/lib/inventory";

export const Route = createFileRoute("/_authenticated/movement/$kind")({
  head: ({ params }) => {
    const isImport = params.kind === "import";
    const title = isImport ? "تسجيل وارد | مسطو ستيل" : "تسجيل صادر | مسطو ستيل";
    const desc = isImport
      ? "تسجيل وارد جديد بالوزن ونوع المادة والمواصفة مع توليد رمز QR وطباعة البطاقة."
      : "تسجيل صادر جديد بالوزن ونوع المادة والمواصفة مع توليد رمز QR وطباعة البطاقة.";
    return {
      meta: [
        { title },
        { name: "description", content: desc },
        { property: "og:title", content: title },
        { property: "og:description", content: desc },
        { property: "og:type", content: "website" },
        { name: "twitter:card", content: "summary_large_image" },
      ],
    };
  },
  beforeLoad: async ({ params }) => {
    if (params.kind !== "import" && params.kind !== "export") throw notFound();
    await requireRoleHome("keeper");
  },
  component: MovementPage,
});

type Saved = {
  qr_code: string;
  weight: number;
  material: string;
  material_spec: string | null;
  ownership: string;
  created_at: string;
  item_count: number;
};

type StockChoice = {
  key: string;
  category: string;
  material: string;
  spec: string;
  stockClass: string;
  balance: number;
  label: string;
};

function MovementPage() {
  const { kind } = Route.useParams();
  const isImport = kind === "import";
  const qc = useQueryClient();
  const { data: staff, refetch: refetchStaff } = useCurrentStaff();

  const [weight, setWeight] = useState("");
  const [material, setMaterial] = useState("");
  const [dims, setDims] = useState("");
  const [exportCategory, setExportCategory] = useState("");
  const [exportKey, setExportKey] = useState("");
  const [party, setParty] = useState("");
  const [driver, setDriver] = useState("");
  const [vehicle, setVehicle] = useState("");
  const [notes, setNotes] = useState("");
  const [photoFile, setPhotoFile] = useState<File | null>(null);
  const [photoPreview, setPhotoPreview] = useState<string | null>(null);
  const fileRef = useRef<HTMLInputElement | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [saved, setSaved] = useState<Saved | null>(null);

  const requireWeightPhoto = staff?.role !== "admin";

  // للصادرات: جلب المتوفر فعلياً في المخزون باستخدام نفس دالة groupInventory الدقيقة
  const { data: stockRows = [] } = useQuery({
    queryKey: ["export-stock"],
    enabled: !isImport,
    queryFn: async () => {
      const { data, error } = await supabase
        .from("movements")
        .select(
          "id, created_at, kind, ownership, weight, material, material_spec, party_name, qr_code, warehouse_id, stock_class, item_count, notes, rolling_job_id, source_movement_id",
        )
        .neq("stock_class", "scrap")
        .limit(5000);
      if (error) throw error;
      return data as InvRow[];
    },
  });

  const stockOptions = useMemo(() => {
    const groups = groupInventory(stockRows, {
      wh: staff?.warehouse_id ?? "all",
    }).filter((g) => g.balW > 0.001);

    const choices: StockChoice[] = groups.map((g) => {
      const stockClass = g.key.split("|").pop() || "standard";
      const category = inventoryCategory({ material: g.material, stock_class: stockClass });
      const formatted = displaySpec(g.material, g.spec) || g.spec || "—";
      const label =
        stockClass === "sheets" && !g.material.includes("لوح")
          ? `لوح (${g.material}) · ${formatted}`
          : `${g.material} · ${formatted}`;
      return {
        key: g.key,
        category,
        material: g.material,
        spec: g.spec,
        stockClass,
        balance: g.balW,
        label,
      };
    });

    const categories = [...new Set(choices.map((c) => c.category))].sort((a, b) => a.localeCompare(b, "ar"));
    const inCategory = exportCategory
      ? choices.filter((c) => c.category === exportCategory).sort((a, b) => b.balance - a.balance)
      : [];
    const selected = inCategory.find((c) => c.key === exportKey) ?? null;
    return { categories, inCategory, selected };
  }, [stockRows, staff?.warehouse_id, exportCategory, exportKey]);

  const importCategory = inventoryCategory({ material, stock_class: "standard" });
  const importStockClass = importCategory === "لوح حديد" ? "sheets" : "standard";
  const availWeight = !isImport ? (stockOptions.selected?.balance ?? 0) : 0;

  function onPhotoSelected(file: File | null) {
    if (photoPreview) URL.revokeObjectURL(photoPreview);
    setPhotoFile(file);
    setPhotoPreview(file ? URL.createObjectURL(file) : null);
  }

  const save = useMutation({
    mutationFn: async () => {
      let current = staff;
      if (!current) {
        await supabase.auth.refreshSession();
        const res = await refetchStaff();
        current = res.data ?? undefined;
      }
      if (!current) {
        window.location.href = "/";
        throw new Error("انتهت الجلسة، يرجى تسجيل الدخول مجدداً");
      }
      const staffNow = current;

      let uploadedPath: string | null = null;
      if (photoFile) {
        const ext = (photoFile.name.split(".").pop() || "jpg").replace(/[^a-zA-Z0-9]/g, "") || "jpg";
        const wh = staffNow.warehouse_id || "global";
        const objectPath = `weights/${wh}/${crypto.randomUUID()}.${ext}`;
        const { error: upErr } = await supabase.storage
          .from("warehouse")
          .upload(objectPath, photoFile, { contentType: photoFile.type || "image/jpeg", upsert: true });
        if (upErr) throw new Error(`تعذر رفع صورة الوزن: ${upErr.message}`);
        uploadedPath = objectPath;
      }

      const finalMaterial = isImport ? material : stockOptions.selected!.material;
      const finalSpec = isImport ? dims || null : stockOptions.selected!.spec || null;
      const finalStockClass = isImport ? importStockClass : stockOptions.selected!.stockClass;

      const { data, error: insErr } = await (supabase as any)
        .from("movements")
        .insert({
          kind: isImport ? "import" : "export",
          ownership: "owned",
          weight: Number(weight),
          stock_class: finalStockClass,
          item_count: 0,
          material: finalMaterial,
          material_spec: finalSpec,
          party_name: party || null,
          driver_name: driver.trim() || null,
          vehicle_number: vehicle.trim() || null,
          notes: notes || null,
          image_url: uploadedPath,
          created_by: staffNow.id,
          created_by_name: staffNow.name,
        })
        .select("qr_code, weight, material, material_spec, ownership, created_at, item_count")
        .single();
      if (insErr) throw insErr;
      return data as Saved;
    },
    onSuccess: (data) => {
      if (isImport) setSaved(data);
      else toast.success(`تم حفظ الصادر ${data.qr_code} وخصمه من الرصيد`);
      setWeight("");
      setDims("");
      setExportKey("");
      setParty("");
      setDriver("");
      setVehicle("");
      setNotes("");
      onPhotoSelected(null);
      if (fileRef.current) fileRef.current.value = "";
      for (const key of ["inventory", "export-stock", "ledger", "movements", "acc-movements"]) {
        qc.invalidateQueries({ queryKey: [key] });
      }
    },
    onError: (e: Error) => setError(e.message || "تعذر الحفظ"),
  });

  function submit(e: React.FormEvent) {
    e.preventDefault();
    setError(null);
    if (!weight || Number(weight) <= 0) return setError("أدخل وزناً صحيحاً");
    if (isImport) {
      if (!material) return setError("اختر نوع المادة");
      if (!dims) return setError("أكمل اختيار كل المواصفات");
    } else {
      if (!exportCategory) return setError("اختر نوع المادة من المخزون المتوفر");
      if (!stockOptions.selected) return setError("اختر المواصفة المتوفرة");
      if (Number(weight) > availWeight + 0.001) {
        return setError(`الوزن أكبر من المتوفر (${availWeight.toLocaleString("en-GB")} كغ)`);
      }
    }
    if (requireWeightPhoto && !photoFile) {
      return setError("تصوير أو إرفاق صورة الوزن إجباري قبل الحفظ");
    }
    if (isImport && !party.trim()) return setError("اسم المورّد إلزامي في الوارد");
    if (!isImport && !party.trim()) return setError("اسم العميل إلزامي في الصادر");
    if (!driver.trim()) return setError("اسم السائق إلزامي");
    if (!vehicle.trim()) return setError("رقم المركبة / السيارة إلزامي");
    save.mutate();
  }

  return (
    <AppShell
      title={isImport ? "الواردات" : "الصادرات"}
      subtitle={isImport ? "تسجيل وارد جديد" : "تسجيل صادر جديد"}
      backTo="/dashboard"
    >
      <div className="grid gap-5 lg:grid-cols-[1fr_360px]">
        <form onSubmit={submit} className="panel space-y-4 p-5">
          <div className="space-y-1.5">
            <Label htmlFor="weight">الوزن (كغ)</Label>
            <Input
              id="weight"
              type="number"
              step="0.01"
              min="0"
              value={weight}
              onChange={(e) => setWeight(e.target.value)}
              placeholder="0.00"
            />
          </div>

          {isImport ? (
            <CatalogPicker material={material} onMaterial={setMaterial} onSpec={setDims} resetKey={saved?.qr_code ?? ""} />
          ) : (
            <>
              <div className="space-y-1.5">
                <Label>نوع المادة (من المخزون المتوفر)</Label>
                <select
                  value={exportCategory}
                  onChange={(e) => {
                    setExportCategory(e.target.value);
                    setExportKey("");
                  }}
                  className="h-10 w-full rounded-md border border-input bg-secondary px-3 text-sm text-foreground outline-none focus-visible:ring-2 focus-visible:ring-ring"
                >
                  <option value="">— اختر —</option>
                  {stockOptions.categories.map((c) => (
                    <option key={c} value={c}>
                      {c}
                    </option>
                  ))}
                </select>
                {stockOptions.categories.length === 0 ? (
                  <p className="text-xs text-muted-foreground">لا يوجد رصيد متوفر في المخزون حالياً.</p>
                ) : null}
              </div>
              {exportCategory ? (
                <div className="space-y-1.5">
                  <Label>المواصفة (من المتوفر)</Label>
                  <select
                    value={exportKey}
                    onChange={(e) => setExportKey(e.target.value)}
                    className="h-10 w-full rounded-md border border-input bg-secondary px-3 text-sm text-foreground outline-none focus-visible:ring-2 focus-visible:ring-ring"
                  >
                    <option value="">— اختر —</option>
                    {stockOptions.inCategory.map((c) => (
                      <option key={c.key} value={c.key}>
                        {c.label} — ({c.balance.toLocaleString("en-GB")} كغ)
                      </option>
                    ))}
                  </select>
                </div>
              ) : null}
            </>
          )}

          {!isImport && stockOptions.selected ? (
            <p className="rounded-md bg-secondary/70 px-3 py-2 text-xs font-semibold text-primary">
              المتوفر ({stockOptions.selected.stockClass === "sheets" ? "ألواح" : "قياسي"}): {availWeight.toLocaleString("en-GB")} كغ
            </p>
          ) : null}

          <div className="space-y-2 rounded-md border border-border p-3">
            <div className="flex items-center justify-between gap-2">
              <Label htmlFor="weight-photo" className="flex items-center gap-1.5 font-bold">
                <Camera className="size-4 text-primary" />
                {requireWeightPhoto ? "صورة الوزن (إجباري) *" : "صورة الوزن (اختياري)"}
              </Label>
              {photoFile ? (
                <Button
                  type="button"
                  variant="ghost"
                  size="sm"
                  className="h-7 gap-1 text-destructive"
                  onClick={() => {
                    onPhotoSelected(null);
                    if (fileRef.current) fileRef.current.value = "";
                  }}
                >
                  <Trash2 className="size-3.5" />
                  إزالة
                </Button>
              ) : null}
            </div>
            <Input
              ref={fileRef}
              id="weight-photo"
              type="file"
              accept="image/*"
              capture="environment"
              onChange={(e) => onPhotoSelected(e.target.files?.[0] ?? null)}
            />
            {photoPreview ? (
              <img
                src={photoPreview}
                alt="معاينة صورة الوزن"
                className="max-h-44 w-full rounded-md border border-border object-cover"
              />
            ) : (
              <p className="text-xs text-muted-foreground">التقط صورة للميزان/الوزن أو أرفق صورة من الجهاز.</p>
            )}
          </div>

          <DirectorySelect
            id="party"
            kind={isImport ? "supplier" : "customer"}
            label={isImport ? "اسم المورّد" : "العميل / الجهة المستلمة"}
            value={party}
            onChange={setParty}
            required
          />

          <div className="grid gap-3 sm:grid-cols-2">
            <DirectorySelect
              id="driver"
              kind="driver"
              label="اسم السائق"
              value={driver}
              onChange={setDriver}
              required
            />
            <DirectorySelect
              id="vehicle"
              kind="vehicle"
              label="رقم المركبة / السيارة"
              value={vehicle}
              onChange={setVehicle}
              required
            />
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="notes">ملاحظات</Label>
            <Textarea id="notes" value={notes} onChange={(e) => setNotes(e.target.value)} maxLength={1000} rows={1} className="min-h-10 resize-y" />
          </div>

          {error ? (
            <p className="rounded-md border border-destructive/40 bg-destructive/10 px-3 py-2 text-sm">{error}</p>
          ) : null}

          <Button type="submit" className="w-full gap-2" disabled={save.isPending}>
            {save.isPending ? <Loader2 className="size-4 animate-spin" /> : <Save className="size-4" />}
            {isImport ? "حفظ وإصدار رمز QR" : "حفظ الصادر"}
          </Button>
          <p className="text-center text-xs text-muted-foreground">
            يُحفظ في قاعدة البيانات ويُرسل تلقائياً إلى واجهة المحاسبة (سجل الحركات).
          </p>
        </form>

        <div>
          {saved ? (
            <QrTicket
              code={saved.qr_code}
              title={isImport ? "بطاقة وارد" : "بطاقة صادر"}
              lines={[
                { label: "المادة", value: saved.material },
                { label: "المواصفة", value: displaySpec(saved.material, saved.material_spec) || "—" },
                { label: "الوزن", value: `${Number(saved.weight).toLocaleString("en-GB")} كغ` },
              ]}
            />
          ) : (
            <div className="panel flex h-full min-h-48 items-center justify-center p-6 text-center text-sm text-muted-foreground">
              {isImport ? "بعد الحفظ سيظهر رمز QR التسلسلي هنا مع أمر الطباعة الحرارية." : "يُحفظ الصادر مباشرة دون بطاقة."}
            </div>
          )}
        </div>
      </div>
    </AppShell>
  );
}

