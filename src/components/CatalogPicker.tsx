import { useEffect, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Check, Plus } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { supabase } from "@/integrations/supabase/client";
import { buildSpec, categoryNames, cleanCategoryName, customCategory, findCategory, catalogOptions, validCatalogValue } from "@/lib/catalog";

const selectCls = "h-10 flex-1 min-w-0 rounded-md border border-input bg-secondary px-3 text-sm text-foreground outline-none focus-visible:ring-2 focus-visible:ring-ring";
const TAG = "catalog|"; // custom values live in material_specs as "catalog|<category>|<field>=<value>"

/** Category then one dropdown per field, each revealed after the previous is chosen. */
export function CatalogPicker({ material, onMaterial, onSpec, resetKey }: {
  material: string; onMaterial: (m: string) => void; onSpec: (s: string) => void; resetKey: string;
}) {
  const cat = findCategory(material) ?? (material ? customCategory(material) : undefined);
  const qc = useQueryClient();
  const [addingType, setAddingType] = useState(false);
  const [typeDraft, setTypeDraft] = useState("");
  const { data: added = [] } = useQuery({
    queryKey: ["materials", "names"],
    queryFn: async () => {
      const { data, error } = await supabase.from("materials").select("name").order("name");
      if (error) throw error;
      return (data ?? []).map((r) => r.name);
    },
  });
  const names = categoryNames(material ? [...added, material] : added);
  const addType = useMutation({
    mutationFn: async (raw: string) => {
      const name = cleanCategoryName(raw);
      if (!name) throw new Error("empty");
      if (!names.includes(name)) {
        const { error } = await supabase.from("materials").insert({ name });
        if (error && error.code !== "23505") throw error; // 23505: someone else added it first
      }
      return name;
    },
    onSuccess: (name) => { qc.invalidateQueries({ queryKey: ["materials"] }); onMaterial(name); setTypeDraft(""); setAddingType(false); },
  });
  const [values, setValues] = useState<Record<string, string>>({});
  useEffect(() => { setValues({}); onSpec(""); }, [material, resetKey]); // eslint-disable-line react-hooks/exhaustive-deps

  const { data: custom = [] } = useQuery({
    queryKey: ["material_specs", "catalog"],
    queryFn: async () => {
      const { data, error } = await supabase.from("material_specs").select("name").like("name", `${TAG}%`);
      if (error) throw error;
      return (data ?? []).map((r) => r.name as string);
    },
  });

  function set(key: string, v: string) {
    if (!cat) return;
    const idx = cat.fields.findIndex((f) => f.key === key);
    const next: Record<string, string> = {};
    cat.fields.forEach((f, i) => { if (i < idx) next[f.key] = values[f.key] ?? ""; });
    next[key] = v;
    setValues(next);
    onSpec(buildSpec(cat, next));
  }

  const visible = cat ? cat.fields.filter((_, i) => i === 0 || cat.fields.slice(0, i).every((f) => values[f.key])) : [];

  return (
    <div className="space-y-3">
      <div className="space-y-1.5">
        <Label htmlFor="catalog-category">الصنف</Label>
        <div className="flex gap-2">
          <select id="catalog-category" value={material} onChange={(e) => onMaterial(e.target.value)} className={selectCls}>
            <option value="">— اختر الصنف —</option>
            {names.map((n) => <option key={n} value={n}>{n}</option>)}
          </select>
          <Button type="button" variant="secondary" size="icon" className="shrink-0" aria-label="إضافة صنف جديد" onClick={() => setAddingType((a) => !a)}>
            <Plus className="size-4" />
          </Button>
        </div>
        {addingType ? (
          <div className="flex gap-2">
            <Input aria-label="اسم الصنف الجديد" value={typeDraft} onChange={(e) => setTypeDraft(e.target.value)} placeholder="اسم الصنف الجديد (يُحفظ مرة واحدة)" maxLength={60} />
            <Button type="button" size="icon" className="shrink-0" disabled={!cleanCategoryName(typeDraft) || addType.isPending} onClick={() => addType.mutate(typeDraft)} aria-label="حفظ الصنف">
              <Check className="size-4" />
            </Button>
          </div>
        ) : null}
        {addType.error ? <p className="text-xs text-destructive">تعذر حفظ الصنف</p> : null}
      </div>
      {cat && visible.map((f) => {
        const prefix = `${TAG}${cat.name}|${f.key}=`;
        const extra = custom.filter((n) => n.startsWith(prefix)).map((n) => n.slice(prefix.length));
        const opts = catalogOptions(cat, f, values, extra);
        return <FieldSelect key={cat.name + f.key} label={f.label} numeric={!!f.numeric} options={opts} value={values[f.key] ?? ""} onChange={(v) => set(f.key, v)} saveName={(v) => prefix + v} validate={(v) => validCatalogValue(cat.name, f, v, values)} />;
      })}
    </div>
  );
}

function FieldSelect({ label, options, value, onChange, numeric, saveName, validate }: {
  label: string; options: string[]; value: string; onChange: (v: string) => void; numeric?: boolean; saveName: (v: string) => string; validate: (v: string) => boolean;
}) {
  const qc = useQueryClient();
  const [adding, setAdding] = useState(false);
  const [draft, setDraft] = useState("");
  const add = useMutation({
    mutationFn: async (v: string) => {
      if (!validate(v)) throw new Error("قيمة غير صالحة");
      if (!options.includes(v)) {
        const { error } = await supabase.from("material_specs").insert({ name: saveName(v) });
        if (error) throw error;
      }
      return v;
    },
    onSuccess: (v) => { qc.invalidateQueries({ queryKey: ["material_specs"] }); onChange(v); setDraft(""); setAdding(false); },
  });
  return (
    <div className="space-y-1.5">
      <Label>{label}</Label>
      <div className="flex gap-2">
        <select aria-label={label} value={value} onChange={(e) => onChange(e.target.value)} className={selectCls}>
          <option value="">— اختر —</option>
          {options.map((o) => <option key={o} value={o}>{o}</option>)}
        </select>
        <Button type="button" variant="secondary" size="icon" className="shrink-0" aria-label={`إضافة ${label}`} onClick={() => setAdding((a) => !a)}>
          <Plus className="size-4" />
        </Button>
      </div>
      {adding ? (
        <div className="flex gap-2">
          <Input value={draft} inputMode={numeric ? "decimal" : undefined} onChange={(e) => setDraft(e.target.value)} placeholder="قيمة جديدة (تُحفظ مرة واحدة)" maxLength={40} />
          <Button type="button" size="icon" className="shrink-0" disabled={!validate(draft.trim().replace(",", ".")) || add.isPending} onClick={() => add.mutate(draft.trim().replace(",", "."))} aria-label="حفظ">
            <Check className="size-4" />
          </Button>
        </div>
      ) : null}
      {adding && draft.trim() && !validate(draft.trim().replace(",", ".")) ? <p className="text-xs text-destructive">أدخل رقماً موجباً، أو أبعاداً متوافقة مع الشكل: المربع ضلعاه متساويان والمستطيل مختلفان.</p> : null}
      {add.error ? <p className="text-xs text-destructive">تعذر الحفظ</p> : null}
    </div>
  );
}
