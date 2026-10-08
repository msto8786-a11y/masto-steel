import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Loader2, Plus, Trash2 } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { supabase } from "@/integrations/supabase/client";

export function MaterialsManager() {
  const queryClient = useQueryClient();
  const [newMaterial, setNewMaterial] = useState("");
  const [specDrafts, setSpecDrafts] = useState<Record<string, string>>({});
  const [error, setError] = useState<string | null>(null);

  const materials = useQuery({
    queryKey: ["materials", "all"],
    queryFn: async () => {
      const { data, error: err } = await supabase.from("materials").select("id, name").order("name");
      if (err) throw err;
      return data;
    },
  });

  const specs = useQuery({
    queryKey: ["material_specs", "all"],
    queryFn: async () => {
      const { data, error: err } = await supabase
        .from("material_specs")
        .select("id, name, material_id")
        .order("name");
      if (err) throw err;
      return data;
    },
  });

  const invalidate = () => {
    queryClient.invalidateQueries({ queryKey: ["materials"] });
    queryClient.invalidateQueries({ queryKey: ["material_specs"] });
    queryClient.invalidateQueries({ queryKey: ["material-id"] });
  };

  const addMaterial = useMutation({
    mutationFn: async (name: string) => {
      const { error: err } = await supabase.from("materials").insert({ name });
      if (err) throw err;
    },
    onSuccess: () => {
      setNewMaterial("");
      invalidate();
    },
    onError: (e: Error) => setError(e.message),
  });

  const deleteMaterial = useMutation({
    mutationFn: async (m: { id: string; name: string }) => {
      const { error: specErr } = await supabase.from("material_specs").delete().eq("material_id", m.id);
      if (specErr) throw specErr;
      const { error: err } = await supabase.from("materials").delete().eq("id", m.id);
      if (err) throw err;
    },
    onSuccess: invalidate,
    onError: (e: Error) => setError(e.message),
  });

  const addSpec = useMutation({
    mutationFn: async ({ materialId, name }: { materialId: string; name: string }) => {
      const { error: err } = await supabase.from("material_specs").insert({ name, material_id: materialId });
      if (err) throw err;
    },
    onSuccess: (_d, v) => {
      setSpecDrafts((d) => ({ ...d, [v.materialId]: "" }));
      invalidate();
    },
    onError: (e: Error) => setError(e.message),
  });

  const deleteSpec = useMutation({
    mutationFn: async (id: string) => {
      const { error: err } = await supabase.from("material_specs").delete().eq("id", id);
      if (err) throw err;
    },
    onSuccess: invalidate,
    onError: (e: Error) => setError(e.message),
  });

  if (materials.isLoading) {
    return (
      <div className="panel flex items-center justify-center p-10">
        <Loader2 className="size-5 animate-spin text-primary" />
      </div>
    );
  }

  return (
    <div className="space-y-4">
      {error ? (
        <p className="rounded-md border border-destructive/40 bg-destructive/10 px-3 py-2 text-sm">{error}</p>
      ) : null}

      <div className="panel p-4">
        <h3 className="mb-3 text-sm font-bold">إضافة نوع مادة جديد</h3>
        <div className="flex gap-2">
          <Input
            value={newMaterial}
            onChange={(e) => setNewMaterial(e.target.value)}
            placeholder="مثال: حديد تسليح، صاج، تيوبات..."
            maxLength={80}
          />
          <Button
            disabled={!newMaterial.trim() || addMaterial.isPending}
            onClick={() => addMaterial.mutate(newMaterial.trim())}
            className="gap-1.5"
          >
            <Plus className="size-4" />
            إضافة
          </Button>
        </div>
      </div>

      {(materials.data ?? []).map((m) => {
        const mSpecs = (specs.data ?? []).filter((s) => s.material_id === m.id);
        return (
          <div key={m.id} className="panel p-4">
            <div className="mb-3 flex items-center justify-between gap-2">
              <h3 className="font-bold">{m.name}</h3>
              <Button
                size="icon"
                variant="ghost"
                className="size-8"
                aria-label={`حذف ${m.name}`}
                onClick={() => {
                  if (confirm(`حذف نوع المادة «${m.name}» وكل مواصفاته؟`)) deleteMaterial.mutate(m);
                }}
              >
                <Trash2 className="size-4 text-destructive" />
              </Button>
            </div>

            <div className="mb-3 flex flex-wrap gap-2">
              {mSpecs.map((s) => (
                <span
                  key={s.id}
                  className="inline-flex items-center gap-1.5 rounded-md border border-border bg-secondary px-2.5 py-1 text-sm"
                >
                  {s.name}
                  <button
                    aria-label={`حذف ${s.name}`}
                    className="text-muted-foreground hover:text-destructive"
                    onClick={() => {
                      if (confirm(`حذف المواصفة «${s.name}»؟`)) deleteSpec.mutate(s.id);
                    }}
                  >
                    <Trash2 className="size-3.5" />
                  </button>
                </span>
              ))}
              {mSpecs.length === 0 ? (
                <span className="text-sm text-muted-foreground">لا توجد مواصفات بعد</span>
              ) : null}
            </div>

            <div className="flex gap-2">
              <Input
                value={specDrafts[m.id] ?? ""}
                onChange={(e) => setSpecDrafts((d) => ({ ...d, [m.id]: e.target.value }))}
                placeholder="مواصفة جديدة (مثال: 3×150 أو 3×150×600)"
                maxLength={80}
                className="h-9"
              />
              <Button
                size="sm"
                variant="secondary"
                disabled={!(specDrafts[m.id] ?? "").trim() || addSpec.isPending}
                onClick={() => addSpec.mutate({ materialId: m.id, name: (specDrafts[m.id] ?? "").trim() })}
                className="gap-1.5"
              >
                <Plus className="size-4" />
                إضافة مواصفة
              </Button>
            </div>
          </div>
        );
      })}

      {(materials.data ?? []).length === 0 ? (
        <div className="panel p-8 text-center text-muted-foreground">لا توجد مواد مسجّلة بعد</div>
      ) : null}
    </div>
  );
}
