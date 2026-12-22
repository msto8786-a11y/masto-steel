import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Check, Plus } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { supabase } from "@/integrations/supabase/client";

export type DirectoryKind = "customer" | "supplier" | "driver" | "vehicle";

const KIND_PLACEHOLDER: Record<DirectoryKind, string> = {
  customer: "اسم عميل جديد",
  supplier: "اسم مورّد جديد",
  driver: "اسم سائق جديد",
  vehicle: "رقم مركبة / لوحة جديدة",
};

/**
 * Reusable DB-backed dropdown for recurring directory fields (customers, suppliers, drivers, vehicles).
 * Uses `public.directory_entries` so every staff member selects consistent names and can add new entries once.
 */
export function DirectorySelect({
  kind,
  label,
  value,
  onChange,
  required = false,
  id,
  placeholder,
}: {
  kind: DirectoryKind;
  label: string;
  value: string;
  onChange: (value: string) => void;
  required?: boolean;
  id?: string;
  placeholder?: string;
}) {
  const [adding, setAdding] = useState(false);
  const [draft, setDraft] = useState("");
  const queryClient = useQueryClient();

  const { data: entries = [] } = useQuery({
    queryKey: ["directory", kind],
    queryFn: async () => {
      const { data, error } = await (supabase as any)
        .from("directory_entries")
        .select("id, name")
        .eq("kind", kind)
        .order("name");
      if (error) throw error;
      return (data ?? []) as { id: string; name: string }[];
    },
  });

  const addEntry = useMutation({
    mutationFn: async (raw: string) => {
      const name = raw.trim();
      if (!name) throw new Error("أدخل الاسم أولاً");
      const existing = entries.find((e) => e.name.trim().toLowerCase() === name.toLowerCase());
      if (existing) return existing.name;
      const { data, error } = await (supabase as any)
        .from("directory_entries")
        .insert({ kind, name })
        .select("name")
        .single();
      if (error) {
        if (error.code === "23505") return name;
        throw error;
      }
      return data.name as string;
    },
    onSuccess: (name) => {
      queryClient.invalidateQueries({ queryKey: ["directory", kind] });
      onChange(name);
      setDraft("");
      setAdding(false);
      toast.success(`تمت إضافة "${name}" إلى القائمة`);
    },
    onError: (e: Error) => toast.error(e.message || "تعذرت الإضافة"),
  });

  const hasCurrent = !value || entries.some((e) => e.name === value);

  return (
    <div className="space-y-1.5">
      <Label htmlFor={id}>
        {label}
        {required ? " *" : ""}
      </Label>
      <div className="flex gap-2">
        <select
          id={id}
          required={required}
          value={value}
          onChange={(e) => onChange(e.target.value)}
          className="h-10 flex-1 rounded-md border border-input bg-secondary px-3 text-sm text-foreground outline-none focus-visible:ring-2 focus-visible:ring-ring"
        >
          <option value="">{placeholder ?? "— اختر من القائمة —"}</option>
          {!hasCurrent ? <option value={value}>{value}</option> : null}
          {entries.map((e) => (
            <option key={e.id} value={e.name}>
              {e.name}
            </option>
          ))}
        </select>
        <Button
          type="button"
          variant="secondary"
          size="icon"
          aria-label={`إضافة ${label}`}
          title="إضافة عنصر جديد إلى القائمة"
          onClick={() => setAdding((a) => !a)}
        >
          <Plus className="size-4" />
        </Button>
      </div>
      {adding ? (
        <div className="flex gap-2">
          <Input
            value={draft}
            onChange={(e) => setDraft(e.target.value)}
            placeholder={KIND_PLACEHOLDER[kind]}
            maxLength={120}
            onKeyDown={(e) => {
              if (e.key === "Enter") {
                e.preventDefault();
                if (draft.trim()) addEntry.mutate(draft);
              }
            }}
          />
          <Button
            type="button"
            size="icon"
            disabled={!draft.trim() || addEntry.isPending}
            onClick={() => addEntry.mutate(draft)}
            aria-label="حفظ"
          >
            <Check className="size-4" />
          </Button>
        </div>
      ) : null}
    </div>
  );
}
