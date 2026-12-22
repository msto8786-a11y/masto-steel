import { useMemo, useState } from "react";
import { createFileRoute } from "@tanstack/react-router";
import { useQuery } from "@tanstack/react-query";
import { Download, Search } from "lucide-react";
import { AppShell } from "@/components/AppShell";
import { InvoiceDetails } from "@/components/InvoiceDetails";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { useCurrentStaff } from "@/lib/session";
import { canViewInvoicePrices } from "@/lib/invoice-visibility";
import { exportToExcel } from "@/lib/excel";
import { supabase } from "@/integrations/supabase/client";

export const Route = createFileRoute("/_authenticated/invoices")({
  head: () => ({ meta: [
    { title: "سجل الفواتير | مسطو ستيل" },
    { name: "description", content: "سجل فواتير مسطو ستيل مع تفاصيل العملاء والمواد والأوزان." },
    { property: "og:title", content: "سجل الفواتير | مسطو ستيل" },
    { property: "og:description", content: "استعراض الفواتير وتفاصيلها حسب التاريخ والعميل." },
    { property: "og:type", content: "website" },
    { name: "twitter:card", content: "summary_large_image" },
  ] }),
  component: Invoices,
});

function Invoices() {
  const { data: staff } = useCurrentStaff();
  const showPrices = canViewInvoicePrices(staff?.role);
  const [from, setFrom] = useState("");
  const [to, setTo] = useState("");
  const [term, setTerm] = useState("");
  const [id, setId] = useState<string | null>(null);
  const { data: rows = [], isLoading, error } = useQuery({
    queryKey: ["invoice-history", from, to],
    queryFn: async () => {
      let q = supabase.from("invoices").select("id, invoice_number, customer_name, created_at, total").order("created_at", { ascending: false });
      if (from) q = q.gte("created_at", new Date(`${from}T00:00:00`).toISOString());
      if (to) q = q.lte("created_at", new Date(`${to}T23:59:59.999`).toISOString());
      const { data, error } = await q;
      if (error) throw error;
      return data;
    },
  });
  const { data: prices = [] } = useQuery({
    queryKey: ["invoice-history-prices", from, to, staff?.role],
    enabled: showPrices,
    queryFn: async () => {
      if (!showPrices) throw new Error("غير مسموح");
      let q = supabase.from("invoices").select("id, priced, priced_total").order("created_at", { ascending: false });
      if (from) q = q.gte("created_at", new Date(`${from}T00:00:00`).toISOString());
      if (to) q = q.lte("created_at", new Date(`${to}T23:59:59.999`).toISOString());
      const { data, error } = await q;
      if (error) throw error;
      return data;
    },
  });
  const filtered = useMemo(() => {
    const t = term.trim().toLowerCase();
    if (!t) return rows;
    return rows.filter((r) => [r.invoice_number, r.customer_name].some((v) => String(v ?? "").toLowerCase().includes(t)));
  }, [rows, term]);
  function handleExport() {
    exportToExcel(
      `masto-invoices-${new Date().toISOString().slice(0, 10)}`,
      "سجل الفواتير",
      showPrices ? ["رقم الفاتورة", "العميل", "التاريخ", "الوزن (كغ)", "المبلغ"] : ["رقم الفاتورة", "العميل", "التاريخ", "الوزن (كغ)"],
      filtered.map((r) => {
        const p = prices.find((x) => x.id === r.id);
        const base = [r.invoice_number, r.customer_name, new Date(r.created_at).toLocaleString("en-GB"), Number(r.total)];
        return showPrices ? [...base, p?.priced ? Number(p.priced_total ?? 0) : "غير مسعّرة"] : base;
      }),
    );
  }
  return <AppShell title="سجل الفواتير" backTo="/services">
    <div className="panel mb-4 flex flex-wrap items-end gap-3 p-4">
      <div className="space-y-1.5"><Label htmlFor="invoice-from">من تاريخ</Label><Input id="invoice-from" type="date" value={from} onChange={(e) => setFrom(e.target.value)} /></div>
      <div className="space-y-1.5"><Label htmlFor="invoice-to">إلى تاريخ</Label><Input id="invoice-to" type="date" value={to} min={from || undefined} onChange={(e) => setTo(e.target.value)} /></div>
      <div className="relative min-w-[200px] flex-1">
        <Search className="pointer-events-none absolute start-3 top-3 size-4 text-muted-foreground" />
        <Input value={term} onChange={(e) => setTerm(e.target.value)} placeholder="بحث برقم الفاتورة أو العميل..." className="ps-9" />
      </div>
      <Button variant="secondary" className="gap-1.5" onClick={handleExport}><Download className="size-4" />تصدير Excel (.xlsx)</Button>
    </div>
    {error ? <p role="alert" className="p-4 text-destructive">تعذر تحميل الفواتير، أعد المحاولة</p> : isLoading ? <p className="p-4 text-muted-foreground">جارٍ التحميل…</p> : !filtered.length ? <p className="p-4 text-muted-foreground">لا توجد فواتير في هذه الفترة</p> : <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
      {filtered.map((r) => <div key={r.id} className="panel space-y-3 p-4">
        <div className="flex items-center justify-between gap-2"><span dir="ltr" className="font-mono font-bold text-primary">{r.invoice_number}</span><span className="text-xs text-muted-foreground">{new Date(r.created_at).toLocaleString("en-GB")}</span></div>
        <p className="break-words font-semibold">{r.customer_name}</p>
        <p className="text-sm">الوزن: {Number(r.total).toLocaleString("en-GB")} كغ</p>
        {showPrices ? <p className="text-sm text-muted-foreground">{prices.find((price) => price.id === r.id)?.priced ? `المبلغ: ${Number(prices.find((price) => price.id === r.id)?.priced_total ?? 0).toLocaleString("en-GB")}` : "غير مسعّرة"}</p> : null}
        <Button variant="secondary" className="w-full" onClick={() => setId(r.id)}>تفاصيل الفاتورة</Button>
      </div>)}
    </div>}
    <InvoiceDetails id={id} onClose={() => setId(null)} />
  </AppShell>;
}