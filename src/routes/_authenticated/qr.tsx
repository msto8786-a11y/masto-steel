import { useState } from "react";
import { createFileRoute } from "@tanstack/react-router";
import { useQuery } from "@tanstack/react-query";
import { Search } from "lucide-react";
import { AppShell } from "@/components/AppShell";
import { QrTicket } from "@/components/QrTicket";
import { QrScanner } from "@/components/QrScanner";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { supabase } from "@/integrations/supabase/client";
import { displaySpec } from "@/lib/catalog";
import { requireRoleHome } from "@/lib/role-guard";

export const Route = createFileRoute("/_authenticated/qr")({
  beforeLoad: () => requireRoleHome("keeper"),
  head: () => ({
    meta: [
      { title: "إدارة QR السريعة | ماستو ستيل" },
      { name: "description", content: "بحث سريع في رموز QR للحركات وإعادة طباعة البطاقات الحرارية." },
      { property: "og:title", content: "إدارة QR السريعة | ماستو ستيل" },
      { property: "og:description", content: "بحث وإعادة طباعة بطاقات رموز QR." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: QrPage,
});

function QrPage() {
  const [term, setTerm] = useState("");
  const [query, setQuery] = useState("");

  const { data: rows = [] } = useQuery({
    queryKey: ["qr-search", query],
    queryFn: async () => {
      let q = supabase
        .from("movements")
        .select("id, qr_code, invoice_number, material, material_spec, weight, kind, ownership, created_at, stock_class")
        .neq("stock_class", "scrap")
        .order("created_at", { ascending: false })
        .limit(12);
      if (query) {
        const {data:alias,error:ae}=await supabase.rpc("resolve_offline_code",{p_code:query});
        if(ae)throw ae;
        const official=alias as {official_code?:string}|null;
        q = q.ilike("qr_code", `%${official?.official_code ?? query}%`);
      }
      const { data, error } = await q;
      if (error) throw error;
      return data;
    },
  });

  const [selected, setSelected] = useState<string | null>(null);
  const active = rows.find((r) => r.qr_code === selected) ?? null;
  const { data: remainder } = useQuery({
    queryKey: ["rolling-source", active?.qr_code],
    enabled: !!active && active.kind === "import" && active.stock_class === "standard",
    queryFn: async () => {
      if (!active) return null;
      const { data, error } = await supabase.rpc("get_rolling_source", { p_qr: active.qr_code });
      if (error) throw error;
      return data as unknown as { available_weight: number } | null;
    },
  });

  return (
    <AppShell title="إدارة QR السريعة" subtitle="بحث وإعادة طباعة" backTo="/services">
      <div className="grid gap-5 lg:grid-cols-[1fr_340px]">
        <div className="panel p-5">
          <div className="mb-4 flex gap-2">
            <Input
              value={term}
              onChange={(e) => setTerm(e.target.value.toUpperCase())}
              placeholder="ابحث برمز QR"
            />
            <Button variant="secondary" className="gap-1.5" onClick={() => setQuery(term.trim())}>
              <Search className="size-4" />
              بحث
            </Button>
            <QrScanner onResult={(code) => { setTerm(code); setQuery(code); }} />
          </div>
          <div className="overflow-x-auto">
            <table className="w-full min-w-[520px] text-sm">
              <thead className="text-xs text-muted-foreground">
                <tr className="border-b border-border">
                  <th className="p-2 text-start">الرمز</th>
                  <th className="p-2 text-start">النوع</th>
                  <th className="p-2 text-start">المادة</th>
                  <th className="p-2 text-start">الوزن</th>
                  <th className="p-2 text-start">التاريخ</th>
                </tr>
              </thead>
              <tbody>
                {rows.map((r) => (
                  <tr
                    key={r.id}
                    onClick={() => setSelected(r.qr_code)}
                    className={`cursor-pointer border-b border-border/60 transition-colors hover:bg-secondary/60 ${
                      selected === r.qr_code ? "bg-secondary" : ""
                    }`}
                  >
                    <td className="p-2 font-semibold text-primary">{r.qr_code}</td>
                    <td className="p-2">{r.kind === "import" ? "وارد" : "صادر"}</td>
                    <td className="p-2">{r.material}</td>
                    <td className="p-2">{Number(r.weight).toLocaleString("en-GB")}</td>
                    <td className="p-2 text-xs text-muted-foreground">
                      {new Date(r.created_at).toLocaleString("en-GB")}
                    </td>
                  </tr>
                ))}
                {rows.length === 0 ? (
                  <tr>
                    <td colSpan={5} className="p-6 text-center text-muted-foreground">
                      لا توجد نتائج
                    </td>
                  </tr>
                ) : null}
              </tbody>
            </table>
          </div>
        </div>

        <div>
          {active ? (
            <QrTicket
              code={active.qr_code}
              title={active.stock_class === "sheets" ? "بطاقة ألواح" : active.kind === "import" ? "بطاقة وارد" : "بطاقة صادر"}
              lines={[
                { label: "المادة", value: active.material },
                { label: "المواصفة", value: displaySpec(active.material, active.material_spec) || "—" },
                { label: "الوزن", value: `${Number(remainder?.available_weight ?? active.weight).toLocaleString("en-GB")} كغ` },
              ]}
            />
          ) : (
            <div className="panel flex min-h-48 items-center justify-center p-6 text-center text-sm text-muted-foreground">
              اختر حركة من القائمة لعرض البطاقة وإعادة الطباعة.
            </div>
          )}
        </div>
      </div>
    </AppShell>
  );
}
