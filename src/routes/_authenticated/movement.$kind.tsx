import { useState } from "react";
import { createFileRoute, notFound } from "@tanstack/react-router";
import { useMutation } from "@tanstack/react-query";
import { Camera, Loader2, Save } from "lucide-react";
import { AppShell } from "@/components/AppShell";
import { OptionSelect } from "@/components/OptionSelect";
import { QrTicket } from "@/components/QrTicket";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { supabase } from "@/integrations/supabase/client";
import { useCurrentStaff } from "@/lib/session";

export const Route = createFileRoute("/_authenticated/movement/$kind")({
  head: ({ params }) => {
    const isImport = params.kind === "import";
    const title = isImport ? "تسجيل وارد | ماستو ستيل" : "تسجيل صادر | ماستو ستيل";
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
  beforeLoad: ({ params }) => {
    if (params.kind !== "import" && params.kind !== "export") throw notFound();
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
};

function MovementPage() {
  const { kind } = Route.useParams();
  const isImport = kind === "import";
  const { data: staff } = useCurrentStaff();

  const [ownership, setOwnership] = useState<"owned" | "trust">("owned");
  const [weight, setWeight] = useState("");
  const [material, setMaterial] = useState("");
  const [spec, setSpec] = useState("");
  const [party, setParty] = useState("");
  const [notes, setNotes] = useState("");
  const [file, setFile] = useState<File | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [saved, setSaved] = useState<Saved | null>(null);

  const save = useMutation({
    mutationFn: async () => {
      if (!staff) throw new Error("الجلسة غير صالحة");
      let imagePath: string | null = null;
      if (file) {
        const path = `${kind}/${crypto.randomUUID()}-${file.name.replace(/[^\w.-]/g, "_")}`;
        const { error: upErr } = await supabase.storage.from("warehouse").upload(path, file);
        if (upErr) throw upErr;
        imagePath = path;
      }
      const { data, error: insErr } = await supabase
        .from("movements")
        .insert({
          kind: isImport ? "import" : "export",
          ownership,
          weight: Number(weight),
          material,
          material_spec: spec || null,
          party_name: party || null,
          notes: notes || null,
          image_url: imagePath,
          created_by: staff.id,
          created_by_name: staff.name,
        })
        .select("qr_code, weight, material, material_spec, ownership, created_at")
        .single();
      if (insErr) throw insErr;
      return data as Saved;
    },
    onSuccess: (data) => {
      setSaved(data);
      setWeight("");
      setSpec("");
      setParty("");
      setNotes("");
      setFile(null);
    },
    onError: (e: Error) => setError(e.message || "تعذر الحفظ"),
  });

  function submit(e: React.FormEvent) {
    e.preventDefault();
    setError(null);
    if (!weight || Number(weight) <= 0) return setError("أدخل وزناً صحيحاً");
    if (!material) return setError("اختر نوع المادة");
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
            <Label>نوع الملكية</Label>
            <div className="grid grid-cols-2 gap-2">
              {(
                [
                  { v: "owned", l: "ضمن ملاك المحل" },
                  { v: "trust", l: "أمانة / خارج الملاك" },
                ] as const
              ).map((o) => (
                <button
                  key={o.v}
                  type="button"
                  onClick={() => setOwnership(o.v)}
                  className={`rounded-md border px-3 py-2.5 text-sm font-semibold transition-colors ${
                    ownership === o.v
                      ? "border-primary bg-primary text-primary-foreground"
                      : "border-border bg-secondary text-muted-foreground hover:text-foreground"
                  }`}
                >
                  {o.l}
                </button>
              ))}
            </div>
          </div>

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

          <OptionSelect table="materials" label="نوع المادة" value={material} onChange={setMaterial} />
          <OptionSelect table="material_specs" label="مواصفات المادة" value={spec} onChange={setSpec} />

          <div className="space-y-1.5">
            <Label htmlFor="party">
              {isImport ? "المورّد / صاحب الأمانة" : "العميل / الجهة المستلمة"} (اختياري)
            </Label>
            <Input id="party" value={party} onChange={(e) => setParty(e.target.value)} maxLength={120} />
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="photo">
              <Camera className="me-1 inline size-4 text-primary" />
              صورة (كاميرا أو ملف)
            </Label>
            <Input
              id="photo"
              type="file"
              accept="image/*"
              capture="environment"
              onChange={(e) => setFile(e.target.files?.[0] ?? null)}
              className="file:me-3 file:rounded file:border-0 file:bg-secondary file:px-2 file:py-1 file:text-foreground"
            />
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="notes">ملاحظات</Label>
            <Textarea id="notes" value={notes} onChange={(e) => setNotes(e.target.value)} maxLength={1000} rows={3} />
          </div>

          {error ? (
            <p className="rounded-md border border-destructive/40 bg-destructive/10 px-3 py-2 text-sm">{error}</p>
          ) : null}

          <Button type="submit" className="w-full gap-2" disabled={save.isPending}>
            {save.isPending ? <Loader2 className="size-4 animate-spin" /> : <Save className="size-4" />}
            حفظ وإصدار رمز QR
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
                { label: "المواصفة", value: saved.material_spec ?? "—" },
                { label: "الوزن", value: `${Number(saved.weight).toLocaleString("ar-EG")} كغ` },
                { label: "الملكية", value: saved.ownership === "owned" ? "ضمن الملاك" : "أمانة" },
                { label: "التاريخ", value: new Date(saved.created_at).toLocaleString("ar-EG") },
              ]}
            />
          ) : (
            <div className="panel flex h-full min-h-48 items-center justify-center p-6 text-center text-sm text-muted-foreground">
              بعد الحفظ سيظهر رمز QR التسلسلي هنا مع أمر الطباعة الحرارية.
            </div>
          )}
        </div>
      </div>
    </AppShell>
  );
}
