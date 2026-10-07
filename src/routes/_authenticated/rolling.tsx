import { useState } from "react";
import { createFileRoute } from "@tanstack/react-router";
import { useMutation, useQuery } from "@tanstack/react-query";
import { Loader2, Plus, Save, Search, Trash2 } from "lucide-react";
import { AppShell } from "@/components/AppShell";
import { AutoReturn } from "@/components/AutoReturn";
import { QrScanner } from "@/components/QrScanner";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { supabase } from "@/integrations/supabase/client";
import { useCurrentStaff } from "@/lib/session";

export const Route = createFileRoute("/_authenticated/rolling")({
  head: () => ({
    meta: [
      { title: "الدرفلة | ماستو ستيل" },
      { name: "description", content: "تسجيل عمليات الدرفلة وتفصيل الألواح المنتجة بالأبعاد والأعداد." },
      { property: "og:title", content: "الدرفلة | ماستو ستيل" },
      { property: "og:description", content: "مسح رمز QR وتفصيل الألواح المنتجة." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: RollingPage,
});

type Row = { sheet_count: string; length_cm: string; width_cm: string; thickness_mm: string };
const emptyRow: Row = { sheet_count: "", length_cm: "", width_cm: "", thickness_mm: "" };

function RollingPage() {
  const { data: staff } = useCurrentStaff();
  const [qr, setQr] = useState("");
  const [lookup, setLookup] = useState("");
  const [rows, setRows] = useState<Row[]>([{ ...emptyRow }]);
  const [message, setMessage] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  const { data: movement, isFetching } = useQuery({
    queryKey: ["movement-by-qr", lookup],
    enabled: lookup.length > 2,
    queryFn: async () => {
      const { data, error: err } = await supabase
        .from("movements")
        .select("id, qr_code, material, material_spec, weight, kind, ownership, created_at")
        .eq("qr_code", lookup)
        .maybeSingle();
      if (err) throw err;
      return data;
    },
  });

  const save = useMutation({
    mutationFn: async () => {
      if (!staff) throw new Error("الجلسة غير صالحة");
      const { data: job, error: jobErr } = await supabase
        .from("rolling_jobs")
        .insert({ qr_code: lookup || qr, movement_id: movement?.id ?? null, created_by: staff.id, created_by_name: staff.name })
        .select("id")
        .single();
      if (jobErr) throw jobErr;
      const payload = rows
        .filter((r) => r.sheet_count || r.length_cm || r.width_cm)
        .map((r) => ({
          job_id: job.id,
          sheet_count: Number(r.sheet_count || 0),
          length_cm: r.length_cm ? Number(r.length_cm) : null,
          width_cm: r.width_cm ? Number(r.width_cm) : null,
          thickness_mm: r.thickness_mm ? Number(r.thickness_mm) : null,
        }));
      if (payload.length === 0) throw new Error("أضف سطراً واحداً على الأقل");
      const { error: sheetErr } = await supabase.from("rolling_sheets").insert(payload);
      if (sheetErr) throw sheetErr;
      return payload.length;
    },
    onSuccess: (count) => {
      setMessage(`تم حفظ عملية الدرفلة (${count} سطر) في قاعدة البيانات`);
      setRows([{ ...emptyRow }]);
    },
    onError: (e: Error) => setError(e.message),
  });

  return (
    <AppShell title="الدرفلة" subtitle="تفصيل الألواح المنتجة" backTo="/services">
      <div className="panel space-y-4 p-5">
        <div className="space-y-1.5">
          <Label htmlFor="qr">رمز QR (مسح أو إدخال يدوي)</Label>
          <div className="flex gap-2">
            <Input
              id="qr"
              value={qr}
              onChange={(e) => setQr(e.target.value.toUpperCase())}
              placeholder="MST-1000"
            />
            <Button type="button" variant="secondary" onClick={() => setLookup(qr.trim())} className="gap-1.5">
              {isFetching ? <Loader2 className="size-4 animate-spin" /> : <Search className="size-4" />}
              بحث
            </Button>
            <QrScanner onResult={(code) => { setQr(code); setLookup(code); }} />
          </div>
        </div>

        {lookup.length > 2 ? (
          movement ? (
            <div className="grid grid-cols-2 gap-2 rounded-md border border-primary/40 bg-secondary/50 p-3 text-sm sm:grid-cols-4">
              <div>
                <p className="text-xs text-muted-foreground">المادة</p>
                <p className="font-semibold">{movement.material}</p>
              </div>
              <div>
                <p className="text-xs text-muted-foreground">المواصفة</p>
                <p className="font-semibold">{movement.material_spec ?? "—"}</p>
              </div>
              <div>
                <p className="text-xs text-muted-foreground">الوزن</p>
                <p className="font-semibold">{Number(movement.weight).toLocaleString("ar-EG")} كغ</p>
              </div>
              <div>
                <p className="text-xs text-muted-foreground">النوع</p>
                <p className="font-semibold">{movement.kind === "import" ? "وارد" : "صادر"}</p>
              </div>
            </div>
          ) : (
            <p className="rounded-md border border-border bg-secondary/40 px-3 py-2 text-sm text-muted-foreground">
              لا توجد حركة بهذا الرمز — يمكن الحفظ بالرمز اليدوي.
            </p>
          )
        ) : null}

        <div className="space-y-2">
          <Label>الألواح المنتجة</Label>
          <div className="overflow-x-auto">
            <table className="w-full min-w-[520px] text-sm">
              <thead className="text-xs text-muted-foreground">
                <tr>
                  <th className="p-2 text-start">العدد</th>
                  <th className="p-2 text-start">الطول (سم)</th>
                  <th className="p-2 text-start">العرض (سم)</th>
                  <th className="p-2 text-start">السماكة (مم)</th>
                  <th className="p-2" />
                </tr>
              </thead>
              <tbody>
                {rows.map((row, idx) => (
                  <tr key={idx}>
                    {(["sheet_count", "length_cm", "width_cm", "thickness_mm"] as const).map((f) => (
                      <td key={f} className="p-1">
                        <Input
                          type="number"
                          step="0.01"
                          min="0"
                          value={row[f]}
                          onChange={(e) =>
                            setRows((rs) => rs.map((r, i) => (i === idx ? { ...r, [f]: e.target.value } : r)))
                          }
                        />
                      </td>
                    ))}
                    <td className="p-1">
                      <Button
                        type="button"
                        variant="ghost"
                        size="icon"
                        aria-label="حذف السطر"
                        onClick={() => setRows((rs) => (rs.length === 1 ? rs : rs.filter((_, i) => i !== idx)))}
                      >
                        <Trash2 className="size-4 text-destructive" />
                      </Button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          <Button type="button" variant="secondary" className="gap-1.5" onClick={() => setRows((rs) => [...rs, { ...emptyRow }])}>
            <Plus className="size-4" />
            إضافة سطر
          </Button>
        </div>

        {error ? (
          <p className="rounded-md border border-destructive/40 bg-destructive/10 px-3 py-2 text-sm">{error}</p>
        ) : null}
        {message ? (
          <p className="rounded-md border border-success/40 bg-success/10 px-3 py-2 text-sm">{message}</p>
        ) : null}

        <Button
          className="w-full gap-2"
          disabled={save.isPending || (!lookup && !qr)}
          onClick={() => {
            setError(null);
            setMessage(null);
            save.mutate();
          }}
        >
          {save.isPending ? <Loader2 className="size-4 animate-spin" /> : <Save className="size-4" />}
          حفظ في قاعدة البيانات
        </Button>
        <AutoReturn active={!!message} />
      </div>
    </AppShell>
  );
}
