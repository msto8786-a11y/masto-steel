import { useMemo, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { BadgeDollarSign, CheckCircle2, Clock, Loader2, Search } from "lucide-react";
import { toast } from "sonner";
import { DateRangeFields } from "@/components/DateRangeFields";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { supabase } from "@/integrations/supabase/client";
import { displaySpec } from "@/lib/catalog";
import { rangeEndIso, rangeStartIso, todayInput } from "@/lib/date-range";
import { isOperationalMovement } from "@/lib/movement-log";
import { useWarehouses } from "@/lib/session";

type ImportRow = {
  id: string;
  created_at: string;
  qr_code: string;
  kind: string;
  material: string;
  material_spec: string | null;
  weight: number;
  party_name: string | null;
  driver_name: string | null;
  vehicle_number: string | null;
  warehouse_id: string | null;
  rolling_job_id: string | null;
  stock_class: string;
  return_of: string | null;
  transfer_id: string | null;
};

type PurchasePriceRow = {
  movement_id: string;
  unit_price: number;
  total_cost: number;
  notes: string;
  priced_by_name: string;
  priced_at: string;
  verified: boolean;
};

type Filter = "pending" | "priced" | "all";

export function PurchasePricing() {
  const qc = useQueryClient();
  const { data: warehouses = [] } = useWarehouses();
  const [from, setFrom] = useState(todayInput());
  const [to, setTo] = useState("");
  const [filter, setFilter] = useState<Filter>("pending");
  const [term, setTerm] = useState("");
  const [active, setActive] = useState<ImportRow | null>(null);
  const [unitPrice, setUnitPrice] = useState("");
  const [notes, setNotes] = useState("");
  const [reason, setReason] = useState("");

  const start = rangeStartIso(from) ?? new Date(0).toISOString();
  const end = rangeEndIso(to);

  const { data: imports = [], isLoading } = useQuery({
    queryKey: ["purchase-imports", start, end],
    queryFn: async () => {
      let q = (supabase as any)
        .from("movements")
        .select("id, created_at, qr_code, kind, material, material_spec, weight, party_name, driver_name, vehicle_number, warehouse_id, rolling_job_id, stock_class, return_of, transfer_id")
        .eq("kind", "import")
        .is("rolling_job_id", null)
        .is("return_of", null)
        .is("transfer_id", null)
        .neq("stock_class", "scrap")
        .gte("created_at", start)
        .order("created_at", { ascending: false })
        .limit(1000);
      if (end) q = q.lte("created_at", end);
      const { data, error } = await q;
      if (error) throw error;
      return ((data ?? []) as ImportRow[]).filter(isOperationalMovement);
    },
  });

  const { data: priceRows = [] } = useQuery({
    queryKey: ["import-purchase-prices"],
    queryFn: async () => {
      const { data, error } = await (supabase as any)
        .from("import_purchase_prices")
        .select("movement_id, unit_price, total_cost, notes, priced_by_name, priced_at, verified")
        .limit(5000);
      if (error) throw error;
      return (data ?? []) as PurchasePriceRow[];
    },
  });

  const { data: lastPrices = [] } = useQuery({
    queryKey: ["last-purchase-prices"],
    queryFn: async () => {
      const { data, error } = await (supabase as any).rpc("last_purchase_prices");
      if (error) throw error;
      return (data ?? []) as { material: string; unit_price: number; priced_at: string }[];
    },
  });

  const priceMap = useMemo(() => new Map(priceRows.map((p) => [p.movement_id, p])), [priceRows]);
  const lastPriceMap = useMemo(
    () => new Map(lastPrices.map((lp) => [lp.material.trim().toLowerCase(), Number(lp.unit_price)])),
    [lastPrices],
  );

  const pendingCount = imports.filter((r) => !priceMap.has(r.id)).length;

  const filtered = useMemo(() => {
    const t = term.trim().toLowerCase();
    return imports.filter((r) => {
      const priced = priceMap.has(r.id);
      if (filter === "pending" && priced) return false;
      if (filter === "priced" && !priced) return false;
      if (!t) return true;
      return [r.qr_code, r.material, r.party_name, r.driver_name, r.vehicle_number]
        .filter(Boolean)
        .some((v) => String(v).toLowerCase().includes(t));
    });
  }, [imports, priceMap, filter, term]);

  function openDialog(row: ImportRow) {
    const existing = priceMap.get(row.id);
    setActive(row);
    setUnitPrice(existing ? String(existing.unit_price) : "");
    setNotes(existing?.notes ?? "");
    setReason("");
  }

  const existingActive = active ? priceMap.get(active.id) : undefined;
  const computedTotal = useMemo(() => {
    if (!active) return 0;
    const p = Number(unitPrice);
    if (!Number.isFinite(p) || p < 0) return 0;
    return Math.round(((Number(active.weight) / 1000) * p) * 100) / 100;
  }, [active, unitPrice]);

  const save = useMutation({
    mutationFn: async () => {
      if (!active) throw new Error("اختر حركة وارد");
      const val = Number(unitPrice);
      if (unitPrice.trim() === "" || !Number.isFinite(val) || val < 0) {
        throw new Error("أدخل سعر شراء صحيح");
      }
      if (existingActive && reason.trim().length < 3) {
        throw new Error("اكتب سبب تعديل السعر (3 أحرف على الأقل)");
      }
      const { data, error } = await (supabase as any).rpc("price_import_purchase", {
        p_movement_id: active.id,
        p_unit_price: val,
        p_notes: notes.trim(),
        p_reason: existingActive ? reason.trim() : null,
      });
      if (error) throw new Error(error.message);
      return data as PurchasePriceRow;
    },
    onSuccess: (res) => {
      toast.success(`تم حفظ سعر شراء الوارد (${Number(res.total_cost).toLocaleString("en-GB")})`);
      setActive(null);
      qc.invalidateQueries({ queryKey: ["import-purchase-prices"] });
      qc.invalidateQueries({ queryKey: ["last-purchase-prices"] });
      qc.invalidateQueries({ queryKey: ["accountant-purchase-prices"] });
    },
    onError: (e: Error) => toast.error(e.message),
  });

  const whName = (id: string | null) => warehouses.find((w) => w.id === id)?.name ?? "—";
  const refPrice = active ? lastPriceMap.get(active.material.trim().toLowerCase()) : undefined;

  return (
    <div className="space-y-4">
      <div className="panel space-y-3 p-4">
        <div className="flex flex-wrap items-end gap-3">
          <DateRangeFields id="pur-mgr" from={from} to={to} onFrom={setFrom} onTo={setTo} />
          <div className="flex flex-wrap gap-2">
            <Button variant={filter === "pending" ? "default" : "secondary"} size="sm" className="gap-1.5" onClick={() => setFilter("pending")}>
              <Clock className="size-4" />
              بانتظار التسعير
              {pendingCount > 0 ? <span className="rounded-full bg-background/20 px-1.5 text-xs">{pendingCount}</span> : null}
            </Button>
            <Button variant={filter === "priced" ? "default" : "secondary"} size="sm" className="gap-1.5" onClick={() => setFilter("priced")}>
              <CheckCircle2 className="size-4" />
              مسعّرة
            </Button>
            <Button variant={filter === "all" ? "default" : "secondary"} size="sm" onClick={() => setFilter("all")}>
              الكل ({imports.length})
            </Button>
          </div>
          <div className="relative min-w-[200px] flex-1">
            <Search className="pointer-events-none absolute start-3 top-3 size-4 text-muted-foreground" />
            <Input value={term} onChange={(e) => setTerm(e.target.value)} placeholder="بحث بالرمز، المورّد، السائق أو المركبة..." className="ps-9" />
          </div>
        </div>
      </div>

      <div className="panel overflow-x-auto">
        <table className="w-full min-w-[920px] text-sm">
          <thead className="bg-secondary/60 text-xs text-muted-foreground">
            <tr>
              <th className="p-3 text-start">الرمز</th>
              <th className="p-3 text-start">المستودع</th>
              <th className="p-3 text-start">المادة والمواصفة</th>
              <th className="p-3 text-start">الوزن (كغ)</th>
              <th className="p-3 text-start">المورّد</th>
              <th className="p-3 text-start">السائق / المركبة</th>
              <th className="p-3 text-start">سعر الشراء / الإجمالي</th>
              <th className="p-3 text-start">التاريخ</th>
              <th className="p-3 text-start">إجراء</th>
            </tr>
          </thead>
          <tbody>
            {isLoading ? (
              <tr><td colSpan={9} className="p-8 text-center text-muted-foreground">جارٍ التحميل…</td></tr>
            ) : filtered.length === 0 ? (
              <tr><td colSpan={9} className="p-8 text-center text-muted-foreground">لا توجد واردات مطابقة</td></tr>
            ) : (
              filtered.map((r) => {
                const p = priceMap.get(r.id);
                return (
                  <tr key={r.id} className={`border-t border-border/60 ${p ? "" : "bg-primary/5"}`}>
                    <td className="p-3 font-mono text-xs font-bold text-primary">{r.qr_code}</td>
                    <td className="p-3 text-xs">{whName(r.warehouse_id)}</td>
                    <td className="p-3">{[r.material, displaySpec(r.material, r.material_spec)].filter(Boolean).join(" · ")}</td>
                    <td className="p-3 font-semibold">{Number(r.weight).toLocaleString("en-GB")}</td>
                    <td className="p-3">{r.party_name || "—"}</td>
                    <td className="p-3 text-xs">{[r.driver_name, r.vehicle_number].filter(Boolean).join(" / ") || "—"}</td>
                    <td className="p-3">
                      {p ? (
                        <div>
                          <span className="font-bold text-primary">{Number(p.total_cost).toLocaleString("en-GB")}</span>
                          <p className="text-[10px] text-muted-foreground">{Number(p.unit_price).toLocaleString("en-GB")} / طن</p>
                        </div>
                      ) : (
                        <span className="rounded bg-amber-500/15 px-2 py-0.5 text-xs font-bold text-amber-600 dark:text-amber-400">غير مسعّر</span>
                      )}
                    </td>
                    <td className="whitespace-nowrap p-3 text-xs text-muted-foreground">{new Date(r.created_at).toLocaleDateString("en-GB")}</td>
                    <td className="p-3">
                      <Button size="sm" variant={p ? "secondary" : "default"} className="gap-1.5" onClick={() => openDialog(r)}>
                        <BadgeDollarSign className="size-4" />
                        {p ? "تعديل" : "تسعير"}
                      </Button>
                    </td>
                  </tr>
                );
              })
            )}
          </tbody>
        </table>
      </div>

      <Dialog open={!!active} onOpenChange={(o) => !save.isPending && !o && setActive(null)}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>{existingActive ? "تعديل سعر شراء الوارد" : "تسعير شراء الوارد"} {active?.qr_code}</DialogTitle>
            <DialogDescription>
              {active ? `${active.material} · الوزن: ${Number(active.weight).toLocaleString("en-GB")} كغ · هذا السعر يظهر للمدير والمحاسب والإدارة فقط.` : ""}
            </DialogDescription>
          </DialogHeader>
          {active ? (
            <form
              className="space-y-4"
              onSubmit={(e) => {
                e.preventDefault();
                save.mutate();
              }}
            >
              <div className="rounded-md bg-secondary/50 p-3 text-xs space-y-1">
                <p><strong>المورّد:</strong> {active.party_name || "—"}</p>
                <p><strong>السائق / المركبة:</strong> {[active.driver_name, active.vehicle_number].filter(Boolean).join(" / ") || "—"}</p>
                <p><strong>المواصفة:</strong> {displaySpec(active.material, active.material_spec) || "—"}</p>
              </div>

              <div className="space-y-1.5">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <Label htmlFor="purchase-unit-price">سعر شراء الطن *</Label>
                  {refPrice !== undefined ? (
                    <button
                      type="button"
                      onClick={() => setUnitPrice(String(refPrice))}
                      className="rounded-full bg-primary/15 px-2.5 py-0.5 text-xs font-semibold text-primary hover:bg-primary/25"
                    >
                      آخر سعر شراء: {refPrice.toLocaleString("en-GB")} / طن
                    </button>
                  ) : null}
                </div>
                <Input
                  id="purchase-unit-price"
                  type="number"
                  step="0.01"
                  min="0"
                  required
                  value={unitPrice}
                  onChange={(e) => setUnitPrice(e.target.value)}
                  placeholder="0.00"
                />
              </div>

              <div className="flex items-center justify-between rounded-md border border-primary/40 bg-primary/10 px-4 py-3">
                <span className="font-bold">التكلفة الإجمالية للوارد</span>
                <span className="text-xl font-black text-primary">{computedTotal.toLocaleString("en-GB")}</span>
              </div>

              <div className="space-y-1.5">
                <Label htmlFor="purchase-notes">ملاحظات (اختياري)</Label>
                <Textarea id="purchase-notes" value={notes} onChange={(e) => setNotes(e.target.value)} rows={1} maxLength={1000} />
              </div>

              {existingActive ? (
                <div className="space-y-1.5">
                  <Label htmlFor="purchase-reason">سبب تعديل سعر الشراء *</Label>
                  <Textarea id="purchase-reason" required value={reason} onChange={(e) => setReason(e.target.value)} rows={2} maxLength={500} />
                  <p className="text-xs text-muted-foreground">سيتم إعادة تعيين تأكيد المحاسب ليراجع القيمة بعد التعديل.</p>
                </div>
              ) : null}

              <DialogFooter>
                <Button type="submit" className="w-full gap-2" disabled={save.isPending}>
                  {save.isPending ? <Loader2 className="size-4 animate-spin" /> : <BadgeDollarSign className="size-4" />}
                  {existingActive ? "حفظ تعديل سعر الشراء" : "اعتماد سعر الشراء وإرساله للمحاسب"}
                </Button>
              </DialogFooter>
            </form>
          ) : null}
        </DialogContent>
      </Dialog>
    </div>
  );
}
