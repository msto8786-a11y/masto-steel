import { useMemo, useState } from "react";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { useServerFn } from "@tanstack/react-start";
import { Download, Pencil, Plus, Save, X } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { supabase } from "@/integrations/supabase/client";
import { SERVICE_LABELS, type ServiceKey, useWarehouses } from "@/lib/session";
import { currentStock, operationalTotals } from "@/lib/manager-data";
import { hasGlobalWarehouseAccess } from "@/lib/role-navigation";
import { listStaff, saveStaff } from "@/lib/staff.functions";

const SERVICES = Object.keys(SERVICE_LABELS) as ServiceKey[];
const sel = "h-10 rounded-md border border-input bg-secondary px-3 text-sm";

export function WarehousesManager() {
  const qc = useQueryClient();
  const { data: list = [] } = useWarehouses();
  const [name, setName] = useState("");

  async function add() {
    if (!name.trim()) return;
    const { error } = await supabase.from("warehouses").insert({ name: name.trim(), services: ["invoice", "qr", "archive"] });
    if (error) { toast.error("تعذر الإضافة (ربما الاسم مكرر)"); return; }
    setName("");
    qc.invalidateQueries({ queryKey: ["warehouses"] });
    toast.success("أضيف المستودع");
  }
  async function patch(id: string, p: { services?: string[]; active?: boolean; name?: string }) {
    const { error } = await supabase.from("warehouses").update(p).eq("id", id);
    if (error) { toast.error("تعذر الحفظ"); return; }
    qc.invalidateQueries({ queryKey: ["warehouses"] });
    qc.invalidateQueries({ queryKey: ["current-staff"] });
  }

  return (
    <div className="space-y-4">
      <div className="panel flex flex-wrap gap-2 p-4">
        <Input value={name} onChange={(e) => setName(e.target.value)} placeholder="اسم مستودع جديد (مثلاً: مستودع حلب)" className="min-w-[220px] flex-1" maxLength={60} />
        <Button onClick={add} className="gap-2"><Plus className="size-4" /> إضافة مستودع</Button>
      </div>
      <div className="grid gap-3 md:grid-cols-2">
        {list.map((w) => (
          <div key={w.id} className="panel space-y-3 p-4">
            <div className="flex items-center justify-between gap-2">
              <h3 className="truncate text-lg font-bold">{w.name}</h3>
              <label className="flex items-center gap-2 text-sm">
                <input type="checkbox" className="size-4 accent-primary" checked={w.active} onChange={(e) => patch(w.id, { active: e.target.checked })} />
                فعّال
              </label>
            </div>
            <p className="text-xs text-muted-foreground">الخدمات المقدّمة في هذا المستودع:</p>
            <div className="grid grid-cols-2 gap-2">
              {SERVICES.map((s) => {
                const on = w.services.includes(s);
                return (
                  <button
                    key={s}
                    onClick={() => patch(w.id, { services: on ? w.services.filter((x) => x !== s) : [...w.services, s] })}
                    className={`rounded-md border px-3 py-2.5 text-sm font-semibold transition-colors ${on ? "border-primary bg-primary text-primary-foreground" : "border-border bg-secondary text-muted-foreground"}`}
                  >
                    {SERVICE_LABELS[s]}
                  </button>
                );
              })}
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}

type Draft = { id?: string; full_name: string; pin_code: string; security_token: string; role: "keeper" | "accountant" | "admin" | "manager" | "modifier"; warehouse_id: string | null; active: boolean };
const empty: Draft = { full_name: "", pin_code: "", security_token: "", role: "keeper", warehouse_id: null, active: true };
const ROLE: Record<string, string> = { keeper: "أمين مستودع", accountant: "محاسب", admin: "إدارة", manager: "مدير الفرع", modifier: "المعدل" };

export function StaffManager() {
  const fetchStaff = useServerFn(listStaff);
  const save = useServerFn(saveStaff);
  const qc = useQueryClient();
  const { data: warehouses = [] } = useWarehouses();
  const { data: staff = [] } = useQuery({ queryKey: ["staff-list"], queryFn: () => fetchStaff() });
  const [draft, setDraft] = useState<Draft | null>(null);
  const [busy, setBusy] = useState(false);
  const whName = (id: string | null) => warehouses.find((w) => w.id === id)?.name ?? "—";

  async function submit() {
    if (!draft) return;
    setBusy(true);
    try {
      const r = await save({ data: { ...draft, security_token: draft.security_token || undefined, warehouse_id: hasGlobalWarehouseAccess(draft.role) ? null : draft.warehouse_id } });
      if (!r.ok) { toast.error(r.error); return; }
      toast.success("تم الحفظ");
      setDraft(null);
      qc.invalidateQueries({ queryKey: ["staff-list"] });
    } catch {
      toast.error("تحقق من البيانات: رمز الدخول أرقام فقط (3-12)، ورمز الأمان 4 أحرف على الأقل");
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="space-y-4">
      <p className="text-sm text-muted-foreground">كل فرع مستودع واحد: مدير الفرع والمحاسب وأمين المستودع يرتبطون به. الإدارة والمعدل يشملان الجميع.</p>
      {staff.some(s => s.role === "manager" && !s.warehouse_id) ? <p role="alert" className="text-destructive">يوجد مدير فرع دون مستودع؛ عدّل حسابه وحدد الفرع حتى يتمكن من الدخول.</p> : null}
      {draft ? (
        <div className="panel grid gap-3 p-4 md:grid-cols-2 lg:grid-cols-3">
          <Input placeholder="الاسم الكامل" value={draft.full_name} onChange={(e) => setDraft({ ...draft, full_name: e.target.value })} />
          <select className={sel} value={draft.role} onChange={(e) => setDraft({ ...draft, role: e.target.value as Draft["role"] })}>
            <option value="keeper">أمين مستودع</option>
            <option value="accountant">محاسب</option>
            <option value="admin">إدارة</option>
            <option value="manager">مدير الفرع</option>
            <option value="modifier">المعدل (كل المستودعات)</option>
          </select>
          <select aria-label="مستودع الحساب" disabled={hasGlobalWarehouseAccess(draft.role)} className={sel} value={draft.warehouse_id ?? ""} onChange={(e) => setDraft({ ...draft, warehouse_id: e.target.value || null })}>
            <option value="">— اختر المستودع —</option>
            {warehouses.map((w) => <option key={w.id} value={w.id}>{w.name}</option>)}
          </select>
          <Input placeholder="رمز الدخول (PIN) أرقام" inputMode="numeric" value={draft.pin_code} onChange={(e) => setDraft({ ...draft, pin_code: e.target.value })} />
          <Input placeholder={draft.id ? "رمز أمان جديد (اتركه فارغاً للإبقاء)" : "رمز الأمان"} value={draft.security_token} onChange={(e) => setDraft({ ...draft, security_token: e.target.value })} />
          <label className="flex items-center gap-2 text-sm">
            <input type="checkbox" className="size-4 accent-primary" checked={draft.active} onChange={(e) => setDraft({ ...draft, active: e.target.checked })} /> الحساب فعّال
          </label>
          <div className="flex gap-2 md:col-span-2 lg:col-span-3">
            <Button onClick={submit} disabled={busy} className="gap-2"><Save className="size-4" /> حفظ</Button>
            <Button variant="secondary" onClick={() => setDraft(null)} className="gap-2"><X className="size-4" /> إلغاء</Button>
          </div>
        </div>
      ) : (
        <Button onClick={() => setDraft({ ...empty })} className="gap-2"><Plus className="size-4" /> إضافة حساب جديد</Button>
      )}
      <div className="panel overflow-x-auto">
        <table className="w-full min-w-[640px] text-sm">
          <thead className="bg-secondary/60 text-xs text-muted-foreground">
            <tr><th className="p-3 text-start">الاسم</th><th className="p-3 text-start">الصفة</th><th className="p-3 text-start">المستودع</th><th className="p-3 text-start">PIN</th><th className="p-3 text-start">الحالة</th><th className="p-3" /></tr>
          </thead>
          <tbody>
            {staff.map((s) => (
              <tr key={s.id} className="border-t border-border/60">
                <td className="p-3 font-semibold">{s.full_name}</td>
                <td className="p-3">{ROLE[s.role] ?? s.role}</td>
                <td className="p-3">{hasGlobalWarehouseAccess(s.role) ? "كل المستودعات" : whName(s.warehouse_id)}</td>
                <td className="p-3 font-mono">{s.pin_code}</td>
                <td className="p-3">{s.active ? <span className="text-primary">فعّال</span> : <span className="text-muted-foreground">موقوف</span>}</td>
                <td className="p-3">
                  <Button size="icon" variant="secondary" aria-label="تعديل" onClick={() => setDraft({ id: s.id, full_name: s.full_name, pin_code: s.pin_code, security_token: "", role: s.role as Draft["role"], warehouse_id: s.warehouse_id, active: s.active })}>
                    <Pencil className="size-4" />
                  </Button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
}

export function InventoryReport() {
  const { data: warehouses = [] } = useWarehouses();
  const { data: rows = [] } = useQuery({
    queryKey: ["inventory-report"],
    queryFn: async () => {
      const { data, error } = await supabase.from("movements").select("id, created_at, kind, ownership, weight, material, material_spec, party_name, qr_code, warehouse_id, stock_class, item_count, notes, rolling_job_id, source_movement_id").limit(10000);
      if (error) throw error;
      return data;
    },
  });

  const report = useMemo(() => {
    const byWh = new Map<string, { inW: number; outW: number; owned: number; count: number }>();
    const byMat = new Map<string, Record<string, number>>();
    const stock = currentStock(rows);
    for (const warehouseId of new Set(rows.map((r) => r.warehouse_id))) {
      const operational = operationalTotals(rows.filter((r) => r.warehouse_id === warehouseId));
      byWh.set(warehouseId ?? "none", { ...operational, owned: stock.filter((g) => g.warehouseId === warehouseId).reduce((sum, g) => sum + g.balW, 0) });
    }
    for (const g of stock) {
      const key = `${g.category} · ${g.material} · ${g.spec}`;
      const m = byMat.get(key) ?? {};
      const wh = g.warehouseId ?? "none";
      m[wh] = (m[wh] ?? 0) + g.balW;
      byMat.set(key, m);
    }
    return { byWh, byMat };
  }, [rows]);

  const fmt = (n: number) => n.toLocaleString("en-GB", { maximumFractionDigits: 2 });
  const totals = [...report.byWh.values()].reduce((a, g) => ({ inW: a.inW + g.inW, outW: a.outW + g.outW, owned: a.owned + g.owned }), { inW: 0, outW: 0, owned: 0 });

  function exportCsv() {
    const head = ["المادة", ...warehouses.map((w) => w.name), "الإجمالي"];
    const lines = [head];
    for (const [mat, m] of report.byMat) {
      const vals = warehouses.map((w) => m[w.id] ?? 0);
      lines.push([mat, ...vals.map(String), String(vals.reduce((a, b) => a + b, 0))]);
    }
    const csv = "\uFEFF" + lines.map((l) => l.map((c) => `"${c}"`).join(",")).join("\n");
    const a = document.createElement("a");
    a.href = URL.createObjectURL(new Blob([csv], { type: "text/csv" }));
    a.download = `inventory-report-${Date.now()}.csv`;
    a.click();
  }

  return (
    <div className="space-y-4">
      <div className="grid grid-cols-2 gap-3 lg:grid-cols-3">
        {[
          ["إجمالي الوارد", totals.inW], ["إجمالي الصادر", totals.outW], ["المخزون الفعلي", totals.owned],
        ].map(([l, v]) => (
          <div key={l as string} className="panel p-4">
            <p className="text-xs text-muted-foreground">{l}</p>
            <p className="mt-1 text-xl font-bold text-primary md:text-2xl">{fmt(v as number)} <span className="text-xs text-muted-foreground">كغ</span></p>
          </div>
        ))}
      </div>

      <div className="panel overflow-x-auto">
        <div className="flex items-center justify-between p-4"><h3 className="font-bold">الرصيد حسب المستودع</h3></div>
        <table className="w-full min-w-[640px] text-sm">
          <thead className="bg-secondary/60 text-xs text-muted-foreground">
            <tr><th className="p-3 text-start">المستودع</th><th className="p-3 text-start">الحركات</th><th className="p-3 text-start">وارد</th><th className="p-3 text-start">صادر</th><th className="p-3 text-start">الرصيد</th></tr>
          </thead>
          <tbody>
            {warehouses.map((w) => {
              const g = report.byWh.get(w.id) ?? { inW: 0, outW: 0, owned: 0, count: 0 };
              return (
                <tr key={w.id} className="border-t border-border/60">
                  <td className="p-3 font-semibold">{w.name}</td><td className="p-3">{g.count}</td><td className="p-3">{fmt(g.inW)}</td><td className="p-3">{fmt(g.outW)}</td>
                  <td className="p-3 font-bold text-primary">{fmt(g.owned)}</td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>

      <div className="panel overflow-x-auto">
        <div className="flex items-center justify-between p-4">
          <h3 className="font-bold">رصيد كل مادة في كل مستودع (كغ)</h3>
          <Button variant="secondary" className="gap-2" onClick={exportCsv}><Download className="size-4" /> تصدير التقرير</Button>
        </div>
        <table className="w-full min-w-[640px] text-sm">
          <thead className="bg-secondary/60 text-xs text-muted-foreground">
            <tr><th className="p-3 text-start">المادة</th>{warehouses.map((w) => <th key={w.id} className="p-3 text-start">{w.name}</th>)}<th className="p-3 text-start">الإجمالي</th></tr>
          </thead>
          <tbody>
            {[...report.byMat.entries()].sort((a, b) => a[0].localeCompare(b[0], "ar")).map(([mat, m]) => {
              const total = warehouses.reduce((s, w) => s + (m[w.id] ?? 0), 0);
              return (
                <tr key={mat} className="border-t border-border/60">
                  <td className="p-3 font-semibold">{mat}</td>
                  {warehouses.map((w) => <td key={w.id} className={`p-3 ${(m[w.id] ?? 0) < 0 ? "text-destructive" : ""}`}>{fmt(m[w.id] ?? 0)}</td>)}
                  <td className="p-3 font-bold text-primary">{fmt(total)}</td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
    </div>
  );
}
