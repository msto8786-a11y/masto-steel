import { useEffect, useMemo, useState } from "react";
import { createFileRoute, notFound } from "@tanstack/react-router";
import { useMutation, useQuery } from "@tanstack/react-query";
import { Loader2, Save } from "lucide-react";
import { AppShell } from "@/components/AppShell";
import { AutoReturn } from "@/components/AutoReturn";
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
  invoice_number: string | null;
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
  const [invoiceNo, setInvoiceNo] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [saved, setSaved] = useState<Saved | null>(null);

  // للصادرات: جلب المتوفر فعلياً في المخزون (رصيد موجب) لتعبئة القوائم
  const { data: stockRows = [] } = useQuery({
    queryKey: ["export-stock"],
    enabled: !isImport,
    queryFn: async () => {
      const { data, error } = await supabase
        .from("movements")
        .select("kind, weight, material, material_spec, stock_class, source_movement_id")
        .limit(5000);
      if (error) throw error;
      return data as { kind: string; weight: number; material: string; material_spec: string | null; stock_class: string; source_movement_id: string | null }[];
    },
  });

  const stockOptions = useMemo(() => {
    const map = new Map<string, number>();
    for (const r of stockRows) {
      const spec = (r.material_spec ?? "").trim();
      const key = `${r.material.trim()}|${spec}`;
      map.set(key, (map.get(key) ?? 0) + (r.kind === "import" ? Number(r.weight) : -Number(r.weight)));
    }
    const materials = new Set<string>();
    const specsByMaterial = new Map<string, Set<string>>();
    for (const [key, bal] of map) {
      if (bal <= 0.001) continue;
      const [mat = "", spec = ""] = key.split("|");
      materials.add(mat);
      if (spec) {
        if (!specsByMaterial.has(mat)) specsByMaterial.set(mat, new Set());
        specsByMaterial.get(mat)!.add(spec);
      }
    }
    return {
      materials: [...materials].sort((a, b) => a.localeCompare(b, "ar")),
      specs: material ? [...(specsByMaterial.get(material) ?? [])].sort((a, b) => a.localeCompare(b, "ar")) : [],
    };
  }, [stockRows, material]);

  const save = useMutation({
    mutationFn: async () => {
      if (!staff) throw new Error("الجلسة غير صالحة");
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
          invoice_number: invoiceNo.trim() || null,
          created_by: staff.id,
          created_by_name: staff.name,
        })
        .select("qr_code, invoice_number, weight, material, material_spec, ownership, created_at")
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
      setInvoiceNo("");
    },
    onError: (e: Error) => setError(e.message || "تعذر الحفظ"),
  });

  function submit(e: React.FormEvent) {
    e.preventDefault();
    setError(null);
    if (!weight || Number(weight) <= 0) return setError("أدخل وزناً صحيحاً");
    if (!material) return setError("اختر نوع المادة");
    if (ownership === "trust" && !party) return setError("اختر صاحب الأمانة");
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
                  onClick={() => { setOwnership(o.v); setParty(""); }}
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

          {isImport ? (
            <>
              <OptionSelect table="materials" label="نوع المادة" value={material} onChange={(v) => { setMaterial(v); setSpec(""); }} />
              <DimsInput isCoil={/رول|روله|لفة/.test(material)} onChange={setSpec} resetKey={material + (saved?.qr_code ?? "")} />
            </>
          ) : (
            <>
              <div className="space-y-1.5">
                <Label>نوع المادة (من المخزون المتوفر)</Label>
                <select
                  value={material}
                  onChange={(e) => { setMaterial(e.target.value); setSpec(""); }}
                  className="h-10 w-full rounded-md border border-input bg-secondary px-3 text-sm text-foreground outline-none focus-visible:ring-2 focus-visible:ring-ring"
                >
                  <option value="">— اختر —</option>
                  {stockOptions.materials.map((m) => (
                    <option key={m} value={m}>{m}</option>
                  ))}
                </select>
                {stockOptions.materials.length === 0 ? (
                  <p className="text-xs text-muted-foreground">لا يوجد رصيد متوفر في المخزون حالياً.</p>
                ) : null}
              </div>
              <div className="space-y-1.5">
                <Label>مواصفات المادة (من المخزون المتوفر)</Label>
                <select
                  value={spec}
                  disabled={!material}
                  onChange={(e) => setSpec(e.target.value)}
                  className="h-10 w-full rounded-md border border-input bg-secondary px-3 text-sm text-foreground outline-none focus-visible:ring-2 focus-visible:ring-ring disabled:opacity-50"
                >
                  <option value="">{material ? "— اختر —" : "— اختر نوع المادة أولاً —"}</option>
                  {stockOptions.specs.map((s) => (
                    <option key={s} value={s}>{s}</option>
                  ))}
                </select>
              </div>
            </>
          )}

          <div className="space-y-1.5">
            <Label htmlFor="invoiceNo">رقم الفاتورة (اختياري)</Label>
            <Input id="invoiceNo" value={invoiceNo} onChange={(e) => setInvoiceNo(e.target.value)} maxLength={40} />
          </div>

          {ownership === "trust" ? (
            <OptionSelect table="trust_owners" label="صاحب الأمانة" value={party} onChange={setParty} />
          ) : (
            <div className="space-y-1.5">
              <Label htmlFor="party">
                {isImport ? "المورّد" : "العميل / الجهة المستلمة"} (اختياري)
              </Label>
              <Input id="party" value={party} onChange={(e) => setParty(e.target.value)} maxLength={120} />
            </div>
          )}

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
          <AutoReturn active={!!saved} />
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
                { label: "رقم الفاتورة", value: saved.invoice_number ?? "—" },
                { label: "المادة", value: saved.material },
                { label: "المواصفة", value: saved.material_spec ?? "—" },
                { label: "الوزن", value: `${Number(saved.weight).toLocaleString("ar-EG")} كغ` },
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

const norm = (v: string) => {
  const n = Number(v.replace(",", "."));
  return Number.isFinite(n) && n > 0 ? String(n) : "";
};

/** Dimension inputs: coil = سماكة×عرض, others = سماكة×عرض×طول. Normalized so identical sizes group in stock. */
function DimsInput({ isCoil, onChange, resetKey }: { isCoil: boolean; onChange: (v: string) => void; resetKey: string }) {
  const [d, setD] = useState({ t: "", w: "", l: "" });
  useEffect(() => { setD({ t: "", w: "", l: "" }); onChange(""); }, [resetKey]); // eslint-disable-line react-hooks/exhaustive-deps
  function update(k: "t" | "w" | "l", v: string) {
    const next = { ...d, [k]: v };
    setD(next);
    const parts = [norm(next.t), norm(next.w), ...(isCoil ? [] : [norm(next.l)])].filter(Boolean);
    onChange(parts.join("×"));
  }
  const fields = [
    { k: "t" as const, l: "السماكة" },
    { k: "w" as const, l: "العرض" },
    ...(isCoil ? [] : [{ k: "l" as const, l: "الطول" }]),
  ];
  return (
    <div className="space-y-1.5">
      <Label>المواصفات {isCoil ? "(سماكة × عرض)" : "(سماكة × عرض × طول)"}</Label>
      <div className={`grid gap-2 ${isCoil ? "grid-cols-2" : "grid-cols-3"}`}>
        {fields.map((f) => (
          <div key={f.k} className="space-y-1">
            <span className="text-xs text-muted-foreground">{f.l}</span>
            <Input inputMode="decimal" value={d[f.k]} onChange={(e) => update(f.k, e.target.value)} placeholder="0" />
          </div>
        ))}
      </div>
    </div>
  );
}
