import { useState } from "react";
import { createFileRoute } from "@tanstack/react-router";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Download, Loader2, Search, Undo2 } from "lucide-react";
import { toast } from "sonner";
import { AppShell } from "@/components/AppShell";
import { DateRangeFields } from "@/components/DateRangeFields";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { supabase } from "@/integrations/supabase/client";
import { exportToExcel } from "@/lib/excel";
import { useCurrentStaff } from "@/lib/session";
import { rangeEndIso, rangeStartIso, todayInput } from "@/lib/date-range";
import { RETURN_REASONS, remainingReturnable, canReturn, type ReturnReason } from "@/lib/returns";

export const Route = createFileRoute("/_authenticated/returns")({
  head: () => ({ meta: [
    { title: "المرتجعات | مسطو ستيل" },
    { name: "description", content: "تسجيل مرتجعات العملاء وإعادتها لمخزون المستودع مع سجل بنطاق تاريخ." },
    { property: "og:title", content: "المرتجعات | مسطو ستيل" },
    { property: "og:description", content: "مرتجعات الصادر مربوطة بالحركة الأصلية." },
    { property: "og:type", content: "website" },
    { name: "twitter:card", content: "summary_large_image" },
  ] }),
  component: ReturnsPage,
});

type ExportRow = { id: string; qr_code: string; weight: number; material: string; material_spec: string | null; party_name: string | null; created_at: string };
const kg = (n: number) => `${n.toLocaleString("en-GB", { maximumFractionDigits: 3 })} كغ`;

function ReturnsPage() {
  const { data: staff } = useCurrentStaff();
  const canRecord = staff?.role === "keeper" || staff?.role === "admin";
  const home = staff?.role === "manager" ? "/manager" : staff?.role === "accountant" ? "/accountant" : staff?.role === "modifier" ? "/modifier" : "/dashboard";
  return (
    <AppShell title="المرتجعات" subtitle={staff?.warehouse?.name ?? "كل المستودعات"} backTo={home}>
      {canRecord ? <ReturnForm /> : null}
      <ReturnLog />
    </AppShell>
  );
}

function ReturnForm() {
  const qc = useQueryClient();
  const [q, setQ] = useState("");
  const [term, setTerm] = useState("");
  const [picked, setPicked] = useState<ExportRow | null>(null);
  const [weight, setWeight] = useState("");
  const [reason, setReason] = useState<ReturnReason | "">("");
  const [notes, setNotes] = useState("");

  const found = useQuery({
    queryKey: ["return-search", term],
    enabled: term.length > 0,
    queryFn: async () => {
      const safe = term.replace(/[%,()]/g, "");
      const { data, error } = await supabase.from("movements")
        .select("id, qr_code, weight, material, material_spec, party_name, created_at")
        .eq("kind", "export").is("rolling_job_id", null).neq("stock_class", "scrap")
        .or(`qr_code.ilike.%${safe}%,party_name.ilike.%${safe}%`)
        .order("created_at", { ascending: false }).limit(20);
      if (error) throw error;
      return data as ExportRow[];
    },
  });

  const prior = useQuery({
    queryKey: ["returns-of", picked?.id],
    enabled: !!picked,
    queryFn: async () => {
      const { data, error } = await supabase.from("movements").select("weight").eq("return_of", picked!.id);
      if (error) throw error;
      return data.map((r) => Number(r.weight));
    },
  });
  const left = picked ? remainingReturnable(Number(picked.weight), prior.data ?? []) : 0;

  const save = useMutation({
    mutationFn: async () => {
      if (!picked) throw new Error("اختر الصادر الأصلي");
      const w = Number(weight);
      if (!reason) throw new Error("سبب الإرجاع إلزامي");
      if (!canReturn(Number(picked.weight), prior.data ?? [], w)) throw new Error(`الوزن يجب أن يكون بين 0 و ${kg(left)}`);
      const { data, error } = await supabase.rpc("record_return", { p_source: picked.id, p_weight: w, p_reason: reason, p_notes: notes });
      if (error) throw error;
      return data;
    },
    onSuccess: (m) => {
      toast.success(`تم تسجيل المرتجع ${m?.qr_code ?? ""} وإعادته للمخزون`);
      setPicked(null); setWeight(""); setReason(""); setNotes("");
      for (const key of ["returns-log", "returns-of", "inventory", "export-stock", "ledger", "movements", "acc-movements"]) {
        qc.invalidateQueries({ queryKey: [key] });
      }
    },
    onError: (e) => toast.error(e instanceof Error ? e.message : "تعذر الحفظ"),
  });

  return (
    <section className="panel mb-5 space-y-4 p-4">
      <h2 className="flex items-center gap-2 text-base font-bold"><Undo2 className="size-5 text-primary" />تسجيل مرتجع</h2>
      {!picked ? (
        <>
          <form className="grid grid-cols-[minmax(0,1fr)_auto] gap-2" onSubmit={(e) => { e.preventDefault(); setTerm(q.trim()); }}>
            <Input aria-label="رمز QR للصادر أو اسم العميل" placeholder="رمز QR للصادر أو اسم العميل" value={q} onChange={(e) => setQ(e.target.value)} />
            <Button type="submit" className="h-[2.875rem]"><Search className="size-5" />بحث</Button>
          </form>
          {found.isFetching ? <Loader2 className="mx-auto size-5 animate-spin" /> : null}
          {found.data?.length === 0 ? <p className="text-center text-sm text-muted-foreground">لا يوجد صادر مطابق</p> : null}
          <div className="space-y-2">
            {found.data?.map((r) => (
              <button key={r.id} type="button" onClick={() => setPicked(r)} className="grid w-full grid-cols-[minmax(0,1fr)_auto] gap-2 rounded-lg border border-border p-3 text-right transition-colors hover:border-primary hover:bg-secondary">
                <span className="min-w-0"><span className="block truncate font-bold">{r.party_name ?? "—"}</span><span className="block truncate text-xs text-muted-foreground">{r.material} · <span dir="ltr">{r.material_spec}</span></span></span>
                <span className="text-left"><span className="block font-mono text-sm" dir="ltr">{r.qr_code}</span><span className="block text-xs text-muted-foreground">{kg(Number(r.weight))}</span></span>
              </button>
            ))}
          </div>
        </>
      ) : (
        <form className="space-y-4" onSubmit={(e) => { e.preventDefault(); save.mutate(); }}>
          <div className="rounded-lg bg-secondary p-3 text-sm">
            <p className="font-bold">{picked.party_name ?? "—"} · <span dir="ltr" className="font-mono">{picked.qr_code}</span></p>
            <p className="text-muted-foreground">{picked.material} · <span dir="ltr">{picked.material_spec}</span></p>
            <p className="mt-1">وزن الصادر {kg(Number(picked.weight))} · المتبقي للإرجاع <b>{kg(left)}</b></p>
            <button type="button" className="mt-1 text-xs text-primary underline" onClick={() => setPicked(null)}>تغيير الصادر</button>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="ret-weight">الوزن المرتجع (كغ)</Label>
            <div className="grid grid-cols-[minmax(0,1fr)_auto] gap-2">
              <Input id="ret-weight" type="number" inputMode="decimal" dir="ltr" min={0.001} step={0.001} max={left} required value={weight} onChange={(e) => setWeight(e.target.value)} />
              <Button type="button" variant="outline" className="h-[2.875rem]" onClick={() => setWeight(String(left))}>كامل</Button>
            </div>
          </div>
          <div className="space-y-1.5">
            <Label>سبب الإرجاع</Label>
            <div className="grid grid-cols-2 gap-2">
              {(Object.keys(RETURN_REASONS) as ReturnReason[]).map((k) => (
                <button key={k} type="button" aria-pressed={reason === k} onClick={() => setReason(k)} className={`min-h-12 rounded-lg border p-2 text-sm font-semibold transition-colors ${reason === k ? "border-primary bg-primary text-primary-foreground" : "border-border hover:bg-secondary"}`}>{RETURN_REASONS[k]}</button>
              ))}
            </div>
          </div>
          <div className="space-y-1.5"><Label htmlFor="ret-notes">ملاحظات</Label><Textarea id="ret-notes" value={notes} onChange={(e) => setNotes(e.target.value)} /></div>
          <Button type="submit" className="h-12 w-full text-base" disabled={save.isPending || left <= 0}>
            {save.isPending ? <Loader2 className="size-5 animate-spin" /> : <Undo2 className="size-5" />}حفظ المرتجع
          </Button>
        </form>
      )}
    </section>
  );
}

function ReturnLog() {
  const [from, setFrom] = useState(todayInput());
  const [to, setTo] = useState(todayInput());
  const [term, setTerm] = useState("");
  const [reasonFilter, setReasonFilter] = useState("all");
  const { data, isLoading } = useQuery({
    queryKey: ["returns-log", from, to],
    queryFn: async () => {
      let req = supabase.from("movements")
        .select("id, qr_code, weight, material, material_spec, party_name, return_reason, notes, created_at, created_by_name, verified, source:return_of(qr_code), warehouse:warehouses(name)")
        .not("return_of", "is", null).order("created_at", { ascending: false }).limit(500);
      const s = rangeStartIso(from); const e = rangeEndIso(to);
      if (s) req = req.gte("created_at", s);
      if (e) req = req.lte("created_at", e);
      const { data, error } = await req;
      if (error) throw error;
      return data;
    },
  });
  const rows = (data ?? []).filter((r) => {
    if (reasonFilter !== "all" && r.return_reason !== reasonFilter) return false;
    const t = term.trim().toLowerCase();
    if (!t) return true;
    return [r.qr_code, r.party_name, r.material, r.material_spec, r.source?.qr_code, r.notes]
      .filter(Boolean)
      .some((v) => String(v).toLowerCase().includes(t));
  });
  const total = rows.reduce((s, r) => s + Number(r.weight), 0);
  function handleExport() {
    exportToExcel(
      `masto-returns-${todayInput()}`,
      "المرتجعات",
      ["التاريخ", "الرمز", "مرجع الصادر", "العميل", "المادة", "المواصفة", "الوزن (كغ)", "السبب", "الحالة", "ملاحظات"],
      rows.map((r) => [
        new Date(r.created_at).toLocaleString("en-GB"),
        r.qr_code,
        r.source?.qr_code ?? "",
        r.party_name ?? "",
        r.material,
        r.material_spec ?? "",
        Number(r.weight),
        RETURN_REASONS[r.return_reason as ReturnReason] ?? r.return_reason ?? "",
        r.verified ? "مدقق" : "بانتظار التدقيق",
        r.notes ?? "",
      ]),
    );
  }
  return (
    <section className="space-y-3">
      <div className="panel flex flex-wrap items-end gap-3 p-4">
        <DateRangeFields id="returns" from={from} to={to} onFrom={setFrom} onTo={setTo} />
        <select
          value={reasonFilter}
          onChange={(e) => setReasonFilter(e.target.value)}
          className="h-10 rounded-md border border-input bg-secondary px-3 text-sm"
        >
          <option value="all">كل الأسباب</option>
          {(Object.keys(RETURN_REASONS) as ReturnReason[]).map((k) => (
            <option key={k} value={k}>{RETURN_REASONS[k]}</option>
          ))}
        </select>
        <div className="relative min-w-[180px] flex-1">
          <Search className="pointer-events-none absolute start-3 top-3 size-4 text-muted-foreground" />
          <Input value={term} onChange={(e) => setTerm(e.target.value)} placeholder="بحث بالعميل، المادة أو QR..." className="ps-9" />
        </div>
        <Button variant="secondary" className="gap-1.5" onClick={handleExport}><Download className="size-4" />Excel (.xlsx)</Button>
        <p className="text-sm">الإجمالي: <b>{kg(total)}</b> · {rows.length.toLocaleString("en-GB")} مرتجع</p>
      </div>
      {isLoading ? <Loader2 className="mx-auto size-6 animate-spin" /> : null}
      {rows.length === 0 ? <div className="panel p-6 text-center text-sm text-muted-foreground">لا توجد مرتجعات مطابقة في هذه الفترة</div> : null}
      <div className="grid gap-2 md:grid-cols-2">
        {rows.map((r) => (
          <article key={r.id} className="panel space-y-1 p-3 text-sm">
            <div className="grid grid-cols-[minmax(0,1fr)_auto] gap-2">
              <p className="truncate font-bold">{r.party_name ?? "—"}</p>
              <p className="font-bold text-primary">{kg(Number(r.weight))}</p>
            </div>
            <p className="text-muted-foreground">{r.material} · <span dir="ltr">{r.material_spec}</span></p>
            <p>السبب: {RETURN_REASONS[r.return_reason as ReturnReason] ?? r.return_reason} · {r.verified ? "مدقق ✓" : "بانتظار التدقيق"}</p>
            <p className="text-xs text-muted-foreground" dir="ltr">{r.qr_code} ← {r.source?.qr_code} · {new Date(r.created_at).toLocaleString("en-GB")}</p>
            {r.warehouse?.name ? <p className="text-xs text-muted-foreground">{r.warehouse.name} · {r.created_by_name}</p> : null}
            {r.notes ? <p className="text-xs">{r.notes}</p> : null}
          </article>
        ))}
      </div>
    </section>
  );
}
