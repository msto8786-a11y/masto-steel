import { Fragment, useMemo, useState } from "react";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { ChevronDown, ChevronLeft, Pencil, Save, Search, X } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { supabase } from "@/integrations/supabase/client";
import { useCurrentStaff, useWarehouses } from "@/lib/session";
import { groupInventory, type InvRow } from "@/lib/inventory";

type Row = InvRow;

export function Inventory({
  editable = false,
  showWarehouse = false,
  stockClass,
}: {
  editable?: boolean;
  showWarehouse?: boolean;
  stockClass?: string;
}) {
  const { data: warehouses = [] } = useWarehouses();
  const [wh, setWh] = useState("all");
  const qc = useQueryClient();
  const { data: staff } = useCurrentStaff();
  const [term, setTerm] = useState("");
  const [own, setOwn] = useState("all");
  const [open, setOpen] = useState<string | null>(null);
  const [editing, setEditing] = useState<string | null>(null);
  const [draft, setDraft] = useState<Partial<Row>>({});
  const [section, setSection] = useState<"standard" | "sheets">("standard");
  const [from, setFrom] = useState("");
  const [to, setTo] = useState("");
  const cls = stockClass ?? section;
  const periodOn = Boolean(from || to);

  const {
    data: rows = [],
    isLoading,
    error: readError,
  } = useQuery({
    queryKey: ["inventory"],
    queryFn: async () => {
      const { data, error } = await supabase
        .from("movements")
        .select(
          "id, created_at, kind, ownership, weight, material, material_spec, party_name, qr_code, warehouse_id, stock_class, item_count, notes, rolling_job_id, source_movement_id",
        )
        .order("created_at", { ascending: false })
        .limit(5000);
      if (error) throw error;
      return data as Row[];
    },
  });

  const groups = useMemo(
    () => groupInventory(rows, { cls, wh, own, term, from, to }),
    [rows, cls, wh, own, term, from, to],
  );

  const stock = groups.filter((g) => g.balW > 0.001);
  const totalBalance = stock.reduce((s, g) => s + g.balW, 0);

  async function audit(action: string, id: string, oldData: unknown, newData: unknown) {
    if (!staff) return;
    await supabase.from("audit_logs").insert({
      actor_id: staff.id,
      actor_name: staff.name,
      action,
      table_name: "movements",
      record_id: id,
      old_data: oldData as never,
      new_data: newData as never,
    });
  }

  async function saveEdit(r: Row) {
    const patch = {
      weight: Number(draft.weight ?? r.weight),
      material: String(draft.material ?? r.material),
      material_spec: (draft.material_spec ?? r.material_spec) || null,
      party_name: (draft.party_name ?? r.party_name) || null,
    };
    const { error } = await supabase.from("movements").update(patch).eq("id", r.id);
    if (error) {
      toast.error("تعذر الحفظ");
      return;
    }
    await audit("update", r.id, r, patch);
    toast.success("تم التعديل");
    setEditing(null);
    qc.invalidateQueries({ queryKey: ["inventory"] });
  }

  const balCount = (g: (typeof groups)[number]) =>
    g.balInC > 0 ? `${Math.max(0, g.balInC - g.balOutC)} قطعة / ` : "- / ";

  return (
    <div className="space-y-4">
      {!stockClass ? (
        <div className="grid grid-cols-2 gap-2">
          {(
            [
              ["standard", "الرول"],
              ["sheets", "الألواح"],
            ] as const
          ).map(([v, l]) => (
            <Button
              key={v}
              type="button"
              variant={section === v ? "default" : "secondary"}
              aria-pressed={section === v}
              onClick={() => {
                setSection(v);
                setOpen(null);
              }}
            >
              {l}
            </Button>
          ))}
        </div>
      ) : null}
      <div className="panel flex flex-wrap items-end gap-3 p-4">
        <div className="relative min-w-[200px] flex-1">
          <Search className="pointer-events-none absolute end-3 top-1/2 size-4 -translate-y-1/2 text-muted-foreground" />
          <Input
            value={term}
            onChange={(e) => setTerm(e.target.value)}
            placeholder="بحث بالمادة أو المواصفة أو صاحب الأمانة"
            className="pe-9"
          />
        </div>
        {showWarehouse ? (
          <select
            value={wh}
            onChange={(e) => setWh(e.target.value)}
            className="h-10 rounded-md border border-input bg-secondary px-3 text-sm"
          >
            <option value="all">كل المستودعات (إجمالي)</option>
            {warehouses.map((w) => (
              <option key={w.id} value={w.id}>
                {w.name}
              </option>
            ))}
          </select>
        ) : null}
        <select
          value={own}
          onChange={(e) => setOwn(e.target.value)}
          className="h-10 rounded-md border border-input bg-secondary px-3 text-sm"
        >
          <option value="all">كل الملكيات</option>
          <option value="owned">ضمن الملاك</option>
          <option value="trust">أمانة</option>
        </select>
        <div className="flex items-end gap-2">
          <label className="space-y-1 text-xs text-muted-foreground">
            <span>من تاريخ</span>
            <Input
              type="date"
              value={from}
              onChange={(e) => setFrom(e.target.value)}
              className="h-10 w-36"
            />
          </label>
          <label className="space-y-1 text-xs text-muted-foreground">
            <span>إلى تاريخ</span>
            <Input
              type="date"
              value={to}
              onChange={(e) => setTo(e.target.value)}
              className="h-10 w-36"
            />
          </label>
          {periodOn ? (
            <Button
              type="button"
              variant="ghost"
              size="icon"
              aria-label="مسح الفترة"
              onClick={() => {
                setFrom("");
                setTo("");
              }}
            >
              <X className="size-4" />
            </Button>
          ) : null}
        </div>
        <span className="text-sm text-muted-foreground">
          {periodOn ? "الرصيد حتى نهاية الفترة: " : "الرصيد الكلي: "}
          <strong className="text-primary">{totalBalance.toLocaleString("ar-EG")} كغ</strong>
        </span>
      </div>

      <div className="panel overflow-x-auto">
        <table className="w-full text-sm">
          <thead className="bg-secondary/60 text-xs text-muted-foreground">
            <tr>
              <th className="p-3 text-start">المادة</th>
              <th className="p-3 text-start">المواصفات</th>
              <th className="p-3 text-start">الملكية</th>
              <th className="p-3 text-start">العدد</th>
              <th className="p-3 text-start">الوزن (كغ)</th>
            </tr>
          </thead>
          <tbody>
            {readError ? (
              <tr>
                <td colSpan={5} role="alert" className="p-8 text-center text-destructive">
                  تعذر تحميل المخزون، أعد المحاولة
                </td>
              </tr>
            ) : isLoading ? (
              <tr>
                <td colSpan={5} className="p-8 text-center text-muted-foreground">
                  جارٍ التحميل…
                </td>
              </tr>
            ) : stock.length === 0 ? (
              <tr>
                <td colSpan={5} className="p-8 text-center text-muted-foreground">
                  لا توجد مواد
                </td>
              </tr>
            ) : (
              stock.map((g) => (
                <tr key={g.key} className="border-t border-border/60">
                  <td className="p-3 font-semibold">
                    {g.material}
                    <div className="mt-0.5 font-mono text-xs font-normal text-primary">
                      {[...new Set(g.items.filter((i) => i.kind === "import").map((i) => i.qr_code))].join("، ") || "—"}
                    </div>
                  </td>
                  <td className="p-3 font-mono">{g.spec || "—"}</td>
                  <td className="p-3">
                    {g.ownership === "owned"
                      ? "ضمن الملاك"
                      : `أمانة${g.owner ? " · " + g.owner : ""}`}
                  </td>
                  <td className="p-3">{g.balInC > 0 ? Math.max(0, g.balInC - g.balOutC) : "-"}</td>
                  <td className="p-3 font-bold text-primary">{g.balW.toLocaleString("ar-EG")}</td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
