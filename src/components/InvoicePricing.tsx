import { useMemo, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { BadgeDollarSign, CheckCircle2, Clock, Loader2, Search } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { supabase } from "@/integrations/supabase/client";
import { displaySpec } from "@/lib/catalog";
import { useWarehouses } from "@/lib/session";

type InvoiceItemRow = {
  id: string;
  material: string;
  material_spec: string | null;
  weight: number | null;
  quantity: number | null;
  unit_price: number | null;
  line_total: number | null;
};

type PricingInvoiceRow = {
  id: string;
  invoice_number: string;
  customer_name: string;
  driver_name: string | null;
  vehicle_number: string | null;
  total: number;
  priced: boolean;
  priced_total: number | null;
  priced_at: string | null;
  priced_by_name: string | null;
  verified: boolean;
  created_at: string;
  warehouse_id: string | null;
  invoice_items: InvoiceItemRow[];
};

type Filter = "pending" | "priced" | "all";

export function InvoicePricing() {
  const qc = useQueryClient();
  const { data: warehouses = [] } = useWarehouses();
  const [filter, setFilter] = useState<Filter>("pending");
  const [term, setTerm] = useState("");
  const [active, setActive] = useState<PricingInvoiceRow | null>(null);
  const [prices, setPrices] = useState<Record<string, string>>({});
  const [bulkPrice, setBulkPrice] = useState("");
  const [reason, setReason] = useState("");

  const { data: rows = [], isLoading } = useQuery({
    queryKey: ["manager-pricing-invoices"],
    queryFn: async () => {
      const { data, error } = await (supabase as any)
        .from("invoices")
        .select("id, invoice_number, customer_name, driver_name, vehicle_number, total, priced, priced_total, priced_at, priced_by_name, verified, created_at, warehouse_id, invoice_items(id, material, material_spec, weight, quantity, unit_price, line_total)")
        .order("created_at", { ascending: false })
        .limit(300);
      if (error) throw error;
      return (data ?? []) as PricingInvoiceRow[];
    },
  });

  const { data: lastPrices = [] } = useQuery({
    queryKey: ["last-material-prices"],
    queryFn: async () => {
      const { data, error } = await (supabase as any).rpc("last_material_prices");
      if (error) throw error;
      return (data ?? []) as { material: string; unit_price: number; priced_at: string }[];
    },
  });

  const lastPriceMap = useMemo(() => {
    const map = new Map<string, number>();
    for (const lp of lastPrices) {
      map.set(lp.material.trim().toLowerCase(), Number(lp.unit_price));
    }
    return map;
  }, [lastPrices]);

  const pendingCount = rows.filter((r) => !r.priced).length;

  const filtered = useMemo(() => {
    const t = term.trim().toLowerCase();
    return rows.filter((r) => {
      if (filter === "pending" && r.priced) return false;
      if (filter === "priced" && !r.priced) return false;
      if (!t) return true;
      return [r.invoice_number, r.customer_name, r.driver_name, r.vehicle_number]
        .filter(Boolean)
        .some((v) => String(v).toLowerCase().includes(t));
    });
  }, [rows, filter, term]);

  function openPricing(inv: PricingInvoiceRow) {
    const init: Record<string, string> = {};
    for (const it of inv.invoice_items) {
      init[it.id] = it.unit_price !== null && it.unit_price !== undefined ? String(it.unit_price) : "";
    }
    setPrices(init);
    setBulkPrice("");
    setReason("");
    setActive(inv);
  }

  function applyBulk() {
    if (!active || !bulkPrice.trim()) return;
    const next: Record<string, string> = {};
    for (const it of active.invoice_items) next[it.id] = bulkPrice.trim();
    setPrices(next);
  }

  const grandTotal = useMemo(() => {
    if (!active) return 0;
    return active.invoice_items.reduce((sum, it) => {
      const p = Number(prices[it.id]);
      if (!Number.isFinite(p) || p < 0) return sum;
      return sum + Math.round(((Number(it.weight ?? 0) / 1000) * p) * 100) / 100;
    }, 0);
  }, [active, prices]);

  const save = useMutation({
    mutationFn: async () => {
      if (!active) throw new Error("اختر فاتورة");
      const payload = active.invoice_items.map((it) => {
        const raw = (prices[it.id] ?? "").trim();
        const val = Number(raw);
        if (raw === "" || !Number.isFinite(val) || val < 0) {
          throw new Error(`أدخل سعر الطن للبند: ${it.material}`);
        }
        return { item_id: it.id, unit_price: val };
      });
      if (active.priced && reason.trim().length < 3) {
        throw new Error("اكتب سبب تعديل السعر (3 أحرف على الأقل)");
      }
      const { data, error } = await (supabase as any).rpc("price_invoice", {
        p_invoice_id: active.id,
        p_prices: payload,
        p_reason: active.priced ? reason.trim() : null,
      });
      if (error) throw new Error(error.message);
      return data as { invoice_number: string; priced_total: number };
    },
    onSuccess: (res) => {
      toast.success(`تم حفظ تسعير الفاتورة ${res.invoice_number} (${Number(res.priced_total).toLocaleString("en-GB")})`);
      setActive(null);
      qc.invalidateQueries({ queryKey: ["manager-pricing-invoices"] });
      qc.invalidateQueries({ queryKey: ["manager-invoices"] });
      qc.invalidateQueries({ queryKey: ["priced-invoices"] });
      qc.invalidateQueries({ queryKey: ["last-material-prices"] });
    },
    onError: (e: Error) => toast.error(e.message),
  });

  const whName = (id: string | null) => warehouses.find((w) => w.id === id)?.name ?? "—";

  return (
    <div className="space-y-4">
      <div className="panel flex flex-wrap items-center gap-3 p-4">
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
            الكل ({rows.length})
          </Button>
        </div>
        <div className="relative min-w-[200px] flex-1">
          <Search className="pointer-events-none absolute start-3 top-3 size-4 text-muted-foreground" />
          <Input value={term} onChange={(e) => setTerm(e.target.value)} placeholder="بحث برقم الفاتورة أو العميل..." className="ps-9" />
        </div>
      </div>

      <div className="panel overflow-x-auto">
        <table className="w-full min-w-[820px] text-sm">
          <thead className="bg-secondary/60 text-xs text-muted-foreground">
            <tr>
              <th className="p-3 text-start">الفاتورة</th>
              <th className="p-3 text-start">المستودع</th>
              <th className="p-3 text-start">العميل</th>
              <th className="p-3 text-start">البنود</th>
              <th className="p-3 text-start">الوزن (كغ)</th>
              <th className="p-3 text-start">الحالة / المبلغ</th>
              <th className="p-3 text-start">التاريخ</th>
              <th className="p-3 text-start">إجراء</th>
            </tr>
          </thead>
          <tbody>
            {isLoading ? (
              <tr><td colSpan={8} className="p-8 text-center text-muted-foreground">جارٍ التحميل…</td></tr>
            ) : filtered.length === 0 ? (
              <tr><td colSpan={8} className="p-8 text-center text-muted-foreground">لا توجد فواتير مطابقة</td></tr>
            ) : (
              filtered.map((r) => (
                <tr key={r.id} className={`border-t border-border/60 ${r.priced ? "" : "bg-primary/5"}`}>
                  <td className="p-3 font-mono font-bold text-primary">{r.invoice_number}</td>
                  <td className="p-3 text-xs">{whName(r.warehouse_id)}</td>
                  <td className="p-3">{r.customer_name}</td>
                  <td className="p-3 text-xs text-muted-foreground">{r.invoice_items.length} بند</td>
                  <td className="p-3 font-semibold">{Number(r.total).toLocaleString("en-GB")}</td>
                  <td className="p-3">
                    {r.priced ? (
                      <div>
                        <span className="font-bold text-primary">{Number(r.priced_total ?? 0).toLocaleString("en-GB")}</span>
                        {r.priced_by_name ? <p className="text-[10px] text-muted-foreground">بواسطة: {r.priced_by_name}</p> : null}
                      </div>
                    ) : (
                      <span className="rounded bg-amber-500/15 px-2 py-0.5 text-xs font-bold text-amber-600 dark:text-amber-400">غير مسعّرة</span>
                    )}
                  </td>
                  <td className="whitespace-nowrap p-3 text-xs text-muted-foreground">{new Date(r.created_at).toLocaleDateString("en-GB")}</td>
                  <td className="p-3">
                    <Button size="sm" variant={r.priced ? "secondary" : "default"} className="gap-1.5" onClick={() => openPricing(r)}>
                      <BadgeDollarSign className="size-4" />
                      {r.priced ? "تعديل السعر" : "تسعير"}
                    </Button>
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>

      <Dialog open={!!active} onOpenChange={(o) => !save.isPending && !o && setActive(null)}>
        <DialogContent className="max-h-[90vh] max-w-2xl overflow-y-auto">
          <DialogHeader>
            <DialogTitle>{active?.priced ? "تعديل تسعير الفاتورة" : "تسعير الفاتورة"} {active?.invoice_number}</DialogTitle>
            <DialogDescription>
              العميل: {active?.customer_name} · الوزن الإجمالي: {Number(active?.total ?? 0).toLocaleString("en-GB")} كغ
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
              {active.invoice_items.length > 1 ? (
                <div className="flex flex-wrap items-end gap-2 rounded-md border border-border bg-secondary/40 p-3">
                  <div className="flex-1 space-y-1">
                    <Label htmlFor="bulk-price" className="text-xs">تطبيق سعر طن موحّد على كل البنود</Label>
                    <Input id="bulk-price" type="number" step="0.01" min="0" value={bulkPrice} onChange={(e) => setBulkPrice(e.target.value)} placeholder="سعر الطن" />
                  </div>
                  <Button type="button" variant="secondary" onClick={applyBulk}>تطبيق على الكل</Button>
                </div>
              ) : null}

              <div className="space-y-3">
                {active.invoice_items.map((it, idx) => {
                  const weight = Number(it.weight ?? 0);
                  const val = prices[it.id] ?? "";
                  const num = Number(val);
                  const lineTotal = val !== "" && Number.isFinite(num) && num >= 0 ? Math.round(((weight / 1000) * num) * 100) / 100 : 0;
                  const refPrice = lastPriceMap.get(it.material.trim().toLowerCase());
                  return (
                    <div key={it.id} className="rounded-md border border-border p-3">
                      <div className="flex flex-wrap items-start justify-between gap-2">
                        <div>
                          <p className="font-bold">{idx + 1}. {it.material}</p>
                          <p className="text-xs text-muted-foreground">
                            {displaySpec(it.material, it.material_spec) || "—"} · الوزن: <strong>{weight.toLocaleString("en-GB")} كغ</strong>
                            {it.quantity ? ` · العدد: ${it.quantity}` : ""}
                          </p>
                        </div>
                        {refPrice !== undefined ? (
                          <button
                            type="button"
                            onClick={() => setPrices((p) => ({ ...p, [it.id]: String(refPrice) }))}
                            className="rounded-full bg-primary/15 px-2.5 py-1 text-xs font-semibold text-primary hover:bg-primary/25"
                            title="انقر لاستخدام آخر سعر لهذه المادة"
                          >
                            آخر سعر: {refPrice.toLocaleString("en-GB")} / طن
                          </button>
                        ) : null}
                      </div>
                      <div className="mt-2 grid items-end gap-2 sm:grid-cols-[1fr_140px]">
                        <div className="space-y-1">
                          <Label htmlFor={`price-${it.id}`} className="text-xs">سعر الطن</Label>
                          <Input
                            id={`price-${it.id}`}
                            type="number"
                            step="0.01"
                            min="0"
                            required
                            value={val}
                            onChange={(e) => setPrices((p) => ({ ...p, [it.id]: e.target.value }))}
                            placeholder="0.00"
                          />
                        </div>
                        <div className="rounded-md bg-secondary/60 px-3 py-2 text-end text-xs">
                          <span className="block text-muted-foreground">الإجمالي</span>
                          <strong className="text-sm text-primary">{lineTotal.toLocaleString("en-GB")}</strong>
                        </div>
                      </div>
                    </div>
                  );
                })}
              </div>

              <div className="flex items-center justify-between rounded-md border border-primary/40 bg-primary/10 px-4 py-3">
                <span className="font-bold">المبلغ الإجمالي للفاتورة</span>
                <span className="text-xl font-black text-primary">{grandTotal.toLocaleString("en-GB")}</span>
              </div>

              {active.priced ? (
                <div className="space-y-1.5">
                  <Label htmlFor="price-reason">سبب تعديل السعر *</Label>
                  <Textarea
                    id="price-reason"
                    required
                    value={reason}
                    onChange={(e) => setReason(e.target.value)}
                    placeholder="مثال: تصحيح سعر الطن حسب الاتفاق الجديد"
                    rows={2}
                    maxLength={500}
                  />
                  <p className="text-xs text-muted-foreground">سيتم إعادة تعيين حالة تأكيد المحاسب ليراجع الفاتورة بعد التعديل.</p>
                </div>
              ) : null}

              <DialogFooter>
                <Button type="submit" className="w-full gap-2" disabled={save.isPending}>
                  {save.isPending ? <Loader2 className="size-4 animate-spin" /> : <BadgeDollarSign className="size-4" />}
                  {active.priced ? "حفظ التعديل وإرساله للمحاسب" : "اعتماد التسعير وإرساله للمحاسب"}
                </Button>
              </DialogFooter>
            </form>
          ) : null}
        </DialogContent>
      </Dialog>
    </div>
  );
}
