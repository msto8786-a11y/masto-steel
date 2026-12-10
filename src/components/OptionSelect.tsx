import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Plus, Check } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { supabase } from "@/integrations/supabase/client";

type TableName = "materials" | "material_specs";

export function OptionSelect({
  table,
  label,
  value,
  onChange,
  parentMaterial,
}: {
  table: TableName;
  label: string;
  value: string;
  onChange: (v: string) => void;
  /** For material_specs: only show specs belonging to this material name */
  parentMaterial?: string;
}) {
  const [adding, setAdding] = useState(false);
  const [draft, setDraft] = useState("");
  const queryClient = useQueryClient();
  const scoped = table === "material_specs" && parentMaterial !== undefined;
  const locked = scoped && !parentMaterial;

  const { data: parentId = null } = useQuery({
    queryKey: ["material-id", parentMaterial],
    enabled: scoped && !!parentMaterial,
    queryFn: async () => {
      const { data, error } = await supabase.from("materials").select("id").eq("name", parentMaterial!).limit(1).maybeSingle();
      if (error) throw error;
      return data?.id ?? null;
    },
  });

  const { data: options = [] } = useQuery({
    queryKey: [table, scoped ? parentId : "all"],
    enabled: !scoped || !!parentId,
    queryFn: async () => {
      let q = supabase.from(table).select("id, name").order("name");
      if (scoped) q = (q as any).eq("material_id", parentId);
      const { data, error } = await q;
      if (error) throw error;
      return data as { id: string; name: string }[];
    },
  });

  const addOption = useMutation({
    mutationFn: async (name: string) => {
      const existing = options.find((o) => o.name.trim().toLowerCase() === name.toLowerCase());
      if (existing) return existing.name; // already added once — reuse it
      const row: Record<string, unknown> = { name };
      if (scoped) {
        if (!parentId) throw new Error("اختر نوع المادة أولاً");
        row["material_id"] = parentId;
      }
      const { data, error } = await supabase.from(table).insert(row as any).select("name").single();
      if (error) throw error;
      return data.name;
    },
    onSuccess: (name) => {
      queryClient.invalidateQueries({ queryKey: [table] });
      onChange(name);
      setDraft("");
      setAdding(false);
    },
  });

  return (
    <div className="space-y-1.5">
      <Label>{label}</Label>
      <div className="flex gap-2">
        <select
          value={value}
          disabled={locked}
          onChange={(e) => onChange(e.target.value)}
          className="h-10 flex-1 rounded-md border border-input bg-secondary px-3 text-sm text-foreground outline-none focus-visible:ring-2 focus-visible:ring-ring disabled:opacity-50"
        >
          <option value="">{locked ? "— اختر نوع المادة أولاً —" : "— اختر —"}</option>
          {options.map((o) => (
            <option key={o.id} value={o.name}>
              {o.name}
            </option>
          ))}
        </select>
        <Button
          type="button"
          variant="secondary"
          size="icon"
          disabled={locked}
          aria-label={`إضافة ${label}`}
          onClick={() => setAdding((a) => !a)}
        >
          <Plus className="size-4" />
        </Button>
      </div>
      {adding && !locked ? (
        <div className="flex gap-2">
          <Input
            value={draft}
            onChange={(e) => setDraft(e.target.value)}
            placeholder={scoped ? `تصنيف جديد لـ ${parentMaterial} (يُحفظ مرة واحدة)` : `إضافة ${label} جديد`}
            maxLength={80}
          />
          <Button
            type="button"
            size="icon"
            disabled={!draft.trim() || addOption.isPending}
            onClick={() => addOption.mutate(draft.trim())}
            aria-label="حفظ"
          >
            <Check className="size-4" />
          </Button>
        </div>
      ) : null}
    </div>
  );
}
