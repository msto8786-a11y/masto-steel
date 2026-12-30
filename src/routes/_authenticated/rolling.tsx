import { useEffect, useState } from "react";
import { createFileRoute } from "@tanstack/react-router";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { ArrowRight, CheckCircle2, Clock, Loader2, Play, Plus, Search, Trash2, X } from "lucide-react";
import { AppShell } from "@/components/AppShell";
import { QrScanner } from "@/components/QrScanner";
import { QrTicket } from "@/components/QrTicket";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { supabase } from "@/integrations/supabase/client";
import { useCurrentStaff } from "@/lib/session";
import { emptyRollingRow, rollingTotals, validateRolling, type RollingRow } from "@/lib/rolling";
import { requireRoleHome } from "@/lib/role-guard";

export const Route = createFileRoute("/_authenticated/rolling")({
  beforeLoad: () => requireRoleHome("keeper"),
  head: () => ({
    meta: [
      { title: "الدرفلة | مسطو ستيل" },
      { name: "description", content: "تفريد الرولات على مرحلتين: اختيار الرول وبدء التفريد، ثم إدخال ناتج الرول وتأكيده." },
      { property: "og:title", content: "الدرفلة | مسطو ستيل" },
      { property: "og:description", content: "مسح رمز QR وتفصيل الألواح المنتجة على مرحلتين." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: RollingPage,
});

type Source = { id: string; qr_code: string; material: string; material_spec: string | null; available_weight: number; warehouse_id: string | null };
type ActiveSession = Source & { started_at: string };
type Result = { job_id: string; remaining_weight: number; labels: { qr_code: string; material: string; material_spec: string | null; weight: number; item_count: number; stock_class: string }[] };

const ACTIVE_KEY = "masto:active_rolling";
const fields = [
  { key: "thickness_mm", label: "السماكة" },
  { key: "width_cm", label: "العرض" },
  { key: "length_cm", label: "الطول" },
  { key: "weight_kg", label: "وزن السطر كاملاً (كغ)" },
] as const;

/** Coil spec format: "سماكة×عرض" e.g. 3×150 */
function coilDims(spec: string | null | undefined) {
  const m = (spec ?? "").match(/(\d+(?:\.\d+)?)\s*[×xX*]\s*(\d+(?:\.\d+)?)/);
  return m ? { thickness_mm: m[1], width_cm: m[2] } : null;
}

const kg = (n: number) => `${Number(n).toLocaleString("en-GB", { maximumFractionDigits: 3 })} كغ`;

function loadSessions(): ActiveSession[] {
  if (typeof window === "undefined") return [];
  try {
    const raw = window.localStorage.getItem(ACTIVE_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return [];
  }
}

function saveSessions(list: ActiveSession[]) {
  if (typeof window === "undefined") return;
  try {
    window.localStorage.setItem(ACTIVE_KEY, JSON.stringify(list));
  } catch {
    // تجاهل أخطاء التخزين المحلي
  }
}

function RollingPage() {
  const { data: staff } = useCurrentStaff();
  const qc = useQueryClient();

  const [sessions, setSessions] = useState<ActiveSession[]>(() => loadSessions());
  const [stage2, setStage2] = useState<ActiveSession | null>(null);

  const [qr, setQr] = useState("");
  const [lookup, setLookup] = useState("");
  const [mode, setMode] = useState<"full" | "partial">("partial");
  const [rows, setRows] = useState<RollingRow[]>([{ ...emptyRollingRow }]);
  const [scrap, setScrap] = useState("");
  const [scrapNotes, setScrapNotes] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [result, setResult] = useState<{ qr: string; data: Result } | null>(null);
  const [request, setRequest] = useState<string | null>(null);

  const activeQr = stage2?.qr_code ?? lookup;
  const { data: source, isFetching, error: lookupError } = useQuery({
    queryKey: ["rolling-source", activeQr],
    enabled: activeQr.length > 0,
    queryFn: async () => {
      const { data: alias, error: ae } = await supabase.rpc("resolve_offline_code", { p_code: activeQr });
      if (ae) throw ae;
      const official = alias as { official_code?: string } | null;
      const { data, error } = await supabase.rpc("get_rolling_source", { p_qr: official?.official_code ?? activeQr });
      if (error) throw error;
      return data as unknown as Source | null;
    },
  });

  const currentCoil: Source | null = stage2 ? (source && source.id === stage2.id ? source : stage2) : source ?? null;
  const dims = coilDims(stage2?.material_spec);
  const newRow = (): RollingRow => ({ ...emptyRollingRow, ...(dims ?? {}) });

  useEffect(() => {
    if (stage2) {
      setRows([newRow()]);
      setScrap("");
      setScrapNotes("");
      setMode("partial");
      setRequest(crypto.randomUUID());
      setError(null);
    }
  }, [stage2?.id]); // eslint-disable-line react-hooks/exhaustive-deps

  const available = Number(currentCoil?.available_weight ?? 0);
  const consumed = String(rows.reduce((sum, row) => sum + Number(row.weight_kg || 0), 0) + Number(scrap || 0));
  const totals = rollingTotals(available, mode, consumed, scrap || "0", rows);
  const validation = validateRolling(available, totals, rows);

  function startStage1(coil: Source) {
    const next: ActiveSession[] = [
      { ...coil, started_at: new Date().toISOString() },
      ...sessions.filter((s) => s.id !== coil.id),
    ];
    setSessions(next);
    saveSessions(next);
    setQr("");
    setLookup("");
    setError(null);
  }

  function removeSession(id: string) {
    const next = sessions.filter((s) => s.id !== id);
    setSessions(next);
    saveSessions(next);
    if (stage2?.id === id) setStage2(null);
  }

  const save = useMutation({
    mutationFn: async () => {
      if (!stage2 || !staff || !request) throw new Error("اختر رولة قيد التفريد أولاً");
      if (validation) throw new Error(validation);
      const { data, error } = await supabase.rpc("commit_rolling", {
        p_source: stage2.id,
        p_mode: mode,
        p_consumed: totals.used,
        p_scrap: totals.waste,
        p_scrap_notes: scrapNotes.trim(),
        p_request: request,
        p_rows: rows.map((r) => Object.fromEntries(Object.entries(r).map(([k, v]) => [k, Number(v)]))),
      });
      if (error) throw error;
      return { qr: stage2.qr_code, id: stage2.id, data: data as unknown as Result };
    },
    onSuccess: ({ qr: finishedQr, id, data }) => {
      removeSession(id);
      setStage2(null);
      setResult({ qr: finishedQr, data });
      for (const key of ["inventory", "export-stock", "rolling-log", "scrap-log", "ledger", "acc-movements", "rolling-source", "movements"]) {
        qc.invalidateQueries({ queryKey: [key] });
      }
    },
    onError: (e: Error) => setError(e.message),
  });

  function find(code: string) {
    const clean = code.trim().toUpperCase();
    setQr(clean);
    setLookup(clean);
    setResult(null);
    setError(null);
  }

  return (
    <AppShell
      title="الدرفلة"
      subtitle={stage2 ? `المرحلة 2: إدخال ناتج الرول ${stage2.qr_code}` : staff?.warehouse?.name ?? "تفريد الرولات على مرحلتين"}
      backTo="/services"
    >
      {result ? (
        <div className="space-y-4">
          <div role="status" className="rounded-md border border-success/40 bg-success/10 p-4">
            <p className="font-bold">تم اعتماد ناتج الرول وتحويل المخزون بنجاح</p>
            <p className="mt-2 text-sm">المتبقي على رمز {result.qr}: {kg(result.data.remaining_weight)}</p>
            <Button type="button" variant="secondary" size="sm" className="mt-3" onClick={() => setResult(null)}>
              العودة لشاشة التفريد
            </Button>
          </div>
          <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
            {result.data.labels
              .filter((l) => l.stock_class === "sheets")
              .map((l) => (
                <QrTicket
                  key={l.qr_code}
                  code={l.qr_code}
                  title="بطاقة ألواح"
                  lines={[
                    { label: "المادة", value: l.material },
                    { label: "المواصفة", value: l.material_spec ?? "—" },
                    { label: "الوزن", value: kg(l.weight) },
                  ]}
                />
              ))}
          </div>
        </div>
      ) : stage2 ? (
        <form
          onSubmit={(e) => {
            e.preventDefault();
            setError(null);
            save.mutate();
          }}
          className="space-y-5"
        >
          <div className="panel flex flex-wrap items-center justify-between gap-3 border-primary/40 p-4">
            <div>
              <p className="text-xs font-bold text-primary">المرحلة 2 من 2 — إدخال ناتج الرول والتأكيد</p>
              <p className="mt-1 text-base font-bold">
                <span dir="ltr" className="font-mono text-primary">{stage2.qr_code}</span> · {stage2.material} ({stage2.material_spec ?? "—"})
              </p>
              <p className="text-xs text-muted-foreground">رصيد الرول المتاح: <b className="text-foreground">{kg(available)}</b></p>
            </div>
            <Button type="button" variant="outline" size="sm" className="gap-1.5" onClick={() => setStage2(null)}>
              <ArrowRight className="size-4" />
              العودة للرولات قيد التفريد
            </Button>
          </div>

          <fieldset disabled={save.isPending} className="space-y-4">
            <div className="grid grid-cols-2 gap-2">
              {([["partial", "درفلة جزئية"], ["full", "درفلة كاملة"]] as const).map(([v, label]) => (
                <Button key={v} type="button" variant={mode === v ? "default" : "secondary"} aria-pressed={mode === v} onClick={() => setMode(v)}>
                  {label}
                </Button>
              ))}
            </div>
            <h2 className="text-lg font-bold">الألواح المنتجة</h2>
            <div className="space-y-3">
              {rows.map((row, idx) => (
                <div key={idx} className="rounded-md border border-border p-3">
                  <div className="mb-3 flex items-center justify-between">
                    <h3 className="text-sm font-bold">ألواح — {idx + 1}</h3>
                    <Button type="button" variant="ghost" size="icon" aria-label="حذف السطر" disabled={rows.length === 1} onClick={() => setRows((rs) => rs.filter((_, i) => i !== idx))}>
                      <Trash2 className="size-4 text-destructive" />
                    </Button>
                  </div>
                  <div className="grid grid-cols-2 gap-3 sm:grid-cols-3 lg:grid-cols-4">
                    {fields.map(({ key, label }) => {
                      const locked = !!dims && (key === "thickness_mm" || key === "width_cm");
                      return (
                        <div key={key} className="space-y-2">
                          <Label htmlFor={`${key}-${idx}`}>
                            {label}
                            {locked ? <span className="ms-1 text-xs text-muted-foreground">(من الرول)</span> : null}
                          </Label>
                          <Input
                            id={`${key}-${idx}`}
                            type="number"
                            min={0.001}
                            step={0.001}
                            required
                            value={row[key]}
                            readOnly={locked}
                            aria-readonly={locked}
                            className={locked ? "bg-secondary/60 text-muted-foreground" : undefined}
                            onChange={(e) => setRows((rs) => rs.map((r, i) => (i === idx ? { ...r, [key]: e.target.value } : r)))}
                          />
                        </div>
                      );
                    })}
                  </div>
                </div>
              ))}
            </div>
            <Button type="button" variant="secondary" className="gap-2" disabled={rows.length >= 100} onClick={() => setRows((rs) => [...rs, newRow()])}>
              <Plus className="size-4" />
              إضافة سطر
            </Button>
            <div className="grid gap-3 rounded-md border border-border p-3 sm:grid-cols-[12rem_1fr]">
              <div className="space-y-2">
                <Label htmlFor="scrap">وزن الهالك (كغ)</Label>
                <Input id="scrap" type="number" min={0} step={0.001} value={scrap} placeholder="0" onChange={(e) => setScrap(e.target.value)} />
              </div>
              <div className="space-y-2">
                <Label htmlFor="scrap-notes">ملاحظة الهالك (اختياري)</Label>
                <Input id="scrap-notes" value={scrapNotes} maxLength={200} onChange={(e) => setScrapNotes(e.target.value)} />
              </div>
            </div>
            <dl className="grid grid-cols-2 gap-3 bg-secondary/40 p-4 sm:grid-cols-4">
              {[
                { label: "المستخدم", value: totals.used },
                { label: "الألواح", value: totals.output },
                { label: "الهالك", value: totals.waste },
                { label: "المتبقي من الرول", value: totals.remaining },
              ].map((v) => (
                <div key={v.label}>
                  <dt className="text-xs text-muted-foreground">{v.label}</dt>
                  <dd className="mt-1 font-bold">{kg(v.value)}</dd>
                </div>
              ))}
            </dl>
            {Number(consumed) > 0 && validation ? <p className="text-sm text-muted-foreground">{validation}</p> : null}
            {error ? <p role="alert" className="rounded-md border border-destructive/40 bg-destructive/10 p-3 text-sm">{error}</p> : null}
            <Button
              type="submit"
              className="w-full gap-2"
              disabled={save.isPending || isFetching || !!validation || !staff?.services.includes("rolling")}
            >
              {save.isPending ? <Loader2 className="size-4 animate-spin" /> : <CheckCircle2 className="size-4" />}
              تأكيد واعتماد ناتج الرول
            </Button>
          </fieldset>
        </form>
      ) : (
        <div className="space-y-5">
          <div className="rounded-md border border-primary/30 bg-primary/10 p-3 text-sm">
            <b>آلية التفريد على مرحلتين:</b> اختر الرولة في <b>المرحلة 1</b> لبدء التفريد، وبعد انتهاء التفريد اضغط على الرولة في القائمة أدناه لإدخال الناتج وتأكيده في <b>المرحلة 2</b>.
          </div>

          {sessions.length > 0 ? (
            <section className="space-y-3">
              <h2 className="flex items-center gap-2 text-base font-bold">
                <Clock className="size-4 text-primary" />
                رولات قيد التفريد — بانتظار إدخال الناتج ({sessions.length})
              </h2>
              <div className="grid gap-3 md:grid-cols-2">
                {sessions.map((s) => (
                  <div key={s.id} className="panel flex flex-col justify-between gap-3 border-primary/40 p-4">
                    <div>
                      <p className="font-bold">
                        <span dir="ltr" className="font-mono text-primary">{s.qr_code}</span> · {s.material}
                      </p>
                      <p className="text-xs text-muted-foreground">
                        {s.material_spec ?? "—"} · المتاح: {kg(s.available_weight)}
                      </p>
                      <p className="mt-1 text-xs text-muted-foreground">
                        بدأ التفريد: {new Date(s.started_at).toLocaleTimeString("en-GB", { hour: "2-digit", minute: "2-digit" })}
                      </p>
                    </div>
                    <div className="flex items-center gap-2">
                      <Button type="button" className="flex-1 gap-1.5" onClick={() => setStage2(s)}>
                        <CheckCircle2 className="size-4" />
                        إدخال الناتج والتأكيد (المرحلة 2)
                      </Button>
                      <Button type="button" variant="ghost" size="icon" aria-label="إلغاء التفريد" onClick={() => removeSession(s.id)}>
                        <X className="size-4 text-destructive" />
                      </Button>
                    </div>
                  </div>
                ))}
              </div>
            </section>
          ) : null}

          <section className="panel space-y-4 p-4">
            <h2 className="text-base font-bold">المرحلة 1 — اختيار رولة وبدء التفريد</h2>
            <div className="space-y-2">
              <Label htmlFor="qr">رمز QR للرول</Label>
              <div className="flex flex-wrap gap-2">
                <Input
                  id="qr"
                  value={qr}
                  onChange={(e) => {
                    setQr(e.target.value.toUpperCase());
                    setLookup("");
                  }}
                  placeholder="M1000"
                  className="min-w-40 flex-1"
                />
                <Button type="button" variant="secondary" onClick={() => find(qr)} disabled={!qr.trim()} className="gap-2">
                  {isFetching ? <Loader2 className="size-4 animate-spin" /> : <Search className="size-4" />}
                  بحث
                </Button>
                <QrScanner onResult={find} />
              </div>
            </div>
            {lookupError ? <p role="alert" className="text-sm text-destructive">تعذر قراءة الرول، أعد المحاولة</p> : null}
            {lookup && !isFetching && !source ? <p role="alert" className="text-sm text-destructive">لا يوجد وارد صالح بهذا الرمز في مستودعك</p> : null}
            {source ? (
              <div className="space-y-3 rounded-md bg-secondary/40 p-4 text-sm">
                <div className="grid grid-cols-2 gap-3 sm:grid-cols-3">
                  <div>
                    <p className="text-muted-foreground">المادة</p>
                    <p className="font-bold">{source.material}</p>
                  </div>
                  <div>
                    <p className="text-muted-foreground">المواصفة</p>
                    <p>{source.material_spec ?? "—"}</p>
                  </div>
                  <div>
                    <p className="text-muted-foreground">رصيد الرول المتاح</p>
                    <p className="font-bold text-primary">{kg(source.available_weight)}</p>
                  </div>
                </div>
                <Button
                  type="button"
                  className="w-full gap-2"
                  disabled={!staff?.services.includes("rolling") || Number(source.available_weight) <= 0.001}
                  onClick={() => startStage1(source)}
                >
                  <Play className="size-4" />
                  بدء تفريد الرولة (المرحلة 1)
                </Button>
              </div>
            ) : null}
          </section>
        </div>
      )}
    </AppShell>
  );
}
