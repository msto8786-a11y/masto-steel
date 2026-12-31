import { useMemo, useState } from "react";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { Download, Search, X } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { supabase } from "@/integrations/supabase/client";
import { exportToExcel } from "@/lib/excel";
import { useCurrentStaff, useWarehouses } from "@/lib/session";
import { cardBreakdown, groupInventory, type InvRow } from "@/lib/inventory";
import { Dialog, DialogContent, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { MovementDetails } from "@/components/MovementDetails";
import { CoilLiveInventory } from "@/components/CoilLiveInventory";
import { CATALOG, inventoryCategory, displaySpec, specDetails } from "@/lib/catalog";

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
  const [movementId, setMovementId] = useState<string | null>(null);
  const [open, setOpen] = useState<string | null>(null);
  const [editing, setEditing] = useState<string | null>(null);
  const [draft, setDraft] = useState<Partial<Row>>({});
  const [section, setSection] = useState("all");
  const [from, setFrom] = useState("");
  const [to, setTo] = useState("");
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
    () => groupInventory(rows, { ...(stockClass ? { cls: stockClass } : { category: section }), wh, term, from, to }),
    [rows, stockClass, section, wh, term, from, to],
  );

  const stock = groups.filter((g) => g.balW > 0.001);
  const active = stock.find((g) => g.key === open);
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
        <div className="grid grid-cols-2 gap-2 sm:grid-cols-3 lg:grid-cols-5">
          {(
            [
              ["all", "كل الأصناف"],
              ...[
                ...new Set([
                  ...CATALOG.map((c) => c.name),
                  ...rows
                    .filter((r) => r.ownership === "owned" && r.stock_class !== "scrap")
                    .map((r) => inventoryCategory(r)),
                ]),
              ].map((name) => [name, name]),
            ]
          ).map(([v = "", l = ""]) => (
            <Button
              key={v}
              type="button"
              variant={section === v ? "default" : "secondary"}
              aria-pressed={section === v}
              className="h-auto min-h-10 whitespace-normal"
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
      {section === "رول" && !stockClass ? (
        <CoilLiveInventory
          rows={rows}
          showWarehouse={showWarehouse}
          warehouseId={wh}
          onWarehouseChange={setWh}
          toDate={to}
          onOpenMovementDetails={setMovementId}
        />
      ) : (<>
      <div className="panel flex flex-wrap items-end gap-3 p-4">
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
          <strong className="text-primary">{totalBalance.toLocaleString("en-GB")} كغ</strong>
        </span>
        <div className="relative min-w-[200px] flex-1">
          <Search className="pointer-events-none absolute start-3 top-3 size-4 text-muted-foreground" />
          <Input value={term} onChange={(e) => setTerm(e.target.value)} placeholder="بحث بالمادة، المواصفة أو QR..." className="ps-9" />
        </div>
        <Button
          type="button"
          variant="secondary"
          className="gap-1.5"
          onClick={() =>
            exportToExcel(
              `masto-inventory-${new Date().toISOString().slice(0, 10)}`,
              "المخزون",
              ["المادة", "المواصفات", "الرصيد (كغ)", "رموز QR"],
              stock.map((g) => [
                g.material,
                displaySpec(g.material, g.spec) || "",
                Number(g.balW),
                [...new Set(g.items.filter((i) => i.kind === "import").map((i) => i.qr_code))].join("، "),
              ]),
            )
          }
        >
          <Download className="size-4" />
          Excel (.xlsx)
        </Button>
      </div>

      <div className="grid gap-3 md:hidden">
        {readError ? <p role="alert" className="text-destructive">تعذر تحميل المخزون، أعد المحاولة</p> : isLoading ? <p>جارٍ التحميل…</p> : !stock.length ? <p className="text-muted-foreground">لا توجد مواد</p> : null}
        {stock.map((g) => <button type="button" key={g.key} onClick={() => setOpen(g.key)} className="panel space-y-2 p-4 text-start" aria-label={`تفاصيل المخزون ${g.material}`}>
          <strong className="text-base">{g.material}</strong>
          <p className="text-sm text-muted-foreground">{displaySpec(g.material, g.spec) || "—"}</p>
          <p className="font-bold text-primary">الرصيد المتبقي: {g.balW.toLocaleString("en-GB")} كغ</p>
          <span className="text-xs text-primary">عرض تفاصيل البطاقة</span>
        </button>)}
      </div>
      <div className="panel hidden overflow-x-auto md:block">
        <table className="w-full text-sm">
          <thead className="bg-secondary/60 text-xs text-muted-foreground">
            <tr>
              <th className="p-3 text-start">المادة</th>
              <th className="p-3 text-start">المواصفات</th>
              <th className="p-3 text-start">الوزن (كغ)</th>
            </tr>
          </thead>
          <tbody>
            {readError ? (
              <tr>
                <td colSpan={3} role="alert" className="p-8 text-center text-destructive">
                  تعذر تحميل المخزون، أعد المحاولة
                </td>
              </tr>
            ) : isLoading ? (
              <tr>
                <td colSpan={3} className="p-8 text-center text-muted-foreground">
                  جارٍ التحميل…
                </td>
              </tr>
            ) : stock.length === 0 ? (
              <tr>
                <td colSpan={3} className="p-8 text-center text-muted-foreground">
                  لا توجد مواد
                </td>
              </tr>
            ) : (
              stock.map((g) => (
                <tr key={g.key} onClick={() => setOpen(g.key)} className="cursor-pointer border-t border-border/60 hover:bg-secondary/40">
                  <td className="p-3 font-semibold">
                    <Button variant="link" className="h-auto whitespace-normal p-0 text-start" aria-label={`تفاصيل المخزون ${g.material}`} onClick={() => setOpen(g.key)}>{g.material}</Button>
                    <div className="mt-0.5 font-mono text-xs font-normal text-primary">
                      {[...new Set(g.items.filter((i) => i.kind === "import").map((i) => i.qr_code))].join("، ") || "—"}
                    </div>
                  </td>
                  <td className="p-3">{displaySpec(g.material, g.spec) || "—"}</td>
                  <td className="p-3 font-bold text-primary">{g.balW.toLocaleString("en-GB")}</td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>
      </>)}
      <Dialog open={!!active && !movementId} onOpenChange={(isOpen) => !isOpen && setOpen(null)}>
        <DialogContent className="max-h-[90vh] overflow-y-auto sm:max-w-2xl">
          <DialogHeader><DialogTitle>تفاصيل بطاقة المخزون — {active?.material}</DialogTitle></DialogHeader>
          {active ? <div className="space-y-4">
            <dl className="grid grid-cols-1 gap-2 text-sm sm:grid-cols-2">
              {specDetails(active.material, active.spec).map((line) => <div key={line.label}><dt className="text-muted-foreground">{line.label}</dt><dd className="font-semibold">{line.value}</dd></div>)}
            </dl>
            <div className="grid grid-cols-1 gap-3 rounded-md bg-secondary p-3 text-sm">
              <div>الرصيد المتبقي<strong className="block text-primary">{active.balW.toLocaleString("en-GB")} كغ</strong></div>
            </div>
            {(() => {
              const isCoilCard =
                inventoryCategory({
                  material: active.material,
                  stock_class: active.items[0]?.stock_class ?? "standard",
                }) === "رول";
              const b = cardBreakdown(active);
              const kg = (n: number) => `${n.toLocaleString("en-GB")} كغ`;
              const day = (d: string) => new Date(d).toLocaleDateString("en-GB");
              if (isCoilCard) {
                const livePieces = b.pieces.filter((p) => p.remaining > 0.001);
                return (
                  <section className="space-y-2">
                    <div className="flex items-center justify-between text-xs text-muted-foreground">
                      <h3 className="text-sm font-bold text-foreground">الرولات المتوفرة حالياً ({livePieces.length})</h3>
                      <span>يُعرض فقط الرصيد الفعلي المتبقي من كل رولة</span>
                    </div>
                    {livePieces.length === 0 ? (
                      <p className="rounded-md border border-border p-4 text-center text-sm text-muted-foreground">
                        لا توجد رولات متوفرة حالياً ضمن هذه المواصفة
                      </p>
                    ) : (
                      <ul className="space-y-2">
                        {livePieces.map((p) => {
                          const partial = p.used > 0.001;
                          return (
                            <li key={p.row.id}>
                              <button
                                type="button"
                                onClick={() => setMovementId(p.row.id)}
                                className="grid w-full grid-cols-[minmax(0,1fr)_auto] items-center gap-2 rounded-md border border-border bg-secondary/40 p-2.5 text-start text-sm hover:bg-secondary"
                              >
                                <span className="min-w-0">
                                  <span className="flex flex-wrap items-center gap-2">
                                    <span className="font-mono font-bold text-primary" dir="ltr">{p.row.qr_code}</span>
                                    <span
                                      className={`rounded-full px-2 py-0.5 text-[11px] font-bold ${
                                        partial
                                          ? "bg-amber-500/20 text-amber-700 dark:text-amber-300"
                                          : "bg-emerald-500/20 text-emerald-700 dark:text-emerald-300"
                                      }`}
                                    >
                                      {partial ? "مدرفلة جزئياً" : "كاملة"}
                                    </span>
                                  </span>
                                  <span className="mt-0.5 block text-xs text-muted-foreground">
                                    {day(p.row.created_at)}
                                    {p.row.party_name ? ` · ${p.row.party_name}` : ""}
                                    {partial ? ` · استُهلك ${kg(p.used)} من أصل ${kg(Number(p.row.weight))}` : ""}
                                  </span>
                                </span>
                                <span className="shrink-0 text-end">
                                  <strong className="block text-base text-primary">{kg(p.remaining)}</strong>
                                  {partial ? (
                                    <span className="block text-[10px] text-muted-foreground">المتبقي</span>
                                  ) : null}
                                </span>
                              </button>
                            </li>
                          );
                        })}
                      </ul>
                    )}
                  </section>
                );
              }
              return <>
                <div className="grid grid-cols-3 gap-2 rounded-md border border-border p-3 text-center text-xs">
                  <div>مجموع الوارد<strong className="block text-sm">{kg(b.totalIn)}</strong></div>
                  <div>مجموع الصادر<strong className="block text-sm">{kg(b.totalOut)}</strong></div>
                  <div>الموجود فعلياً<strong className="block text-sm text-primary">{kg(b.balance)}</strong></div>
                </div>
                <p className="text-xs text-muted-foreground">الرصيد = مجموع القطع الواردة بنفس المواصفات ناقص ما صُدّر منها.</p>
                <section>
                  <h3 className="mb-2 text-sm font-bold">القطع الواردة ({b.pieces.length})</h3>
                  <ul className="space-y-2">{b.pieces.map((p) => <li key={p.row.id}><button type="button" onClick={() => setMovementId(p.row.id)} className="grid w-full grid-cols-[minmax(0,1fr)_auto] gap-2 rounded-md bg-secondary/60 p-2 text-start text-sm hover:bg-secondary">
                    <span className="min-w-0"><span className="font-mono text-primary">{p.row.qr_code}</span> · {day(p.row.created_at)}{p.row.party_name ? ` · ${p.row.party_name}` : ""}{p.used > 0 ? <span className="block text-xs text-muted-foreground">استُخدم منها {kg(p.used)} · المتبقي {kg(p.remaining)}</span> : null}</span>
                    <strong className="shrink-0">{kg(Number(p.row.weight))}</strong>
                  </button></li>)}</ul>
                </section>
                {b.exports.length ? <section>
                  <h3 className="mb-2 text-sm font-bold">ما صُدّر منها ({b.exports.length})</h3>
                  <ul className="space-y-2">{b.exports.map((e) => <li key={e.id}><button type="button" onClick={() => setMovementId(e.id)} className="grid w-full grid-cols-[minmax(0,1fr)_auto] gap-2 rounded-md border border-border p-2 text-start text-sm hover:bg-secondary/40">
                    <span className="min-w-0"><span className="font-mono">{e.qr_code}</span> · {day(e.created_at)}{e.party_name ? ` · ${e.party_name}` : ""}</span>
                    <strong className="shrink-0 text-destructive">− {kg(Number(e.weight))}</strong>
                  </button></li>)}</ul>
                </section> : null}
              </>;
            })()}
          </div> : null}
        </DialogContent>
      </Dialog>
      <MovementDetails id={movementId} onClose={() => setMovementId(null)} />
    </div>
  );
}
