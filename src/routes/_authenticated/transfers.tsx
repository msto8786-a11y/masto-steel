import { useMemo, useState } from "react";
import { createFileRoute } from "@tanstack/react-router";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { ArrowLeftRight, CheckCircle2, Copy, Download, Eye, Loader2, Plus, Search, Trash2, XCircle } from "lucide-react";
import { toast } from "sonner";
import { AppShell } from "@/components/AppShell";
import { DirectorySelect } from "@/components/DirectorySelect";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { supabase } from "@/integrations/supabase/client";
import { displaySpec } from "@/lib/catalog";
import { todayInput } from "@/lib/date-range";
import { exportToExcel } from "@/lib/excel";
import { requireRoleHome } from "@/lib/role-guard";
import { useCurrentStaff } from "@/lib/session";

export const Route = createFileRoute("/_authenticated/transfers")({
  beforeLoad: () => requireRoleHome("keeper"),
  head: () => ({
    meta: [
      { title: "المناقلة بين المستودعات | مسطو ستيل" },
      { name: "description", content: "طلب مناقلة مخزون بين المستودعات مع رمز تحقق (OTP) لتأكيد الاستلام." },
    ],
  }),
  component: TransfersPage,
});

type TransferItemDraft = { material: string; material_spec: string; stock_class: "standard" | "sheets"; weight: string };
type TransferRow = {
  id: string;
  transfer_code: string;
  source_warehouse_id: string;
  destination_warehouse_id: string;
  status: "pending" | "completed" | "cancelled";
  items: { material: string; material_spec?: string | null; stock_class?: string; weight: number }[];
  total_weight: number;
  driver_name: string;
  vehicle_number: string;
  notes: string;
  created_by_name: string;
  created_at: string;
  completed_by_name: string | null;
  completed_at: string | null;
  cancel_reason: string;
};

const STATUS_LABEL: Record<TransferRow["status"], string> = {
  pending: "بانتظار الاستلام",
  completed: "مكتملة",
  cancelled: "ملغاة",
};
const STATUS_CLASS: Record<TransferRow["status"], string> = {
  pending: "bg-amber-500/15 text-amber-600 dark:text-amber-400",
  completed: "bg-primary/15 text-primary",
  cancelled: "bg-destructive/15 text-destructive",
};

function TransfersPage() {
  const { data: staff } = useCurrentStaff();
  const isAdmin = staff?.role === "admin";
  const qc = useQueryClient();

  const [sourceWh, setSourceWh] = useState("");
  const [destWh, setDestWh] = useState("");
  const [driver, setDriver] = useState("");
  const [vehicle, setVehicle] = useState("");
  const [notes, setNotes] = useState("");
  const [items, setItems] = useState<TransferItemDraft[]>([{ material: "", material_spec: "", stock_class: "standard", weight: "" }]);
  const [createdOtp, setCreatedOtp] = useState<{ transfer_code: string; verification_code: string } | null>(null);
  const [confirmTarget, setConfirmTarget] = useState<TransferRow | null>(null);
  const [otpInput, setOtpInput] = useState("");
  const [statusFilter, setStatusFilter] = useState<"all" | TransferRow["status"]>("all");
  const [term, setTerm] = useState("");

  const effectiveSource = isAdmin ? (sourceWh || staff?.warehouse?.id || "") : (staff?.warehouse?.id ?? "");

  const { data: warehouses = [] } = useQuery({
    queryKey: ["active-warehouses-rpc"],
    queryFn: async () => {
      const { data, error } = await (supabase as any).rpc("list_active_warehouses");
      if (error) throw error;
      return (data ?? []) as { id: string; name: string }[];
    },
  });

  const whName = (id: string) => warehouses.find((w) => w.id === id)?.name ?? "—";

  const { data: stockMovements = [] } = useQuery({
    queryKey: ["transfer-stock", effectiveSource],
    enabled: !!effectiveSource,
    queryFn: async () => {
      const { data, error } = await (supabase as any)
        .from("movements")
        .select("kind, weight, material, material_spec, stock_class")
        .eq("warehouse_id", effectiveSource)
        .eq("ownership", "owned")
        .neq("stock_class", "scrap")
        .limit(5000);
      if (error) throw error;
      return (data ?? []) as { kind: string; weight: number; material: string; material_spec: string | null; stock_class: string }[];
    },
  });

  const available = useMemo(() => {
    const map = new Map<string, { material: string; material_spec: string; stock_class: "standard" | "sheets"; balance: number }>();
    for (const m of stockMovements) {
      const spec = (m.material_spec ?? "").trim();
      const cls = m.stock_class === "sheets" ? "sheets" : "standard";
      const key = `${m.material.trim()}|${spec}|${cls}`;
      const prev = map.get(key) ?? { material: m.material.trim(), material_spec: spec, stock_class: cls, balance: 0 };
      prev.balance += m.kind === "import" ? Number(m.weight) : -Number(m.weight);
      map.set(key, prev);
    }
    return [...map.values()].filter((x) => x.balance > 0.001).sort((a, b) => a.material.localeCompare(b.material, "ar"));
  }, [stockMovements]);

  const { data: transfers = [], isLoading } = useQuery({
    queryKey: ["warehouse-transfers"],
    queryFn: async () => {
      const { data, error } = await (supabase as any)
        .from("warehouse_transfers")
        .select("*")
        .order("created_at", { ascending: false })
        .limit(200);
      if (error) throw error;
      return (data ?? []) as TransferRow[];
    },
  });

  const filteredTransfers = useMemo(() => {
    const q = term.trim().toLowerCase();
    return transfers.filter((t) => {
      if (statusFilter !== "all" && t.status !== statusFilter) return false;
      if (!q) return true;
      return [t.transfer_code, t.driver_name, t.vehicle_number, t.notes, whName(t.source_warehouse_id), whName(t.destination_warehouse_id)]
        .filter(Boolean)
        .some((v) => String(v).toLowerCase().includes(q));
    });
  }, [transfers, statusFilter, term, warehouses]);

  function exportTransfersExcel() {
    exportToExcel(
      `masto-transfers-${todayInput()}`,
      "المناقلات",
      ["الرمز", "الحالة", "المصدر", "الوجهة", "الوزن (كغ)", "الأصناف", "السائق", "المركبة", "التاريخ"],
      filteredTransfers.map((t) => [
        t.transfer_code,
        STATUS_LABEL[t.status],
        whName(t.source_warehouse_id),
        whName(t.destination_warehouse_id),
        Number(t.total_weight),
        t.items.map((i) => `${i.material} (${i.weight})`).join("، "),
        t.driver_name || "",
        t.vehicle_number || "",
        new Date(t.created_at).toLocaleString("en-GB"),
      ]),
    );
  }

  const create = useMutation({
    mutationFn: async () => {
      if (!effectiveSource) throw new Error("حدد المستودع المصدر");
      if (!destWh || destWh === effectiveSource) throw new Error("اختر مستودع وجهة مختلفاً عن المصدر");
      const clean = items
        .filter((i) => i.material && Number(i.weight) > 0)
        .map((i) => ({
          material: i.material,
          material_spec: i.material_spec || null,
          stock_class: i.stock_class,
          weight: Number(i.weight),
        }));
      if (clean.length === 0) throw new Error("أضف صنفاً واحداً على الأقل مع وزن موجب");
      const { data, error } = await (supabase as any).rpc("create_warehouse_transfer", {
        p_dest: destWh,
        p_items: clean,
        p_driver: driver,
        p_vehicle: vehicle,
        p_notes: notes,
        p_source: isAdmin ? effectiveSource : null,
      });
      if (error) throw new Error(error.message);
      return data as { id: string; transfer_code: string; verification_code: string; total_weight: number };
    },
    onSuccess: (res) => {
      setCreatedOtp({ transfer_code: res.transfer_code, verification_code: res.verification_code });
      setItems([{ material: "", material_spec: "", stock_class: "standard", weight: "" }]);
      setNotes("");
      qc.invalidateQueries({ queryKey: ["warehouse-transfers"] });
      toast.success(`تم إنشاء طلب المناقلة ${res.transfer_code}`);
    },
    onError: (e: Error) => toast.error(e.message),
  });

  const confirm = useMutation({
    mutationFn: async () => {
      if (!confirmTarget) throw new Error("اختر المناقلة");
      if (!otpInput.trim()) throw new Error("أدخل رمز التحقق");
      const { error } = await (supabase as any).rpc("confirm_warehouse_transfer", {
        p_id: confirmTarget.id,
        p_code: otpInput.trim(),
      });
      if (error) throw new Error(error.message);
    },
    onSuccess: () => {
      toast.success("تم تأكيد الاستلام وتحديث أرصدة المستودعين");
      setConfirmTarget(null);
      setOtpInput("");
      qc.invalidateQueries({ queryKey: ["warehouse-transfers"] });
      qc.invalidateQueries({ queryKey: ["transfer-stock"] });
      qc.invalidateQueries({ queryKey: ["ledger"] });
      qc.invalidateQueries({ queryKey: ["inventory"] });
    },
    onError: (e: Error) => toast.error(e.message),
  });

  const cancel = useMutation({
    mutationFn: async (id: string) => {
      const { error } = await (supabase as any).rpc("cancel_warehouse_transfer", { p_id: id, p_reason: "إلغاء من الواجهة" });
      if (error) throw new Error(error.message);
    },
    onSuccess: () => {
      toast.success("تم إلغاء طلب المناقلة");
      qc.invalidateQueries({ queryKey: ["warehouse-transfers"] });
    },
    onError: (e: Error) => toast.error(e.message),
  });

  async function revealCode(t: TransferRow) {
    const { data, error } = await (supabase as any).rpc("get_transfer_verification_code", { p_id: t.id });
    if (error) {
      toast.error(error.message);
      return;
    }
    if (!data) {
      toast.warning("الرمز غير متاح لهذه المناقلة");
      return;
    }
    setCreatedOtp({ transfer_code: t.transfer_code, verification_code: String(data) });
  }

  function updateItem(idx: number, patch: Partial<TransferItemDraft>) {
    setItems((prev) => prev.map((it, i) => (i === idx ? { ...it, ...patch } : it)));
  }

  return (
    <AppShell title="المناقلة بين المستودعات" subtitle="نقل مخزون مع رمز تحقق (OTP)" backTo="/dashboard">
      <div className="space-y-5">
        {createdOtp ? (
          <div className="panel border-primary bg-primary/10 p-5">
            <div className="flex flex-wrap items-center justify-between gap-3">
              <div>
                <p className="text-sm font-bold text-primary">رمز التحقق للمناقلة {createdOtp.transfer_code}</p>
                <p className="text-xs text-muted-foreground">سلّم هذا الرمز لمستودع الوجهة؛ لن تُحدَّث الأرصدة إلا بعد إدخاله وتأكيد الاستلام.</p>
              </div>
              <div className="flex items-center gap-2">
                <span dir="ltr" className="rounded-lg bg-background px-4 py-2 font-mono text-2xl font-black tracking-[0.25em] text-primary">
                  {createdOtp.verification_code}
                </span>
                <Button
                  size="icon"
                  variant="secondary"
                  aria-label="نسخ الرمز"
                  onClick={() => {
                    navigator.clipboard?.writeText(createdOtp.verification_code);
                    toast.success("تم نسخ رمز التحقق");
                  }}
                >
                  <Copy className="size-4" />
                </Button>
                <Button variant="ghost" size="sm" onClick={() => setCreatedOtp(null)}>إخفاء</Button>
              </div>
            </div>
          </div>
        ) : null}

        <form
          className="panel space-y-4 p-5"
          onSubmit={(e) => {
            e.preventDefault();
            create.mutate();
          }}
        >
          <h2 className="flex items-center gap-2 text-lg font-bold">
            <ArrowLeftRight className="size-5 text-primary" />
            طلب مناقلة جديد
          </h2>
          <div className="grid gap-3 sm:grid-cols-2">
            {isAdmin ? (
              <div className="space-y-1.5">
                <Label htmlFor="tr-src">المستودع المصدر *</Label>
                <select
                  id="tr-src"
                  required
                  value={effectiveSource}
                  onChange={(e) => { setSourceWh(e.target.value); setItems([{ material: "", material_spec: "", stock_class: "standard", weight: "" }]); }}
                  className="h-10 w-full rounded-md border border-input bg-secondary px-3 text-sm"
                >
                  <option value="">— اختر المصدر —</option>
                  {warehouses.map((w) => <option key={w.id} value={w.id}>{w.name}</option>)}
                </select>
              </div>
            ) : (
              <div className="space-y-1.5">
                <Label>المستودع المصدر</Label>
                <Input value={staff?.warehouse?.name ?? "—"} disabled />
              </div>
            )}
            <div className="space-y-1.5">
              <Label htmlFor="tr-dst">المستودع الوجهة *</Label>
              <select
                id="tr-dst"
                required
                value={destWh}
                onChange={(e) => setDestWh(e.target.value)}
                className="h-10 w-full rounded-md border border-input bg-secondary px-3 text-sm"
              >
                <option value="">— اختر الوجهة —</option>
                {warehouses.filter((w) => w.id !== effectiveSource).map((w) => (
                  <option key={w.id} value={w.id}>{w.name}</option>
                ))}
              </select>
            </div>
          </div>

          <div className="space-y-2">
            <div className="flex items-center justify-between">
              <Label>الأصناف المطلوب نقلها</Label>
              <Button
                type="button"
                variant="secondary"
                size="sm"
                className="gap-1"
                onClick={() => setItems((p) => [...p, { material: "", material_spec: "", stock_class: "standard", weight: "" }])}
              >
                <Plus className="size-4" />
                إضافة صنف
              </Button>
            </div>
            {available.length === 0 ? (
              <p className="text-xs text-muted-foreground">لا يوجد رصيد متوفر في المستودع المصدر حالياً.</p>
            ) : null}
            {items.map((it, idx) => {
              const selectedKey = it.material ? `${it.material}|${it.material_spec}|${it.stock_class}` : "";
              const found = available.find((a) => `${a.material}|${a.material_spec}|${a.stock_class}` === selectedKey);
              return (
                <div key={idx} className="grid gap-2 sm:grid-cols-[1fr_140px_auto]">
                  <select
                    required
                    value={selectedKey}
                    onChange={(e) => {
                      const [material = "", material_spec = "", cls = "standard"] = e.target.value.split("|");
                      updateItem(idx, { material, material_spec, stock_class: cls === "sheets" ? "sheets" : "standard" });
                    }}
                    className="h-10 w-full rounded-md border border-input bg-secondary px-3 text-sm"
                  >
                    <option value="">— اختر الصنف من المخزون —</option>
                    {available.map((a) => (
                      <option key={`${a.material}|${a.material_spec}|${a.stock_class}`} value={`${a.material}|${a.material_spec}|${a.stock_class}`}>
                        {a.material} {a.material_spec ? `· ${displaySpec(a.material, a.material_spec)}` : ""} (متاح: {a.balance.toLocaleString("en-GB")} كغ)
                      </option>
                    ))}
                  </select>
                  <Input
                    type="number"
                    step="0.01"
                    min="0"
                    max={found?.balance}
                    required
                    placeholder="الوزن (كغ)"
                    value={it.weight}
                    onChange={(e) => updateItem(idx, { weight: e.target.value })}
                  />
                  {items.length > 1 ? (
                    <Button type="button" variant="ghost" size="icon" onClick={() => setItems((p) => p.filter((_, i) => i !== idx))}>
                      <Trash2 className="size-4 text-destructive" />
                    </Button>
                  ) : null}
                </div>
              );
            })}
          </div>

          <div className="grid gap-3 sm:grid-cols-2">
            <DirectorySelect id="tr-driver" kind="driver" label="اسم السائق" value={driver} onChange={setDriver} />
            <DirectorySelect id="tr-vehicle" kind="vehicle" label="رقم المركبة / السيارة" value={vehicle} onChange={setVehicle} />
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="tr-notes">ملاحظات</Label>
            <Textarea id="tr-notes" value={notes} onChange={(e) => setNotes(e.target.value)} rows={1} maxLength={1000} />
          </div>

          <Button type="submit" className="w-full gap-2" disabled={create.isPending}>
            {create.isPending ? <Loader2 className="size-4 animate-spin" /> : <ArrowLeftRight className="size-4" />}
            إنشاء طلب المناقلة وتوليد رمز التحقق
          </Button>
        </form>

        <div className="panel flex flex-wrap items-center gap-3 p-4">
          <select
            value={statusFilter}
            onChange={(e) => setStatusFilter(e.target.value as typeof statusFilter)}
            className="h-10 rounded-md border border-input bg-secondary px-3 text-sm"
          >
            <option value="all">كل الحالات</option>
            <option value="pending">بانتظار الاستلام</option>
            <option value="completed">مكتملة</option>
            <option value="cancelled">ملغاة</option>
          </select>
          <div className="relative min-w-[200px] flex-1">
            <Search className="pointer-events-none absolute start-3 top-3 size-4 text-muted-foreground" />
            <Input value={term} onChange={(e) => setTerm(e.target.value)} placeholder="بحث برمز المناقلة، المستودع، السائق أو المركبة..." className="ps-9" />
          </div>
          <Button variant="secondary" className="gap-1.5" onClick={exportTransfersExcel}>
            <Download className="size-4" />
            تصدير Excel (.xlsx)
          </Button>
        </div>

        <div className="panel overflow-x-auto">
          <table className="w-full min-w-[900px] text-sm">
            <thead className="bg-secondary/60 text-xs text-muted-foreground">
              <tr>
                <th className="p-3 text-start">الرمز</th>
                <th className="p-3 text-start">الحالة</th>
                <th className="p-3 text-start">من ← إلى</th>
                <th className="p-3 text-start">الأصناف والوزن</th>
                <th className="p-3 text-start">السائق / المركبة</th>
                <th className="p-3 text-start">التاريخ</th>
                <th className="p-3 text-start">إجراءات</th>
              </tr>
            </thead>
            <tbody>
              {isLoading ? (
                <tr><td colSpan={7} className="p-8 text-center text-muted-foreground">جارٍ التحميل…</td></tr>
              ) : filteredTransfers.length === 0 ? (
                <tr><td colSpan={7} className="p-8 text-center text-muted-foreground">لا توجد طلبات مناقلة</td></tr>
              ) : (
                filteredTransfers.map((t) => {
                  const canConfirm = t.status === "pending" && (isAdmin || staff?.warehouse?.id === t.destination_warehouse_id);
                  const canManageSource = t.status === "pending" && (isAdmin || staff?.warehouse?.id === t.source_warehouse_id);
                  return (
                    <tr key={t.id} className="border-t border-border/60">
                      <td className="p-3 font-mono text-xs font-bold text-primary">{t.transfer_code}</td>
                      <td className="p-3">
                        <span className={`rounded px-2 py-0.5 text-xs font-bold ${STATUS_CLASS[t.status]}`}>
                          {STATUS_LABEL[t.status]}
                        </span>
                      </td>
                      <td className="p-3 text-xs">
                        {whName(t.source_warehouse_id)} <span className="text-muted-foreground">←</span> {whName(t.destination_warehouse_id)}
                      </td>
                      <td className="p-3 text-xs">
                        <p className="font-bold text-primary">{Number(t.total_weight).toLocaleString("en-GB")} كغ</p>
                        <p className="text-muted-foreground">
                          {t.items.map((i) => `${i.material} (${Number(i.weight).toLocaleString("en-GB")})`).join("، ")}
                        </p>
                      </td>
                      <td className="p-3 text-xs">{[t.driver_name, t.vehicle_number].filter(Boolean).join(" / ") || "—"}</td>
                      <td className="whitespace-nowrap p-3 text-xs text-muted-foreground">{new Date(t.created_at).toLocaleString("en-GB")}</td>
                      <td className="p-3">
                        <div className="flex flex-wrap gap-1.5">
                          {canConfirm ? (
                            <Button size="sm" className="gap-1" onClick={() => { setConfirmTarget(t); setOtpInput(""); }}>
                              <CheckCircle2 className="size-3.5" />
                              تأكيد بالرمز
                            </Button>
                          ) : null}
                          {canManageSource ? (
                            <>
                              <Button size="sm" variant="secondary" className="gap-1" onClick={() => revealCode(t)}>
                                <Eye className="size-3.5" />
                                الرمز
                              </Button>
                              <Button size="sm" variant="ghost" className="gap-1 text-destructive" onClick={() => cancel.mutate(t.id)} disabled={cancel.isPending}>
                                <XCircle className="size-3.5" />
                                إلغاء
                              </Button>
                            </>
                          ) : null}
                        </div>
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>
      </div>

      <Dialog open={!!confirmTarget} onOpenChange={(o) => !confirm.isPending && !o && setConfirmTarget(null)}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>تأكيد استلام المناقلة {confirmTarget?.transfer_code}</DialogTitle>
            <DialogDescription>
              أدخل رمز التحقق المكوّن من 6 أرقام الصادر عن المستودع المصدر لإتمام الاستلام وتحديث الأرصدة نهائياً.
            </DialogDescription>
          </DialogHeader>
          <form
            className="space-y-3"
            onSubmit={(e) => {
              e.preventDefault();
              confirm.mutate();
            }}
          >
            <div className="space-y-1.5">
              <Label htmlFor="otp-input">رمز التحقق (OTP)</Label>
              <Input
                id="otp-input"
                inputMode="numeric"
                autoComplete="off"
                dir="ltr"
                maxLength={12}
                required
                value={otpInput}
                onChange={(e) => setOtpInput(e.target.value)}
                placeholder="123456"
                className="text-center font-mono text-xl tracking-[0.3em]"
              />
            </div>
            <DialogFooter>
              <Button type="submit" className="w-full gap-2" disabled={confirm.isPending}>
                {confirm.isPending ? <Loader2 className="size-4 animate-spin" /> : <CheckCircle2 className="size-4" />}
                تأكيد الاستلام وتحديث الأرصدة
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </AppShell>
  );
}
