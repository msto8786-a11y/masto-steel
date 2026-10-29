import { useMemo, useState } from "react";
import { createFileRoute } from "@tanstack/react-router";
import { useQuery } from "@tanstack/react-query";
import { Download, Search } from "lucide-react";
import { AppShell } from "@/components/AppShell";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { supabase } from "@/integrations/supabase/client";
import { Dialog, DialogContent, DialogHeader, DialogTitle } from "@/components/ui/dialog";

export const Route = createFileRoute("/_authenticated/ledger")({
  head: () => ({
    meta: [
      { title: "سجل الحركات | ماستو ستيل" },
      { name: "description", content: "تقرير تفاعلي بجميع حركات المستودع والفواتير مع تصفية بالتاريخ والنوع والبحث." },
      { property: "og:title", content: "سجل الحركات | ماستو ستيل" },
      { property: "og:description", content: "جدول شامل للواردات والصادرات والفواتير مع تصفية وبحث." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: Ledger,
});

type Preset = "today" | "yesterday" | "month" | "custom";

export type LedgerRow = {
  id: string;
  created_at: string;
  type: string;
  material: string;
  weight: number | null;
  ownership: string;
  party: string;
  ref: string;
};

function rangeFor(preset: Preset, from: string, to: string) {
  const start = new Date();
  const end = new Date();
  if (preset === "today") {
    start.setHours(0, 0, 0, 0);
  } else if (preset === "yesterday") {
    start.setDate(start.getDate() - 1);
    start.setHours(0, 0, 0, 0);
    end.setDate(end.getDate() - 1);
    end.setHours(23, 59, 59, 999);
  } else if (preset === "month") {
    start.setDate(start.getDate() - 30);
  } else {
    return {
      start: from ? new Date(from).toISOString() : new Date(0).toISOString(),
      end: to ? new Date(`${to}T23:59:59`).toISOString() : new Date().toISOString(),
    };
  }
  return { start: start.toISOString(), end: end.toISOString() };
}

function Ledger() {
  const [preset, setPreset] = useState<Preset>("today");
  const [from, setFrom] = useState("");
  const [to, setTo] = useState("");
  const [term, setTerm] = useState("");
  const [kind, setKind] = useState("all");
  const [invoiceId, setInvoiceId] = useState<string | null>(null);

  const { start, end } = useMemo(() => rangeFor(preset, from, to), [preset, from, to]);

  const { data: rows = [], isLoading } = useQuery({
    queryKey: ["ledger", start, end],
    queryFn: async (): Promise<LedgerRow[]> => {
      const [movements, invoices] = await Promise.all([
        supabase
          .from("movements")
          .select("id, created_at, kind, material, material_spec, weight, ownership, party_name, qr_code")
          .gte("created_at", start)
          .lte("created_at", end)
          .order("created_at", { ascending: false }),
        supabase
          .from("invoices")
          .select("id, created_at, customer_name, driver_name, total, invoice_number")
          .gte("created_at", start)
          .lte("created_at", end)
          .order("created_at", { ascending: false }),
      ]);
      if (movements.error) throw movements.error;
      if (invoices.error) throw invoices.error;

      const a: LedgerRow[] = (movements.data ?? []).map((m) => ({
        id: m.id,
        created_at: m.created_at,
        type: m.kind === "import" ? "وارد" : "صادر",
        material: [m.material, m.material_spec].filter(Boolean).join(" · "),
        weight: m.weight === null ? null : Number(m.weight),
        ownership: m.ownership === "owned" ? "ضمن الملاك" : "أمانة",
        party: m.party_name ?? "—",
        ref: m.qr_code,
      }));
      const b: LedgerRow[] = (invoices.data ?? []).map((i) => ({
        id: i.id,
        created_at: i.created_at,
        type: "فاتورة",
        material: "فاتورة مواد",
        weight: i.total === null ? null : Number(i.total),
        ownership: "—",
        party: [i.customer_name, i.driver_name].filter(Boolean).join(" / "),
        ref: i.invoice_number,
      }));
      return [...a, ...b].sort((x, y) => y.created_at.localeCompare(x.created_at));
    },
  });

  const filtered = rows.filter((r) => {
    const matchKind = kind === "all" || r.type === kind;
    const t = term.trim();
    const matchTerm =
      !t ||
      [r.material, r.party, r.ref, r.type].some((v) => v.toLowerCase().includes(t.toLowerCase()));
    return matchKind && matchTerm;
  });

  const totals = filtered.reduce(
    (acc, r) => {
      if (r.type === "وارد") acc.imports += r.weight ?? 0;
      if (r.type === "صادر") acc.exports += r.weight ?? 0;
      return acc;
    },
    { imports: 0, exports: 0 },
  );

  function exportCsv() {
    const header = ["التاريخ والوقت", "النوع", "المادة", "الوزن", "الملكية/الأمانة", "السائق/العميل", "الرمز"];
    const lines = filtered.map((r) =>
      [new Date(r.created_at).toLocaleString("ar-EG"), r.type, r.material, r.weight ?? "", r.ownership, r.party, r.ref]
        .map((v) => `"${String(v).replace(/"/g, '""')}"`)
        .join(","),
    );
    const csv = `\uFEFF${[header.join(","), ...lines].join("\n")}`;
    const url = URL.createObjectURL(new Blob([csv], { type: "text/csv;charset=utf-8" }));
    const link = document.createElement("a");
    link.href = url;
    link.download = `masto-ledger-${Date.now()}.csv`;
    link.click();
    URL.revokeObjectURL(url);
  }

  return (
    <AppShell title="سجل الحركات" subtitle="تقرير تفاعلي قابل للتصفية" backTo="/dashboard">
      <div className="panel mb-4 space-y-3 p-4">
        <div className="flex flex-wrap gap-2">
          {(
            [
              ["today", "اليوم"],
              ["yesterday", "أمس"],
              ["month", "آخر شهر"],
              ["custom", "فترة مخصصة"],
            ] as const
          ).map(([v, l]) => (
            <button
              key={v}
              onClick={() => setPreset(v)}
              className={`rounded-md border px-3 py-1.5 text-sm font-semibold transition-colors ${
                preset === v
                  ? "border-primary bg-primary text-primary-foreground"
                  : "border-border bg-secondary text-muted-foreground hover:text-foreground"
              }`}
            >
              {l}
            </button>
          ))}
        </div>

        {preset === "custom" ? (
          <div className="grid gap-3 sm:grid-cols-2">
            <div className="space-y-1.5">
              <Label htmlFor="from">من</Label>
              <Input id="from" type="date" value={from} onChange={(e) => setFrom(e.target.value)} />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="to">إلى</Label>
              <Input id="to" type="date" value={to} onChange={(e) => setTo(e.target.value)} />
            </div>
          </div>
        ) : null}

        <div className="grid gap-3 sm:grid-cols-[1fr_180px_auto]">
          <div className="relative">
            <Search className="pointer-events-none absolute end-3 top-1/2 size-4 -translate-y-1/2 text-muted-foreground" />
            <Input
              value={term}
              onChange={(e) => setTerm(e.target.value)}
              placeholder="بحث بالمادة، العميل، أو الرمز"
              className="pe-9"
            />
          </div>
          <select
            value={kind}
            onChange={(e) => setKind(e.target.value)}
            className="h-10 rounded-md border border-input bg-secondary px-3 text-sm outline-none focus-visible:ring-2 focus-visible:ring-ring"
          >
            <option value="all">كل الأنواع</option>
            <option value="وارد">وارد</option>
            <option value="صادر">صادر</option>
            <option value="فاتورة">فاتورة</option>
          </select>
          <Button variant="secondary" className="gap-1.5" onClick={exportCsv}>
            <Download className="size-4" />
            تصدير Excel
          </Button>
        </div>

        <div className="flex flex-wrap gap-4 text-sm">
          <span className="text-muted-foreground">
            السجلات: <strong className="text-foreground">{filtered.length}</strong>
          </span>
          <span className="text-muted-foreground">
            وزن الواردات: <strong className="text-primary">{totals.imports.toLocaleString("ar-EG")} كغ</strong>
          </span>
          <span className="text-muted-foreground">
            وزن الصادرات: <strong className="text-accent">{totals.exports.toLocaleString("ar-EG")} كغ</strong>
          </span>
        </div>
      </div>

      <div className="space-y-2 md:hidden">
        {isLoading ? <p className="panel p-6 text-center text-sm text-muted-foreground">جارٍ التحميل…</p>
          : filtered.length === 0 ? <p className="panel p-6 text-center text-sm text-muted-foreground">لا توجد حركات في هذه الفترة</p>
          : filtered.map((r) => (
            <div key={`m-${r.type}-${r.id}`} onClick={() => r.type === "فاتورة" && setInvoiceId(r.id)} className={`panel space-y-1 p-3 text-sm ${r.type === "فاتورة" ? "cursor-pointer" : ""}`}>
              <div className="flex items-center justify-between gap-2">
                <span className="rounded bg-secondary px-2 py-0.5 text-xs font-bold text-primary">{r.type}</span>
                <span className="font-mono text-xs text-primary">{r.ref}</span>
              </div>
              <div className="font-semibold">{r.material}</div>
              <div className="flex justify-between text-xs text-muted-foreground">
                <span>{r.weight === null ? "—" : `${r.weight.toLocaleString("ar-EG")} كغ`} · {r.ownership}</span>
                <span>{r.party}</span>
              </div>
              <div className="text-xs text-muted-foreground">{new Date(r.created_at).toLocaleString("ar-EG")}</div>
            </div>
          ))}
      </div>
      <div className="panel hidden overflow-x-auto md:block">
        <table className="w-full min-w-[820px] text-sm">
          <thead className="bg-secondary/60 text-xs text-muted-foreground">
            <tr>
              <th className="p-3 text-start">التاريخ والوقت</th>
              <th className="p-3 text-start">النوع</th>
              <th className="p-3 text-start">المادة</th>
              <th className="p-3 text-start">الوزن (كغ)</th>
              <th className="p-3 text-start">الملكية / أمانة</th>
              <th className="p-3 text-start">السائق / العميل</th>
              <th className="p-3 text-start">رقم QR / الفاتورة</th>
            </tr>
          </thead>
          <tbody>
            {isLoading ? (
              <tr>
                <td colSpan={7} className="p-8 text-center text-muted-foreground">
                  جارٍ التحميل…
                </td>
              </tr>
            ) : filtered.length === 0 ? (
              <tr>
                <td colSpan={7} className="p-8 text-center text-muted-foreground">
                  لا توجد حركات في هذه الفترة
                </td>
              </tr>
            ) : (
              filtered.map((r) => (
                <tr key={`${r.type}-${r.id}`} onClick={() => r.type === "فاتورة" && setInvoiceId(r.id)} className={`border-t border-border/60 hover:bg-secondary/40 ${r.type === "فاتورة" ? "cursor-pointer" : ""}`}>
                  <td className="whitespace-nowrap p-3 text-xs text-muted-foreground">
                    {new Date(r.created_at).toLocaleString("ar-EG")}
                  </td>
                  <td className="p-3">
                    <span
                      className={`rounded px-2 py-0.5 text-xs font-bold ${
                        r.type === "وارد"
                          ? "bg-primary/20 text-primary"
                          : r.type === "صادر"
                            ? "bg-accent/20 text-accent"
                            : "bg-secondary text-muted-foreground"
                      }`}
                    >
                      {r.type}
                    </span>
                  </td>
                  <td className="p-3">{r.material}</td>
                  <td className="p-3 font-semibold">{r.weight === null ? "—" : r.weight.toLocaleString("ar-EG")}</td>
                  <td className="p-3">{r.ownership}</td>
                  <td className="p-3">{r.party}</td>
                  <td className="p-3 font-mono text-xs text-primary">{r.ref}</td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>
      <InvoiceDetails id={invoiceId} onClose={() => setInvoiceId(null)} />
    </AppShell>
  );
}

function InvoiceDetails({ id, onClose }: { id: string | null; onClose: () => void }) {
  const { data, isLoading } = useQuery({
    queryKey: ["invoice-details", id],
    enabled: !!id,
    queryFn: async () => {
      const { data, error } = await supabase
        .from("invoices")
        .select("invoice_number, created_at, customer_name, driver_name, vehicle_number, total, priced, priced_total, invoice_items(material, material_spec, weight, quantity, unit_price, line_total)")
        .eq("id", id!)
        .single();
      if (error) throw error;
      return data;
    },
  });
  return (
    <Dialog open={!!id} onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="max-h-[90vh] overflow-y-auto">
        <DialogHeader>
          <DialogTitle>تفاصيل الفاتورة {data?.invoice_number ?? ""}</DialogTitle>
        </DialogHeader>
        {isLoading || !data ? (
          <p className="text-sm text-muted-foreground">جارٍ التحميل…</p>
        ) : (
          <div className="space-y-3 text-sm">
            <div className="grid grid-cols-2 gap-2">
              <div><span className="text-muted-foreground">العميل: </span>{data.customer_name}</div>
              <div><span className="text-muted-foreground">التاريخ: </span>{new Date(data.created_at).toLocaleString("ar-EG")}</div>
              <div><span className="text-muted-foreground">السائق: </span>{data.driver_name || "—"}</div>
              <div><span className="text-muted-foreground">رقم السيارة: </span>{data.vehicle_number || "—"}</div>
            </div>
            <div className="space-y-2">
              {(data.invoice_items ?? []).map((it, i) => (
                <div key={i} className="rounded-md border border-border p-2">
                  <div className="font-semibold">{it.material} <span className="font-mono text-xs text-muted-foreground">{it.material_spec ?? ""}</span></div>
                  <div className="text-xs text-muted-foreground">
                    الوزن: {it.weight != null ? `${Number(it.weight).toLocaleString("ar-EG")} كغ` : "—"} · العدد: {it.quantity || "-"}
                    {it.unit_price ? ` · السعر/طن: ${Number(it.unit_price).toLocaleString("ar-EG")} · المبلغ: ${Number(it.line_total ?? 0).toLocaleString("ar-EG")}` : ""}
                  </div>
                </div>
              ))}
            </div>
            <div className="flex justify-between border-t border-border pt-2 font-bold">
              <span>الإجمالي: {Number(data.total ?? 0).toLocaleString("ar-EG")} كغ</span>
              {data.priced ? <span className="text-primary">المبلغ: {Number(data.priced_total ?? 0).toLocaleString("ar-EG")}</span> : <span className="text-muted-foreground">غير مسعّرة</span>}
            </div>
          </div>
        )}
      </DialogContent>
    </Dialog>
  );
}
