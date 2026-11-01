import { useEffect, useMemo, useState } from "react";
import { createFileRoute, notFound } from "@tanstack/react-router";
import { useMutation, useQuery } from "@tanstack/react-query";
import { Loader2, Save } from "lucide-react";
import { AppShell } from "@/components/AppShell";
import { OptionSelect } from "@/components/OptionSelect";
import { QrTicket } from "@/components/QrTicket";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { supabase } from "@/integrations/supabase/client";
import { useCurrentStaff } from "@/lib/session";
import { avgPieceWeight, suggestedWeight } from "@/lib/inventory";
import { RolledTrustExport } from "@/components/RolledTrustExport";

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
  item_count: number;
};

function MovementPage() {
  const { kind } = Route.useParams();
  const isImport = kind === "import";
  const { data: staff, refetch: refetchStaff } = useCurrentStaff();

  const [ownership, setOwnership] = useState<"owned" | "trust">("owned");
  const [weight, setWeight] = useState("");
  const [material, setMaterial] = useState("");
  const [spec, setSpec] = useState("");
  const [party, setParty] = useState("");
  const [notes, setNotes] = useState("");
  const [count, setCount] = useState("");
  const [weightTouched, setWeightTouched] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [saved, setSaved] = useState<Saved | null>(null);

  // للصادرات: جلب المتوفر فعلياً في المخزون (رصيد موجب) لتعبئة القوائم
  const { data: stockRows = [] } = useQuery({
    queryKey: ["export-stock"],
    enabled: !isImport,
    queryFn: async () => {
      const { data, error } = await supabase
        .from("movements")
        .select("kind, weight, material, material_spec, stock_class, source_movement_id, item_count")
        .limit(5000);
      if (error) throw error;
      return data as { kind: string; weight: number; material: string; material_spec: string | null; stock_class: string; source_movement_id: string | null; item_count: number }[];
    },
  });

  const stockOptions = useMemo(() => {
    const map = new Map<string, number>();
    const counts = new Map<string, { inC: number; outC: number }>();
    const inW = new Map<string, number>();
    for (const r of stockRows) {
      const spec = (r.material_spec ?? "").trim();
      const key = `${r.material.trim()}|${spec}`;
      map.set(key, (map.get(key) ?? 0) + (r.kind === "import" ? Number(r.weight) : -Number(r.weight)));
      const c = counts.get(key) ?? { inC: 0, outC: 0 };
      if (r.kind === "import") {
        c.inC += r.item_count ?? 0;
        inW.set(key, (inW.get(key) ?? 0) + Number(r.weight));
      } else c.outC += r.item_count ?? 0;
      counts.set(key, c);
    }
    const materials = new Set<string>();
    const specsByMaterial = new Map<string, Set<string>>();
    for (const [key, bal] of map) {
      if (bal <= 0.001) continue;
      const [mat = "", spec = ""] = key.split("|");
      materials.add(mat);
      if (spec) {
        if (!specsByMaterial.has(mat)) specsByMaterial.set(mat, new Set());
        specsByMaterial.get(mat)?.add(spec);
      }
    }
    return {
      materials: [...materials].sort((a, b) => a.localeCompare(b, "ar")),
      specs: material ? [...(specsByMaterial.get(material) ?? [])].sort((a, b) => a.localeCompare(b, "ar")) : [],
      weightOf: (k: string) => map.get(k) ?? 0,
      countOf: (k: string) => { const c = counts.get(k); return c && c.inC > 0 ? Math.max(0, c.inC - c.outC) : null; },
      avgOf: (k: string) => avgPieceWeight(inW.get(k) ?? 0, counts.get(k)?.inC ?? 0),
    };
  }, [stockRows, material]);

  const isCoil = /رول|روله|لفة/.test(material);
  const isSheet = !isCoil && (spec.split("×").length === 3);
  const stockKey = `${material.trim()}|${spec.trim()}`;
  const availCount = !isImport && material && spec ? stockOptions.countOf(stockKey) : null;
  const availWeight = !isImport && material && spec ? stockOptions.weightOf(stockKey) : 0;
  const avgPiece = !isImport && material && spec ? stockOptions.avgOf(stockKey) : null;
  const suggested = suggestedWeight(count, avgPiece);

  // عدد القطع يقترح الوزن من متوسط وزن القطعة في المخزون، والمستخدم يعدّله من الميزان.
  useEffect(() => {
    if (weightTouched || suggested === null) return;
    setWeight(String(suggested));
  }, [suggested, weightTouched]);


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
      const { data, error: insErr } = await supabase
        .from("movements")
        .insert({
          kind: isImport ? "import" : "export",
          ownership,
          weight: Number(weight),
          stock_class: isSheet ? "sheets" : "standard",
          item_count: count && Number(count) > 0 ? Math.floor(Number(count)) : 0,
          material,
          material_spec: spec || null,
          party_name: party || null,
          notes: notes || null,
          created_by: staffNow.id,
          created_by_name: staffNow.name,
        })
        .select("qr_code, weight, material, material_spec, ownership, created_at, item_count")
        .single();
      if (insErr) throw insErr;
      return data as Saved;
    },
    onSuccess: (data) => {
      setSaved(data);
      setWeight("");
      setWeightTouched(false);
      setSpec("");
      setParty("");
      setNotes("");
      setCount("");
    },
    onError: (e: Error) => setError(e.message || "تعذر الحفظ"),
  });

  function submit(e: React.FormEvent) {
    e.preventDefault();
    setError(null);
    if (!weight || Number(weight) <= 0) return setError("أدخل وزناً صحيحاً");
    if (!material) return setError("اختر نوع المادة");
    if (!spec) return setError("أكمل السماكة والعرض" + (/رول|روله|لفة/.test(material) ? "" : " والطول"));
    if (ownership === "trust" && !party) return setError("اختر صاحب الأمانة");
    if (!isImport && availCount !== null && Number(count) > availCount) return setError(`العدد أكبر من المتوفر (${availCount} قطعة)`);
    if (!isImport && Number(weight) > availWeight + 0.001) return setError(`الوزن أكبر من المتوفر (${availWeight.toLocaleString("ar-EG")} كغ)`);
    save.mutate();
  }

  return (
    <AppShell
      title={isImport ? "الواردات" : "الصادرات"}
      subtitle={isImport ? "تسجيل وارد جديد" : "تسجيل صادر جديد"}
      backTo="/dashboard"
    >
      {!isImport ? <div className="mb-5"><RolledTrustExport /></div> : null}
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
                <Button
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
                </Button>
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
              onChange={(e) => { setWeight(e.target.value); setWeightTouched(true); }}
              placeholder="0.00"
            />
          </div>

          {isImport ? (
            <>
              <OptionSelect table="materials" label="نوع المادة" value={material} onChange={(v) => { setMaterial(v); setSpec(""); setCount(""); }} />
              <DimsInput isCoil={/رول|روله|لفة/.test(material)} onChange={setSpec} resetKey={material + (saved?.qr_code ?? "")} />
            </>
          ) : (
            <>
              <div className="space-y-1.5">
                <Label>نوع المادة (من المخزون المتوفر)</Label>
                <select
                  value={material}
                  onChange={(e) => { setMaterial(e.target.value); setSpec(""); setCount(""); }}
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
              <DimsInput isCoil={/رول|روله|لفة/.test(material)} onChange={setSpec} resetKey={material + (saved?.qr_code ?? "")} />
            </>
          )}

          {!isCoil && material ? (
            <div className="space-y-1.5">
              <Label htmlFor="count">عدد القطع</Label>
              <Input id="count" type="number" min="0" step="1" inputMode="numeric" value={count} onChange={(e) => setCount(e.target.value)} placeholder="اتركه فارغاً أو 0 إذا العدد غير معروف" />
              {!isImport && material && spec ? (
                <p className="text-xs text-muted-foreground">المتوفر: {availCount !== null ? `${availCount} قطعة` : "- (غير معدود)"} / {availWeight.toLocaleString("ar-EG")} كغ</p>
              ) : null}
              {suggested !== null ? (
                <p className="text-xs text-primary">متوسط وزن القطعة {Math.round((avgPiece ?? 0) * 100) / 100} كغ — الوزن المقترح {suggested.toLocaleString("ar-EG")} كغ، وعدّله من الميزان عند الحاجة.</p>
              ) : null}
            </div>
          ) : null}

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
            <Textarea id="notes" value={notes} onChange={(e) => setNotes(e.target.value)} maxLength={1000} rows={1} className="min-h-10 resize-y" />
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
                { label: "العدد", value: saved.item_count ? String(saved.item_count) : "-" },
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
    const parts = [norm(next.t), norm(next.w), ...(isCoil ? [] : [norm(next.l)])];
    onChange(parts.every(Boolean) ? parts.join("×") : "");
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
