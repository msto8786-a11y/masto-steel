import { useQuery, useQueryClient } from "@tanstack/react-query";
import { useServerFn } from "@tanstack/react-start";
import { CheckCircle2, Link2, Undo2 } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { supabase } from "@/integrations/supabase/client";
import { getArchiveBotLink, getTelegramLink } from "@/lib/telegram.functions";
import { isOperationalMovement } from "@/lib/movement-log";

export function AdminChecks() {
  const qc = useQueryClient();
  const { data } = useQuery({
    queryKey: ["admin-checks"],
    queryFn: async () => {
      const [m, i] = await Promise.all([
        supabase.from("movements").select("id, kind, rolling_job_id, stock_class, qr_code, material, weight, verified_by_name, verified_at").is("rolling_job_id", null).neq("stock_class", "scrap").eq("verified", true).order("verified_at", { ascending: false }).limit(200),
        supabase.from("invoices").select("id, invoice_number, customer_name, priced_total, verified_by_name, verified_at").eq("verified", true).order("verified_at", { ascending: false }).limit(200),
      ]);
      if (m.error) throw m.error;
      if (i.error) throw i.error;
      return [
        ...m.data.filter(isOperationalMovement).map((r) => ({ id: r.id, type: "movement" as const, label: `${r.kind === "import" ? "وارد" : "صادر"} · ${r.qr_code} · ${r.material} · ${r.weight} كغ`, by: r.verified_by_name, at: r.verified_at })),
        ...i.data.map((r) => ({ id: r.id, type: "invoice" as const, label: `${r.invoice_number} · ${r.customer_name} · ${r.priced_total ?? "—"}`, by: r.verified_by_name, at: r.verified_at })),
      ];
    },
  });

  async function unverify(id: string, type: "movement" | "invoice") {
    const { error } = type === "movement"
      ? await supabase.rpc("set_movement_verified", { _id: id, _verified: false })
      : await supabase.rpc("set_invoice_verified", { _id: id, _verified: false });
    if (error) { toast.error("تعذر فك التشييك"); return; }
    toast.success("تم فك التشييك");
    qc.invalidateQueries({ queryKey: ["admin-checks"] });
  }

  return (
    <div className="panel overflow-x-auto">
      <table className="w-full min-w-[640px] text-sm">
        <thead className="bg-secondary/60 text-xs text-muted-foreground">
          <tr>
            <th className="p-3 text-start">النوع</th>
            <th className="p-3 text-start">البند</th>
            <th className="p-3 text-start">شيّكه</th>
            <th className="p-3 text-start">الوقت</th>
            <th className="p-3" />
          </tr>
        </thead>
        <tbody>
          {(data ?? []).length === 0 ? (
            <tr><td colSpan={5} className="p-8 text-center text-muted-foreground">لا توجد بنود مشيّكة</td></tr>
          ) : (
            (data ?? []).map((r) => (
              <tr key={r.type + r.id} className="border-t border-border/60">
                <td className="p-3">{r.type === "movement" ? "حركة" : "فاتورة"}</td>
                <td className="p-3"><CheckCircle2 className="me-1 inline size-4 text-primary" />{r.label}</td>
                <td className="p-3">{r.by ?? "—"}</td>
                <td className="p-3 text-xs text-muted-foreground">{r.at ? new Date(r.at).toLocaleString("ar-EG") : "—"}</td>
                <td className="p-3">
                  <Button size="sm" variant="secondary" className="gap-1" onClick={() => unverify(r.id, r.type)}>
                    <Undo2 className="size-4" /> فك التشييك
                  </Button>
                </td>
              </tr>
            ))
          )}
        </tbody>
      </table>
    </div>
  );
}

export function TelegramLinkCard() {
  const fetchLink = useServerFn(getTelegramLink);
  const { data, isLoading, error } = useQuery({ queryKey: ["tg-link"], queryFn: () => fetchLink() });
  return (
    <div className="panel space-y-3 p-5">
      <h3 className="font-bold">بوت الفواتير (التسعير)</h3>
      {isLoading ? <p className="text-sm text-muted-foreground">جارٍ التحميل…</p> : error ? (
        <p className="text-sm text-destructive">تعذر الاتصال بالبوت</p>
      ) : (
        <>
          <p className="text-sm">
            الحالة: {data?.linked ? <strong className="text-primary">مربوط ✅</strong> : <strong className="text-accent">غير مربوط</strong>} — @{data?.username}
          </p>
          <p className="text-sm text-muted-foreground">
            افتح الرابط من هاتف المدير واضغط "Start". بعدها تصل كل فاتورة جديدة للبوت، ويرد المدير على رسالتها بسعر الطن لكل بند (سطر لكل بند) ثم يضغط "إرسال للمحاسب".
          </p>
          <a href={data?.link} target="_blank" rel="noreferrer">
            <Button className="gap-2"><Link2 className="size-4" /> فتح رابط الربط</Button>
          </a>
        </>
      )}
    </div>
  );
}

export function ArchiveBotCard() {
  const fetchLink = useServerFn(getArchiveBotLink);
  const { data, isLoading, error } = useQuery({ queryKey: ["tg-archive-link"], queryFn: () => fetchLink() });
  return (
    <div className="panel space-y-3 p-5">
      <h3 className="font-bold">بوت الأرشفة</h3>
      {isLoading ? <p className="text-sm text-muted-foreground">جارٍ التحميل…</p> : error ? (
        <p className="text-sm text-destructive">تعذر الاتصال ببوت الأرشفة</p>
      ) : !data?.configured ? (
        <p className="text-sm text-accent">لم يُضف رمز بوت الأرشفة بعد.</p>
      ) : (
        <>
          <p className="text-sm">
            الحالة: {data.linked ? <strong className="text-primary">مربوط ✅</strong> : <strong className="text-accent">غير مربوط</strong>} — @{data.username}
          </p>
          <p className="text-sm text-muted-foreground">يستقبل هذا البوت ملف PDF للأرشيف اليومي فقط.</p>
          <a href={data.link} target="_blank" rel="noreferrer">
            <Button className="gap-2"><Link2 className="size-4" /> فتح رابط الربط</Button>
          </a>
        </>
      )}
    </div>
  );
}
