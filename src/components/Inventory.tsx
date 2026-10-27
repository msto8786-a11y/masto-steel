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

export function Inventory({ editable = false, showWarehouse = false, stockClass }: { editable?: boolean; showWarehouse?: boolean; stockClass?: string }) {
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

  const { data: rows = [], isLoading, error: readError } = useQuery({
    queryKey: ["inventory"],
    queryFn: async () => {
      const { data, error } = await supabase
        .from("movements")
        .select("id, created_at, kind, ownership, weight, material, material_spec, party_name, qr_code, warehouse_id, stock_class, item_count, notes, rolling_job_id, source_movement_id")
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

  const totalBalance = groups.reduce((s, g) => s + g.balW, 0);

  async function audit(action: string, id: string, oldData: unknown, newData: unknown) {
    if (!staff) return;
    await supabase.from("audit_logs").insert({
      actor_id: staff.id, actor_name: staff.name, action, table_name: "movements", record_id: id,
      old_data: oldData as never, new_data: newData as never,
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
    if (error) { toast.error("تعذر الحفظ"); return; }
    await audit("update", r.id, r, patch);
    toast.success("تم التعديل");
    setEditing(null);
    qc.invalidateQueries({ queryKey: ["inventory"] });
  }

  const balCount = (g: (typeof groups)[number]) => (g.balInC > 0 ? `${Math.max(0, g.balInC - g.balOutC)} قطعة / ` : "- / ");

  return (
    <div className="space-y-4">
      {!stockClass ? (
        <div className="grid grid-cols-2 gap-2">
          {([["standard", "الرول"], ["sheets", "الألواح"]] as const).map(([v, l]) => (
            <Button key={v} type="button" variant={section === v ? "default" : "secondary"} aria-pressed={section === v} onClick={() => { setSection(v); setOpen(null); }}>{l}</Button>
          ))}
        </div>
      ) : null}
      <div className="panel flex flex-wrap items-end gap-3 p-4">
        <div className="relative min-w-[200px] flex-1">
          <Search className="pointer-events-none absolute end-3 top-1/2 size-4 -translate-y-1/2 text-muted-foreground" />
          <Input value={term} onChange={(e) => setTerm(e.target.value)} placeholder="بحث بالمادة أو المواصفة أو صاحب الأمانة" className="pe-9" />
        </div>
        {showWarehouse ? (
          <select value={wh} onChange={(e) => setWh(e.target.value)} className="h-10 rounded-md border border-input bg-secondary px-3 text-sm">
            <option value="all">كل المستودعات (إجمالي)</option>
            {warehouses.map((w) => <option key={w.id} value={w.id}>{w.name}</option>)}
          </select>
        ) : null}
        <select value={own} onChange={(e) => setOwn(e.target.value)} className="h-10 rounded-md border border-input bg-secondary px-3 text-sm">
          <option value="all">كل الملكيات</option>
          <option value="owned">ضمن الملاك</option>
          <option value="trust">أمانة</option>
        </select>
        <div className="flex items-end gap-2">
          <label className="space-y-1 text-xs text-muted-foreground">
            <span>من تاريخ</span>
            <Input type="date" value={from} onChange={(e) => setFrom(e.target.value)} className="h-10 w-36" />
          </label>
          <label className="space-y-1 text-xs text-muted-foreground">
            <span>إلى تاريخ</span>
            <Input type="date" value={to} onChange={(e) => setTo(e.target.value)} className="h-10 w-36" />
          </label>
          {periodOn ? (
            <Button type="button" variant="ghost" size="icon" aria-label="مسح الفترة" onClick={() => { setFrom(""); setTo(""); }}>
              <X className="size-4" />
            </Button>
          ) : null}
        </div>
        <span className="text-sm text-muted-foreground">
          {periodOn ? "الرصيد حتى نهاية الفترة: " : "الرصيد الكلي: "}
          <strong className="text-primary">{totalBalance.toLocaleString("ar-EG")} كغ</strong>
        </span>
      </div>

      {periodOn ? (
        <p className="rounded-md border border-primary/30 bg-primary/10 px-3 py-2 text-xs text-muted-foreground">
          أعمدة الوارد والصادر محصورة في الفترة المحددة، أما الرصيد فيحتسب كل ما سبق الفترة حتى يوم {to || "اليوم"}.
        </p>
      ) : null}

      <div className="space-y-2 md:hidden">
        {isLoading ? <p className="panel p-6 text-center text-sm text-muted-foreground">جارٍ التحميل…</p>
          : groups.length === 0 ? <p className="panel p-6 text-center text-sm text-muted-foreground">لا توجد مواد</p>
          : groups.map((g) => {
            const bal = g.balW;
            const isOpen = open === g.key;
            return (
              <div key={`m-${g.key}`} className="panel p-3 text-sm">
                <button type="button" className="w-full space-y-1 text-start" onClick={() => setOpen(isOpen ? null : g.key)}>
                  <div className="flex items-center justify-between gap-2">
                    <span className="min-w-0 truncate font-semibold">{g.material}</span>
                    <span className="shrink-0 font-mono text-xs">{g.spec || "—"}</span>
                  </div>
                  <div className="text-xs text-muted-foreground">{g.ownership === "owned" ? "ضمن الملاك" : `أمانة${g.owner ? " · " + g.owner : ""}`}</div>
                  <div className="grid grid-cols-3 gap-1 text-xs">
                    <span>وارد: {g.inC || "-"} / {g.inW.toLocaleString("ar-EG")}</span>
                    <span>صادر: {g.outC || "-"} / {g.outW.toLocaleString("ar-EG")}</span>
                    <span className="font-bold text-primary">الرصيد: {g.balInC > 0 ? Math.max(0, g.balInC - g.balOutC) : "-"} / {bal.toLocaleString("ar-EG")}</span>
                  </div>
                </button>
                {isOpen ? (
                  <div className="mt-2 space-y-1 border-t border-border/40 pt-2 text-xs">
                    {g.items.map((r) => (
                      <div key={r.id} className="flex justify-between gap-2">
                        <span className="font-mono text-primary">{r.qr_code}</span>
                        <span>{r.kind === "import" ? "وارد" : "صادر"} · {Number(r.weight).toLocaleString("ar-EG")} كغ · عدد {r.item_count || "-"}</span>
                      </div>
                    ))}
                  </div>
                ) : null}
              </div>
            );
          })}
      </div>
      <div className="panel hidden overflow-x-auto md:block">
        <table className="w-full min-w-[820px] text-sm">
          <thead className="bg-secondary/60 text-xs text-muted-foreground">
            <tr>
              <th className="p-3" />
              <th className="p-3 text-start">المادة</th>
              <th className="p-3 text-start">المواصفات</th>
              <th className="p-3 text-start">الملكية</th>
              <th className="p-3 text-start">{periodOn ? "وارد الفترة" : "وارد"} (عدد / كغ)</th>
              <th className="p-3 text-start">{periodOn ? "صادر الفترة" : "صادر"} (عدد / كغ)</th>
              <th className="p-3 text-start">{periodOn ? "الرصيد حتى نهاية الفترة" : "الرصيد"} (عدد / كغ)</th>
            </tr>
          </thead>
          <tbody>
            {readError ? (
              <tr><td colSpan={7} role="alert" className="p-8 text-center text-destructive">تعذر تحميل المخزون، أعد المحاولة</td></tr>
            ) : isLoading ? (
              <tr><td colSpan={7} className="p-8 text-center text-muted-foreground">جارٍ التحميل…</td></tr>
            ) : groups.length === 0 ? (
              <tr><td colSpan={7} className="p-8 text-center text-muted-foreground">لا توجد مواد</td></tr>
            ) : (
              groups.map((g) => {
                const bal = g.balW;
                const isOpen = open === g.key;
                return (
                  <Fragment key={g.key}>
                    <tr className="cursor-pointer border-t border-border/60 hover:bg-secondary/40" onClick={() => setOpen(isOpen ? null : g.key)}>
                      <td className="p-3">{isOpen ? <ChevronDown className="size-4" /> : <ChevronLeft className="size-4" />}</td>
                      <td className="p-3 font-semibold">{g.material}</td>
                      <td className="p-3">{g.spec || "—"}</td>
                      <td className="p-3">{g.ownership === "owned" ? "ضمن الملاك" : `أمانة${g.owner ? " · " + g.owner : ""}`}</td>
                      <td className="p-3">{g.inC || "-"} / {g.inW.toLocaleString("ar-EG")}</td>
                      <td className="p-3">{g.outC || "-"} / {g.outW.toLocaleString("ar-EG")}</td>
                      <td className={`p-3 font-bold ${bal < 0 ? "text-destructive" : "text-primary"}`}>{balCount(g)}{bal.toLocaleString("ar-EG")}</td>
                    </tr>
                    {isOpen ? (
                      <tr className="bg-secondary/20">
                        <td colSpan={7} className="p-3">
                          <table className="w-full text-xs">
                            <thead className="text-muted-foreground">
                              <tr>
                                <th className="p-1.5 text-start">الرمز</th>
                                <th className="p-1.5 text-start">النوع</th>
                                <th className="p-1.5 text-start">المادة</th>
                                <th className="p-1.5 text-start">المواصفة</th>
                                <th className="p-1.5 text-start">الوزن</th>
                                <th className="p-1.5 text-start">العدد</th>
                                 <th className="p-1.5 text-start">المتبقي بعد الدرفلة</th>
                                <th className="p-1.5 text-start">الطرف</th>
                                <th className="p-1.5 text-start">التاريخ</th>
                                 <th className="p-1.5 text-start">ملاحظات</th>
                                {editable ? <th className="p-1.5" /> : null}
                              </tr>
                            </thead>
                            <tbody>
                              {g.items.map((r) => {
                                const ed = editing === r.id;
                                const cell = (f: "material" | "material_spec" | "weight" | "party_name", v: string) =>
                                  ed ? (
                                    <Input className="h-8" type={f === "weight" ? "number" : "text"} defaultValue={v}
                                      onChange={(e) => setDraft((d) => ({ ...d, [f]: e.target.value }))} />
                                  ) : v || "—";
                                return (
                                  <tr key={r.id} className="border-t border-border/40">
                                    <td className="p-1.5 font-mono text-primary">{r.qr_code}</td>
                                    <td className="p-1.5">{r.kind === "import" ? "وارد" : "صادر"}</td>
                                    <td className="p-1.5">{cell("material", r.material)}</td>
                                    <td className="p-1.5">{cell("material_spec", r.material_spec ?? "")}</td>
                                    <td className="p-1.5">{cell("weight", String(r.weight))}</td>
                                    <td className="p-1.5">{r.item_count || "-"}</td>
                                     <td className="p-1.5">{r.kind === "import" && r.stock_class === "standard" ? Math.max(0, Number(r.weight) - rows.filter((x) => x.source_movement_id === r.id && x.kind === "export").reduce((s,x) => s + Number(x.weight),0)).toLocaleString("ar-EG") : "—"}</td>
                                    <td className="p-1.5">{cell("party_name", r.party_name ?? "")}</td>
                                    <td className="whitespace-nowrap p-1.5 text-muted-foreground">{new Date(r.created_at).toLocaleString("ar-EG")}</td>
                                     <td className="p-1.5">{r.notes ?? "—"}</td>
                                    {editable ? (
                                      <td className="whitespace-nowrap p-1.5">
                                        {ed ? (
                                          <>
                                            <Button size="icon" variant="ghost" aria-label="حفظ" onClick={() => saveEdit(r)}><Save className="size-4 text-primary" /></Button>
                                            <Button size="icon" variant="ghost" aria-label="إلغاء" onClick={() => setEditing(null)}><X className="size-4" /></Button>
                                          </>
                                        ) : (
                                          <Button size="icon" variant="ghost" aria-label="تعديل" onClick={() => { setDraft({}); setEditing(r.id); }}><Pencil className="size-4" /></Button>
                                        )}
                                      </td>
                                    ) : null}
                                  </tr>
                                );
                              })}
                            </tbody>
                          </table>
                        </td>
                      </tr>
                    ) : null}
                  </Fragment>
                );
              })
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
