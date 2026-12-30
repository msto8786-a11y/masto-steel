import { useCurrentStaff } from "@/lib/session";
import { useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { useServerFn } from "@tanstack/react-start";
import { FileDown, Loader2 } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { supabase } from "@/integrations/supabase/client";
import { dailyReport } from "@/lib/daily-report.functions";
import { damascusDay } from "@/lib/daily-report";

export function DailyReport() {
  const { data: staff } = useCurrentStaff();
  const isAdmin = staff?.role === "admin";
  const [day, setDay] = useState(damascusDay());
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const run = useServerFn(dailyReport);
  const { data: history = [], refetch } = useQuery({
    queryKey: ["daily-reports"],
    enabled: isAdmin,
    queryFn: async () => {
      const { data, error } = await supabase
        .from("daily_reports")
        .select("id,report_day,status,filename,generated_at,sent_at,page_count,last_error")
        .order("report_day", { ascending: false })
        .limit(30);
      if (error) throw error;
      return data;
    },
  });
  function download(base64: string, filename: string) {
    const bytes = Uint8Array.from(atob(base64), (c) => c.charCodeAt(0));
    const url = URL.createObjectURL(new Blob([bytes], { type: "application/pdf" }));
    const a = document.createElement("a");
    a.href = url;
    a.download = filename;
    a.click();
    setTimeout(() => URL.revokeObjectURL(url), 30000);
  }
  async function create() {
    setBusy(true);
    setError(null);
    try {
      const result = await run({ data: { day, send: false } });
      if (result.base64 && result.filename) download(result.base64, result.filename);
      if (isAdmin) await refetch();
    } catch (e) {
      setError(e instanceof Error ? e.message : "تعذر إنشاء التقرير، حاول مجدداً");
    } finally {
      setBusy(false);
    }
  }
  async function saved(id: string) {
    setError(null);
    const { data, error } = await supabase.from("daily_reports").select("pdf_base64,filename").eq("id", id).single();
    if (error || !data?.pdf_base64) {
      setError("النسخة المحفوظة غير متاحة");
      return;
    }
    download(data.pdf_base64, data.filename || "Masto_Daily.pdf");
  }
  return (
    <section className="mb-6 space-y-4 border-b border-border pb-6">
      <div>
        <h2 className="text-lg font-bold">{isAdmin ? "التقرير اليومي الشامل" : "التقرير اليومي للفرع"}</h2>
        <p className="mt-1 text-sm text-muted-foreground">
          {isAdmin
            ? "توقيت دمشق · أرشيف داخلي للتقارير اليومية يمكنك تنزيله مباشرة بصيغة PDF"
            : "توقيت دمشق · تقرير مستودع فرعك فقط حتى وقت الإصدار"}
        </p>
      </div>
      <div className="flex flex-wrap items-end gap-3">
        <div className="min-w-44 flex-1 space-y-2">
          <Label htmlFor="report-day">تاريخ التقرير</Label>
          <Input id="report-day" type="date" value={day} max={damascusDay()} onChange={(e) => setDay(e.target.value)} />
        </div>
        <Button variant="secondary" disabled={busy || !day} onClick={create}>
          {busy ? <Loader2 className="size-4 animate-spin" /> : <FileDown className="size-4" />}
          تنزيل PDF
        </Button>
      </div>
      {error ? (
        <p role="alert" className="text-sm text-destructive">
          {error}
        </p>
      ) : null}
      {history.length ? (
        <div className="divide-y divide-border">
          {history.map((r) => (
            <div key={r.id} className="flex flex-wrap items-center justify-between gap-2 py-3 text-sm">
              <div>
                <strong>{r.report_day}</strong>
                <span className="ms-3 text-muted-foreground">
                  {r.status === "generating" ? "جارٍ الإعداد" : "محفوظ"} · {r.page_count ?? "—"} صفحة
                </span>
              </div>
              <Button variant="ghost" size="icon" aria-label={`تنزيل تقرير ${r.report_day}`} onClick={() => saved(r.id)}>
                <FileDown className="size-4" />
              </Button>
            </div>
          ))}
        </div>
      ) : null}
    </section>
  );
}