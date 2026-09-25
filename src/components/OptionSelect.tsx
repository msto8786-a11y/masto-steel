import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Plus, Check } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { supabase } from "@/integrations/supabase/client";

type TableName = "materials" | "material_specs" | "trust_owners";

export function OptionSelect({
  table,
  label,
  value,
  onChange,
}: {
  table: TableName;
  label: string;
  value: string;
  onChange: (v: string) => void;
}) {
  const [adding, setAdding] = useState(false);
  const [draft, setDraft] = useState("");
  const queryClient = useQueryClient();

  const { data: options = [] } = useQuery({
    queryKey: [table],
    queryFn: async () => {
      const { data, error } = await supabase.from(table).select("id, name").order("name");
      if (error) throw error;
      return data;
    },
  });

  const addOption = useMutation({
    mutationFn: async (name: string) => {
      const { data, error } = await supabase.from(table).insert({ name }).select("name").single();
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
          onChange={(e) => onChange(e.target.value)}
          className="h-10 flex-1 rounded-md border border-input bg-secondary px-3 text-sm text-foreground outline-none focus-visible:ring-2 focus-visible:ring-ring"
        >
          <option value="">— اختر —</option>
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
          aria-label={`إضافة ${label}`}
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
            placeholder={`إضافة ${label} جديد`}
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
