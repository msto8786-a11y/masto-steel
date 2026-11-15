import { Fragment, useState } from "react";
import { createFileRoute } from "@tanstack/react-router";
import { useQuery } from "@tanstack/react-query";
import { useServerFn } from "@tanstack/react-start";
import ReactMarkdown from "react-markdown";
import { Bot, Loader2, Send } from "lucide-react";
import { AppShell } from "@/components/AppShell";
import { Inventory } from "@/components/Inventory";
import { Link } from "@tanstack/react-router";
import { ScrapLog } from "@/components/ScrapLog";
import { DailyReport } from "@/components/DailyReport";
import { CustomerCoils } from "@/components/CustomerCoils";
import { RollingLog } from "@/components/RollingLog";
import { ManagerBotLink } from "@/components/ManagerBotLink";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { supabase } from "@/integrations/supabase/client";
import { useCurrentStaff, useWarehouses } from "@/lib/session";
import { askAssistant } from "@/lib/manager.functions";
import { ReportLink, splitReports } from "@/components/ReportLink";
import { requireRoleHome } from "@/lib/role-guard";

export const Route = createFileRoute("/_authenticated/manager")({
  beforeLoad: () => requireRoleHome("manager"),
  head: () => ({
    meta: [
      { title: "واجهة مدير الشركة | ماستو ستيل" },
      {
        name: "description",
        content: "اطلاع مدير الشركة على المخزون والفواتير والدرفلة مع مساعد ذكي للأسئلة.",
      },
      { property: "og:title", content: "واجهة مدير الشركة | ماستو ستيل" },
      { property: "og:description", content: "مخزون وفواتير ومساعد ذكي لمدير ماستو ستيل." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: ManagerPage,
});

type Tab =
  "customer-coils" | "bot" | "assistant" | "inventory" | "invoices" | "rolling" | "scrap" | "daily-report";

function ManagerPage() {
  const { data: staff, isLoading } = useCurrentStaff();
  const [tab, setTab] = useState<Tab>("assistant");
  const allowed = staff?.role === "manager" || staff?.role === "admin";
  if (isLoading)
    return (
      <AppShell title="مدير الشركة">
        <p className="text-muted-foreground">جارٍ التحميل…</p>
      </AppShell>
    );
  if (!allowed)
    return (
      <AppShell title="مدير الشركة">
        <p className="panel p-6 text-center">هذه الواجهة مخصصة لمدير الشركة.</p>
      </AppShell>
    );
  return (
    <AppShell title="مدير الشركة" subtitle="المخزون والفواتير والمساعد الذكي">
      <div className="mb-4 grid grid-cols-2 gap-2 sm:grid-cols-3">
        <Button variant="secondary" asChild>
          <Link to="/accounting">الحسابات والتقارير المالية</Link>
        </Button>
        {(
          [
            ["assistant", "المساعد الذكي"],
            ["bot", "بوت تيليجرام"],
            ["inventory", "المخزون"],
            ["invoices", "الفواتير"],
            ["rolling", "سجل الدرفلة"],
            ["scrap", "سجل الهالك"],
            ["daily-report", "التقرير اليومي"],
          ] as const
        ).map(([v, l]) => (
          <Button key={v} variant={tab === v ? "default" : "secondary"} onClick={() => setTab(v)}>
            {l}
          </Button>
        ))}
        <Button variant="secondary" asChild>
          <Link to="/ledger">سجل الوارد والصادر</Link>
        </Button>
        <Button
          variant={tab === "customer-coils" ? "default" : "secondary"}
          onClick={() => setTab("customer-coils")}
        >
          أمانات التفريد
        </Button>
      </div>
      {tab === "bot" ? (
        <ManagerBotLink />
      ) : tab === "customer-coils" ? (
        <CustomerCoils />
      ) : tab === "assistant" ? (
        <Assistant />
      ) : tab === "inventory" ? (
        <Inventory showWarehouse />
      ) : tab === "invoices" ? (
        <Invoices />
      ) : tab === "scrap" ? (
        <ScrapLog showWarehouse />
      ) : tab === "daily-report" ? (
        <DailyReport />
      ) : (
        <RollingLog showWarehouse />
      )}
    </AppShell>
  );
}

type Msg = { role: "user" | "assistant"; content: string };
const SUGGEST = [
  "شو عندي ألواح سماكة 3؟",
  "كم رصيد الرول الكلي بالطن؟",
  "ملخص المخزون حسب المستودع",
  "أعطني قائمة الهالك لكل رول مع الإجمالي",
];

function Assistant() {
  const ask = useServerFn(askAssistant);
  const [msgs, setMsgs] = useState<Msg[]>([]);
  const [input, setInput] = useState("");
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);

  async function send(text: string) {
    const q = text.trim();
    if (!q || busy) return;
    const next = [...msgs, { role: "user" as const, content: q }];
    setMsgs(next);
    setInput("");
    setBusy(true);
    setErr(null);
    try {
      const r = await ask({ data: { messages: next.slice(-20) } });
      if (r.ok) setMsgs([...next, { role: "assistant", content: r.text }]);
      else setErr(r.error);
    } catch {
      setErr("تعذر الاتصال بالمساعد");
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="panel flex min-h-[60vh] flex-col p-4">
      <div className="flex-1 space-y-3 overflow-y-auto">
        {msgs.length === 0 ? (
          <div className="py-6 text-center">
            <Bot className="mx-auto mb-2 size-10 text-primary" />
            <p className="mb-4 text-sm text-muted-foreground">
              اسأل عن المخزون أو الفواتير بالمقاسات والأوزان
            </p>
            <div className="flex flex-wrap justify-center gap-2">
              {SUGGEST.map((s) => (
                <Button key={s} size="sm" variant="secondary" onClick={() => send(s)}>
                  {s}
                </Button>
              ))}
            </div>
          </div>
        ) : (
          msgs.map((m, i) => (
            <div
              key={i}
              className={
                m.role === "user"
                  ? "ms-auto max-w-[85%] rounded-lg bg-primary px-3 py-2 text-primary-foreground"
                  : "max-w-[95%] text-sm leading-7"
              }
            >
              {m.role === "user"
                ? m.content
                : (() => {
                    const { prose, reports } = splitReports(m.content);
                    return (
                      <div className="prose prose-sm prose-invert max-w-none">
                        {prose ? <ReactMarkdown>{prose}</ReactMarkdown> : null}
                        {reports.map((r, k) => (
                          <ReportLink key={k} report={r} />
                        ))}
                      </div>
                    );
                  })()}
            </div>
          ))
        )}
        {busy ? (
          <p className="flex items-center gap-2 text-sm text-muted-foreground">
            <Loader2 className="size-4 animate-spin" />
            يفكر…
          </p>
        ) : null}
        {err ? (
          <p
            role="alert"
            className="rounded-md border border-destructive/40 bg-destructive/10 px-3 py-2 text-sm"
          >
            {err}
          </p>
        ) : null}
      </div>
      <form
        className="mt-3 flex gap-2"
        onSubmit={(e) => {
          e.preventDefault();
          send(input);
        }}
      >
        <Input
          value={input}
          onChange={(e) => setInput(e.target.value)}
          placeholder="اكتب سؤالك…"
          maxLength={1000}
        />
        <Button type="submit" size="icon" aria-label="إرسال" disabled={busy || !input.trim()}>
          <Send className="size-4" />
        </Button>
      </form>
    </div>
  );
}

function Invoices() {
  const { data: warehouses = [] } = useWarehouses();
  const [open, setOpen] = useState<string | null>(null);
  const { data = [], isLoading } = useQuery({
    queryKey: ["manager-invoices"],
    queryFn: async () => {
      const { data, error } = await supabase
        .from("invoices")
        .select(
          "id, invoice_number, customer_name, driver_name, vehicle_number, total, priced, priced_total, verified, created_at, warehouse_id, invoice_items(material, material_spec, weight, quantity, unit_price, line_total)",
        )
        .order("created_at", { ascending: false })
        .limit(300);
      if (error) throw error;
      return data;
    },
  });
  const wn = (id: string | null) => warehouses.find((w) => w.id === id)?.name ?? "-";
  return (
    <div className="panel overflow-x-auto">
      <table className="w-full min-w-[720px] text-sm">
        <thead className="bg-secondary/60 text-xs text-muted-foreground">
          <tr>
            {["الرقم", "التاريخ", "العميل", "المستودع", "الوزن (كغ)", "التسعير", "التأكيد"].map(
              (h) => (
                <th key={h} className="p-3 text-start">
                  {h}
                </th>
              ),
            )}
          </tr>
        </thead>
        <tbody>
          {isLoading ? (
            <tr>
              <td colSpan={7} className="p-6 text-center text-muted-foreground">
                جارٍ التحميل…
              </td>
            </tr>
          ) : data.length === 0 ? (
            <tr>
              <td colSpan={7} className="p-6 text-center text-muted-foreground">
                لا توجد فواتير
              </td>
            </tr>
          ) : (
            data.map((i) => (
              <Fragment key={i.id}>
                <tr
                  className="cursor-pointer border-t border-border/60 hover:bg-secondary/40"
                  onClick={() => setOpen(open === i.id ? null : i.id)}
                >
                  <td className="p-3 font-mono text-primary">{i.invoice_number}</td>
                  <td className="whitespace-nowrap p-3">
                    {new Date(i.created_at).toLocaleString("ar-EG")}
                  </td>
                  <td className="p-3">{i.customer_name}</td>
                  <td className="p-3">{wn(i.warehouse_id)}</td>
                  <td className="p-3">{Number(i.total).toLocaleString("ar-EG")}</td>
                  <td className="p-3">
                    {i.priced ? Number(i.priced_total ?? 0).toLocaleString("ar-EG") : "-"}
                  </td>
                  <td className="p-3">{i.verified ? "✔" : "-"}</td>
                </tr>
                {open === i.id ? (
                  <tr key={i.id + "d"} className="bg-secondary/20">
                    <td colSpan={7} className="p-3 text-xs">
                      <p className="mb-2 text-muted-foreground">
                        السائق: {i.driver_name || "-"} · المركبة: {i.vehicle_number || "-"}
                      </p>
                      {(i.invoice_items ?? []).map((it, k) => (
                        <p key={k}>
                          {it.material} · {it.material_spec || "-"} · {it.weight ?? "-"} كغ · عدد{" "}
                          {it.quantity || "-"}
                          {it.unit_price ? ` · سعر الطن ${it.unit_price} · ${it.line_total}` : ""}
                        </p>
                      ))}
                    </td>
                  </tr>
                ) : null}
              </Fragment>
            ))
          )}
        </tbody>
      </table>
    </div>
  );
}
