import { useState } from "react";
import { createFileRoute } from "@tanstack/react-router";
import { useQuery } from "@tanstack/react-query";
import { AppShell } from "@/components/AppShell";
import { InvoiceDetails } from "@/components/InvoiceDetails";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { useCurrentStaff } from "@/lib/session";
import { canViewInvoicePrices } from "@/lib/invoice-visibility";
import { supabase } from "@/integrations/supabase/client";

export const Route = createFileRoute("/_authenticated/invoices")({
  head: () => ({ meta: [
    { title: "سجل الفواتير | ماستو ستيل" },
    { name: "description", content: "سجل فواتير ماستو ستيل مع تفاصيل العملاء والمواد والأوزان." },
    { property: "og:title", content: "سجل الفواتير | ماستو ستيل" },
    { property: "og:description", content: "استعراض الفواتير وتفاصيلها حسب التاريخ والعميل." },
    { property: "og:type", content: "website" },
    { name: "twitter:card", content: "summary_large_image" },
  ] }),
  component: Invoices,
});

function Invoices() {
  const { data: staff } = useCurrentStaff();
  const showPrices = canViewInvoicePrices(staff?.role);
  const [term, setTerm] = useState("");
  const [from, setFrom] = useState("");
  const [to, setTo] = useState("");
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
  const filtered = rows.filter((r) => [r.invoice_number, r.customer_name].some((v) => v.toLowerCase().includes(term.trim().toLowerCase())));
  return <AppShell title="سجل الفواتير" backTo="/services">
    <div className="mb-4 grid gap-3 sm:grid-cols-3">
      <div className="space-y-2"><Label htmlFor="invoice-search">بحث</Label><Input id="invoice-search" value={term} onChange={(e) => setTerm(e.target.value)} placeholder="رقم الفاتورة أو العميل" /></div>
      <div className="space-y-2"><Label htmlFor="invoice-from">من تاريخ</Label><Input id="invoice-from" type="date" value={from} onChange={(e) => setFrom(e.target.value)} /></div>
      <div className="space-y-2"><Label htmlFor="invoice-to">إلى تاريخ</Label><Input id="invoice-to" type="date" value={to} min={from || undefined} onChange={(e) => setTo(e.target.value)} /></div>
    </div>
    {error ? <p role="alert" className="p-4 text-destructive">تعذر تحميل الفواتير، أعد المحاولة</p> : isLoading ? <p className="p-4 text-muted-foreground">جارٍ التحميل…</p> : !filtered.length ? <p className="p-4 text-muted-foreground">لا توجد فواتير في هذه الفترة</p> : <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
      {filtered.map((r) => <div key={r.id} className="panel space-y-3 p-4">
        <div className="flex items-center justify-between gap-2"><span dir="ltr" className="font-mono font-bold text-primary">{r.invoice_number}</span><span className="text-xs text-muted-foreground">{new Date(r.created_at).toLocaleString("ar-EG")}</span></div>
        <p className="break-words font-semibold">{r.customer_name}</p>
        <p className="text-sm">الوزن: {Number(r.total).toLocaleString("ar-EG")} كغ</p>
        {showPrices ? <p className="text-sm text-muted-foreground">{prices.find((price) => price.id === r.id)?.priced ? `المبلغ: ${Number(prices.find((price) => price.id === r.id)?.priced_total ?? 0).toLocaleString("ar-EG")}` : "غير مسعّرة"}</p> : null}
        <Button variant="secondary" className="w-full" onClick={() => setId(r.id)}>تفاصيل الفاتورة</Button>
      </div>)}
    </div>}
    <InvoiceDetails id={id} onClose={() => setId(null)} />
  </AppShell>;
}