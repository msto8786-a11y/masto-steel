import { useMemo, useState } from "react";
import { Link } from "@tanstack/react-router";
import { useQuery } from "@tanstack/react-query";
import {
  ChevronDown,
  ChevronLeft,
  Download,
  FileText,
  Layers,
  Loader2,
  Printer,
  QrCode,
  RotateCcw,
  Scale,
  Search,
} from "lucide-react";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { supabase } from "@/integrations/supabase/client";
import { exportToExcel } from "@/lib/excel";
import { useCurrentStaff, useWarehouses } from "@/lib/session";
import { buildLiveCoilInventory, type CoilStatus, type LiveCoilGroup, type LiveCoilItem } from "@/lib/coil-stock";
import type { InvRow } from "@/lib/inventory";

const fmtKg = (n: number) => `${Number(n || 0).toLocaleString("en-GB", { maximumFractionDigits: 2 })} كغ`;
const fmtDate = (iso: string) => new Date(iso).toLocaleDateString("en-GB");
const fmtDateTime = (iso: string) => new Date(iso).toLocaleString("en-GB");

function escapeHtml(s: string) {
  return s.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c] ?? c));
}

function exportCoilLivePdf(groups: LiveCoilGroup[], totalCoils: number, totalWeight: number, subtitle: string) {
  const w = window.open("", "_blank", "noopener,noreferrer");
  if (!w) return;
  const rowsHtml = groups
    .map(
      (g) => `
      <tr class="group-row">
        <td colspan="4"><strong>${escapeHtml(g.material)} — ${escapeHtml(g.displaySpec)}</strong> (${g.coilCount} رولة)</td>
        <td class="num"><strong>${escapeHtml(fmtKg(g.totalRemaining))}</strong></td>
      </tr>
      ${g.coils
        .map(
          (c) => `
        <tr>
          <td class="mono">${escapeHtml(c.qrCode)}</td>
          <td>${escapeHtml(c.displaySpec)}</td>
          <td>${c.status === "partial" ? "مدرفلة جزئياً" : "كاملة"}</td>
          <td class="num">${c.status === "partial" ? `${escapeHtml(fmtKg(c.remainingWeight))} / ${escapeHtml(fmtKg(c.originalWeight))}` : escapeHtml(fmtKg(c.originalWeight))}</td>
          <td class="num"><strong>${escapeHtml(fmtKg(c.remainingWeight))}</strong></td>
        </tr>`,
        )
        .join("")}`,
    )
    .join("");

  w.document.write(`<!doctype html>
<html dir="rtl" lang="ar">
<head>
  <meta charset="utf-8" />
  <title>جرد رول الحديد الحي — مسطو ستيل</title>
  <style>
    @page { size: A4 portrait; margin: 14mm; }
    body { font-family: Cairo, Tahoma, sans-serif; color: #111; margin: 0; font-size: 12px; }
    header { display: flex; justify-content: space-between; align-items: baseline; border-bottom: 2px solid #c2410c; padding-bottom: 8px; margin-bottom: 12px; }
    h1 { margin: 0; font-size: 18px; }
    .meta { color: #555; font-size: 11px; }
    .summary { display: flex; gap: 16px; background: #f4f4f5; padding: 10px 14px; border-radius: 6px; margin-bottom: 12px; font-weight: bold; }
    table { width: 100%; border-collapse: collapse; }
    th, td { border: 1px solid #d4d4d8; padding: 6px 8px; text-align: right; }
    th { background: #18181b; color: #fff; font-size: 11px; }
    .group-row td { background: #fff7ed; color: #9a3412; }
    .mono { font-family: monospace; direction: ltr; text-align: left; }
    .num { font-variant-numeric: tabular-nums; white-space: nowrap; }
    tfoot td { background: #f4f4f5; font-weight: bold; font-size: 13px; }
  </style>
</head>
<body>
  <header>
    <div>
      <h1>مسطو ستيل — جرد رول الحديد الحي</h1>
      <div class="meta">${escapeHtml(subtitle)}</div>
    </div>
    <div class="meta">${escapeHtml(new Date().toLocaleString("en-GB"))}</div>
  </header>
  <div class="summary">
    <span>عدد الرولات المتوفرة: ${totalCoils}</span>
    <span>إجمالي الوزن المتاح: ${escapeHtml(fmtKg(totalWeight))} (${(totalWeight / 1000).toLocaleString("en-GB", { maximumFractionDigits: 3 })} طن)</span>
  </div>
  <table>
    <thead>
      <tr>
        <th>الرمز</th>
        <th>المواصفات</th>
        <th>الحالة</th>
        <th>الأصلي / المتبقي</th>
        <th>الوزن المتاح</th>
      </tr>
    </thead>
    <tbody>${rowsHtml}</tbody>
    <tfoot>
      <tr>
        <td colspan="4">الإجمالي الكلي (${totalCoils} رولة)</td>
        <td class="num">${escapeHtml(fmtKg(totalWeight))}</td>
      </tr>
    </tfoot>
  </table>
  <script>window.onload = () => window.print();</script>
</body>
</html>`);
  w.document.close();
}

export function CoilDetailsDialog({
  coil,
  warehouseName,
  onClose,
  onOpenMovementDetails,
}: {
  coil: LiveCoilItem | null;
  warehouseName?: string | undefined;
  onClose: () => void;
  onOpenMovementDetails?: ((id: string) => void) | undefined;
}) {
  const { data: staff } = useCurrentStaff();
  const canRoll = staff?.role === "keeper" || staff?.role === "admin";

  const { data: details, isLoading } = useQuery({
    queryKey: ["coil-live-details", coil?.id],
    enabled: Boolean(coil?.id),
    queryFn: async () => {
      if (!coil) return null;
      const [{ data: moveRow }, { data: jobs }] = await Promise.all([
        supabase
          .from("movements")
          .select("id, created_by_name, image_url, notes")
          .eq("id", coil.id)
          .maybeSingle(),
        supabase
          .from("rolling_jobs")
          .select("id, created_at, mode, consumed_weight, output_weight, scrap_weight, remaining_weight, created_by_name, notes")
          .eq("movement_id", coil.id)
          .order("created_at", { ascending: false }),
      ]);

      let photoUrl: string | null = null;
      if (moveRow?.image_url) {
        const { data: signed } = await supabase.storage.from("warehouse").createSignedUrl(moveRow.image_url, 3600);
        photoUrl = signed?.signedUrl ?? null;
      }
      return { moveRow, jobs: jobs ?? [], photoUrl };
    },
  });

  if (!coil) return null;

  const pctRemaining = coil.originalWeight > 0 ? Math.min(100, Math.round((coil.remainingWeight / coil.originalWeight) * 100)) : 100;

  return (
    <Dialog open={Boolean(coil)} onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="max-h-[90vh] overflow-y-auto sm:max-w-xl">
        <DialogHeader>
          <DialogTitle className="flex flex-wrap items-center gap-2">
            <span className="font-mono text-primary" dir="ltr">
              {coil.qrCode}
            </span>
            <span>— {coil.material}</span>
            <span
              className={`rounded-full px-2.5 py-0.5 text-xs font-bold ${
                coil.status === "partial"
                  ? "bg-amber-500/20 text-amber-700 dark:text-amber-300"
                  : "bg-emerald-500/20 text-emerald-700 dark:text-emerald-300"
              }`}
            >
              {coil.status === "partial" ? "مدرفلة جزئياً" : "كاملة"}
            </span>
          </DialogTitle>
        </DialogHeader>

        <div className="space-y-4 text-sm">
          {/* Weight Breakdown */}
          <div className="grid grid-cols-3 gap-2 rounded-lg border border-border bg-secondary/40 p-3 text-center">
            <div>
              <span className="block text-xs text-muted-foreground">الوزن الأصلي</span>
              <strong className="text-base">{fmtKg(coil.originalWeight)}</strong>
            </div>
            <div>
              <span className="block text-xs text-muted-foreground">المستهلك</span>
              <strong className="text-base text-amber-600 dark:text-amber-400">{fmtKg(coil.consumedWeight)}</strong>
            </div>
            <div>
              <span className="block text-xs text-muted-foreground">الوزن المتبقي</span>
              <strong className="text-base text-primary">{fmtKg(coil.remainingWeight)}</strong>
            </div>
          </div>

          {coil.status === "partial" ? (
            <div className="space-y-1">
              <div className="flex justify-between text-xs text-muted-foreground">
                <span>النسبة المتبقية من الرولة</span>
                <span className="font-bold text-foreground">{pctRemaining}%</span>
              </div>
              <div className="h-2 w-full overflow-hidden rounded-full bg-secondary">
                <div className="h-full rounded-full bg-primary transition-all" style={{ width: `${pctRemaining}%` }} />
              </div>
            </div>
          ) : null}

          {/* Metadata */}
          <dl className="grid grid-cols-2 gap-2.5 rounded-lg border border-border/70 p-3 text-xs sm:text-sm">
            <div>
              <dt className="text-muted-foreground">المواصفات</dt>
              <dd className="font-semibold">{coil.displaySpec}</dd>
            </div>
            <div>
              <dt className="text-muted-foreground">تاريخ الدخول</dt>
              <dd className="font-semibold" dir="ltr">
                {fmtDateTime(coil.createdAt)}
              </dd>
            </div>
            <div>
              <dt className="text-muted-foreground">المورّد</dt>
              <dd className="font-semibold">{coil.partyName || "—"}</dd>
            </div>
            <div>
              <dt className="text-muted-foreground">المستودع / المنفذ</dt>
              <dd className="font-semibold">
                {[warehouseName, details?.moveRow?.created_by_name].filter(Boolean).join(" · ") || "—"}
              </dd>
            </div>
            {coil.notes ? (
              <div className="col-span-2">
                <dt className="text-muted-foreground">ملاحظات</dt>
                <dd className="font-medium">{coil.notes}</dd>
              </div>
            ) : null}
          </dl>

          {/* Partial Rolling History */}
          {isLoading ? (
            <div className="flex items-center justify-center gap-2 py-4 text-xs text-muted-foreground">
              <Loader2 className="size-4 animate-spin" />
              جارٍ تحميل سجل الدرفلة وصورة الوزن…
            </div>
          ) : (
            <>
              {details && details.jobs.length > 0 ? (
                <section className="space-y-2">
                  <h4 className="flex items-center gap-1.5 text-xs font-bold text-muted-foreground">
                    <Layers className="size-4 text-primary" />
                    سجل الدرفلات الجزئية على هذه الرولة ({details.jobs.length})
                  </h4>
                  <div className="space-y-1.5">
                    {details.jobs.map((job) => (
                      <div key={job.id} className="rounded-md border border-border bg-secondary/30 p-2.5 text-xs">
                        <div className="flex items-center justify-between gap-2 font-semibold">
                          <span>{job.mode === "full" ? "درفلة كاملة" : "درفلة جزئية"} · {job.created_by_name || "—"}</span>
                          <span dir="ltr" className="text-muted-foreground">
                            {fmtDateTime(job.created_at)}
                          </span>
                        </div>
                        <div className="mt-1 flex flex-wrap gap-x-3 gap-y-1 text-muted-foreground">
                          <span>مستهلك: <strong className="text-foreground">{fmtKg(Number(job.consumed_weight))}</strong></span>
                          <span>ألواح: <strong className="text-emerald-600 dark:text-emerald-400">{fmtKg(Number(job.output_weight))}</strong></span>
                          {Number(job.scrap_weight) > 0 ? (
                            <span>هالك: <strong className="text-destructive">{fmtKg(Number(job.scrap_weight))}</strong></span>
                          ) : null}
                          <span>المتبقي بعدها: <strong className="text-primary">{fmtKg(Number(job.remaining_weight))}</strong></span>
                        </div>
                      </div>
                    ))}
                  </div>
                </section>
              ) : coil.consumptions.length > 0 ? (
                <section className="space-y-2">
                  <h4 className="text-xs font-bold text-muted-foreground">
                    عمليات الخصم المسجلة على هذه الرولة ({coil.consumptions.length})
                  </h4>
                  <div className="space-y-1.5">
                    {coil.consumptions.map((c) => (
                      <div key={c.id} className="flex items-center justify-between rounded-md border border-border bg-secondary/30 px-3 py-2 text-xs">
                        <span>{fmtDate(c.created_at)}{c.party_name ? ` · ${c.party_name}` : ""}</span>
                        <strong className="text-destructive">− {fmtKg(Number(c.weight))}</strong>
                      </div>
                    ))}
                  </div>
                </section>
              ) : null}

              {/* Weight Photo */}
              {details?.photoUrl ? (
                <section className="space-y-1.5">
                  <h4 className="text-xs font-bold text-muted-foreground">صورة الوزن الأصلية</h4>
                  <a href={details.photoUrl} target="_blank" rel="noopener noreferrer" className="block overflow-hidden rounded-lg border border-border">
                    <img src={details.photoUrl} alt="صورة وزن الرولة" className="max-h-56 w-full object-contain bg-black/80" />
                  </a>
                </section>
              ) : null}
            </>
          )}

          {/* Action Buttons */}
          <div className="flex flex-wrap gap-2 border-t border-border pt-3">
            {canRoll ? (
              <Button size="sm" className="gap-1.5" asChild>
                <Link to="/rolling">
                  <Layers className="size-4" />
                  درفلة الرولة
                </Link>
              </Button>
            ) : null}
            {canRoll ? (
              <Button variant="secondary" size="sm" className="gap-1.5" asChild>
                <Link to="/qr">
                  <QrCode className="size-4" />
                  طباعة QR
                </Link>
              </Button>
            ) : null}
            {onOpenMovementDetails ? (
              <Button
                type="button"
                variant="outline"
                size="sm"
                className="gap-1.5"
                onClick={() => {
                  const id = coil.id;
                  onClose();
                  onOpenMovementDetails(id);
                }}
              >
                <Printer className="size-4" />
                بطاقة الحركة الكاملة
              </Button>
            ) : null}
          </div>
        </div>
      </DialogContent>
    </Dialog>
  );
}

export function CoilLiveInventory({
  rows,
  showWarehouse = false,
  warehouseId = "all",
  onWarehouseChange,
  toDate = "",
  onOpenMovementDetails,
}: {
  rows: readonly InvRow[];
  showWarehouse?: boolean;
  warehouseId?: string;
  onWarehouseChange?: (wh: string) => void;
  toDate?: string;
  onOpenMovementDetails?: (id: string) => void;
}) {
  const { data: warehouses = [] } = useWarehouses();
  const [term, setTerm] = useState("");
  const [status, setStatus] = useState<"all" | CoilStatus>("all");
  const [thickness, setThickness] = useState("all");
  const [width, setWidth] = useState("all");
  const [expandedKeys, setExpandedKeys] = useState<Record<string, boolean>>({});
  const [selectedCoil, setSelectedCoil] = useState<LiveCoilItem | null>(null);

  const whMap = useMemo(() => new Map(warehouses.map((w) => [w.id, w.name])), [warehouses]);

  const inventory = useMemo(
    () =>
      buildLiveCoilInventory(rows, {
        warehouseId,
        term,
        status,
        thickness,
        width,
        to: toDate,
      }),
    [rows, warehouseId, term, status, thickness, width, toDate],
  );

  const hasFilters = Boolean(term || status !== "all" || thickness !== "all" || width !== "all");
  const allExpanded = inventory.groups.length > 0 && inventory.groups.every((g) => expandedKeys[g.key]);

  function toggleGroup(key: string) {
    setExpandedKeys((prev) => ({ ...prev, [key]: !prev[key] }));
  }

  function toggleAll() {
    if (allExpanded) {
      setExpandedKeys({});
    } else {
      const next: Record<string, boolean> = {};
      for (const g of inventory.groups) next[g.key] = true;
      setExpandedKeys(next);
    }
  }

  function handleExportExcel() {
    exportToExcel(
      `masto-coils-live-${new Date().toISOString().slice(0, 10)}`,
      "جرد الرول الحي",
      ["الرمز", "المادة", "المواصفات", "الحالة", "الوزن الأصلي (كغ)", "المستهلك (كغ)", "الوزن المتاح (كغ)", "المورّد", "تاريخ الدخول"],
      [
        ...inventory.coils.map((c) => [
          c.qrCode,
          c.material,
          c.displaySpec,
          c.status === "partial" ? "مدرفلة جزئياً" : "كاملة",
          c.originalWeight,
          c.consumedWeight,
          c.remainingWeight,
          c.partyName ?? "",
          fmtDate(c.createdAt),
        ]),
        ["الإجمالي", `${inventory.totalCoils} رولة`, "", "", "", "", inventory.totalWeight, "", ""],
      ],
    );
  }

  return (
    <div className="space-y-4">
      {/* Live Summary Strip */}
      <div className="grid grid-cols-2 gap-3 sm:grid-cols-3">
        <div className="panel flex items-center gap-3 p-3.5">
          <span className="inline-flex size-10 shrink-0 items-center justify-center rounded-xl bg-primary/15 text-primary">
            <Scale className="size-5" />
          </span>
          <div className="min-w-0">
            <p className="text-xs text-muted-foreground">إجمالي الوزن المتاح</p>
            <p className="truncate text-base font-black text-primary">{fmtKg(inventory.totalWeight)}</p>
          </div>
        </div>
        <div className="panel flex items-center gap-3 p-3.5">
          <span className="inline-flex size-10 shrink-0 items-center justify-center rounded-xl bg-emerald-500/15 text-emerald-600 dark:text-emerald-400">
            <Layers className="size-5" />
          </span>
          <div className="min-w-0">
            <p className="text-xs text-muted-foreground">عدد الرولات المتوفرة</p>
            <p className="truncate text-base font-black">{inventory.totalCoils} رولة</p>
          </div>
        </div>
        <div className="panel col-span-2 flex items-center justify-between gap-2 p-3.5 sm:col-span-1">
          <div className="text-xs text-muted-foreground">
            <span className="block">مجموعات المواصفات</span>
            <strong className="text-base text-foreground">{inventory.groups.length} مواصفة</strong>
          </div>
          {inventory.groups.length > 0 ? (
            <Button type="button" variant="outline" size="sm" onClick={toggleAll}>
              {allExpanded ? "طي الكل" : "توسيع الكل"}
            </Button>
          ) : null}
        </div>
      </div>

      {/* Filters & Export Bar */}
      <div className="panel space-y-3 p-4">
        <div className="flex flex-wrap items-center gap-2.5">
          <div className="relative min-w-[200px] flex-1">
            <Search className="pointer-events-none absolute start-3 top-3 size-4 text-muted-foreground" />
            <Input
              value={term}
              onChange={(e) => setTerm(e.target.value)}
              placeholder="بحث بالرمز، المواصفة، أو المورّد…"
              className="ps-9"
            />
          </div>

          {showWarehouse && onWarehouseChange ? (
            <select
              value={warehouseId}
              onChange={(e) => onWarehouseChange(e.target.value)}
              className="h-10 rounded-md border border-input bg-secondary px-3 text-sm"
            >
              <option value="all">كل المستودعات</option>
              {warehouses.map((w) => (
                <option key={w.id} value={w.id}>
                  {w.name}
                </option>
              ))}
            </select>
          ) : null}

          <select
            value={thickness}
            onChange={(e) => setThickness(e.target.value)}
            aria-label="فلتر السماكة"
            className="h-10 rounded-md border border-input bg-secondary px-3 text-sm"
          >
            <option value="all">كل السماكات</option>
            {inventory.thicknesses.map((t) => (
              <option key={t} value={t}>
                سماكة {t} مم
              </option>
            ))}
          </select>

          <select
            value={width}
            onChange={(e) => setWidth(e.target.value)}
            aria-label="فلتر العرض"
            className="h-10 rounded-md border border-input bg-secondary px-3 text-sm"
          >
            <option value="all">كل العروض</option>
            {inventory.widths.map((w) => (
              <option key={w} value={w}>
                عرض {w} سم
              </option>
            ))}
          </select>

          <Button type="button" variant="secondary" size="sm" className="h-10 gap-1.5" disabled={inventory.totalCoils === 0} onClick={handleExportExcel}>
            <Download className="size-4" />
            Excel
          </Button>
          <Button
            type="button"
            variant="outline"
            size="sm"
            className="h-10 gap-1.5"
            disabled={inventory.totalCoils === 0}
            onClick={() =>
              exportCoilLivePdf(
                inventory.groups,
                inventory.totalCoils,
                inventory.totalWeight,
                warehouseId === "all" ? "كل المستودعات — رولات ملكية الشركة" : (whMap.get(warehouseId) ?? "المستودع"),
              )
            }
          >
            <FileText className="size-4" />
            PDF
          </Button>
        </div>

        <div className="flex flex-wrap items-center justify-between gap-2">
          <div className="flex flex-wrap gap-1.5">
            {(
              [
                ["all", "الكل"],
                ["full", "كاملة"],
                ["partial", "مدرفلة جزئياً"],
              ] as const
            ).map(([v, label]) => (
              <button
                key={v}
                type="button"
                onClick={() => setStatus(v)}
                className={`rounded-full border px-3 py-1 text-xs font-bold transition-colors ${
                  status === v
                    ? "border-primary bg-primary text-primary-foreground"
                    : "border-border bg-secondary/50 text-muted-foreground hover:text-foreground"
                }`}
              >
                {label}
              </button>
            ))}
          </div>

          {hasFilters ? (
            <Button
              type="button"
              variant="ghost"
              size="sm"
              className="gap-1 text-xs"
              onClick={() => {
                setTerm("");
                setStatus("all");
                setThickness("all");
                setWidth("all");
              }}
            >
              <RotateCcw className="size-3.5" />
              إعادة ضبط
            </Button>
          ) : null}
        </div>
      </div>

      {/* Accordion Grouped by Specification */}
      {inventory.groups.length === 0 ? (
        <div className="panel p-10 text-center text-sm text-muted-foreground">
          لا توجد رولات متوفرة مطابقة للفلاتر الحالية.
        </div>
      ) : (
        <div className="space-y-2.5">
          {inventory.groups.map((group) => {
            const isOpen = Boolean(expandedKeys[group.key]);
            return (
              <div key={group.key} className="panel overflow-hidden">
                <button
                  type="button"
                  aria-expanded={isOpen}
                  onClick={() => toggleGroup(group.key)}
                  className="flex w-full items-center justify-between gap-3 px-4 py-3.5 text-start transition-colors hover:bg-secondary/50"
                >
                  <div className="flex min-w-0 items-center gap-3">
                    <span className="inline-flex size-8 shrink-0 items-center justify-center rounded-lg bg-primary/15 text-primary">
                      {isOpen ? <ChevronDown className="size-5" /> : <ChevronLeft className="size-5" />}
                    </span>
                    <div className="min-w-0">
                      <div className="flex flex-wrap items-center gap-2">
                        <strong className="text-base">{group.material}</strong>
                        <span className="rounded bg-secondary px-2 py-0.5 text-xs font-bold text-foreground">
                          {group.displaySpec}
                        </span>
                      </div>
                      <div className="mt-1 flex flex-wrap items-center gap-2 text-xs text-muted-foreground">
                        <span>العدد: <strong className="text-foreground">{group.coilCount} رولة</strong></span>
                        {group.fullCount > 0 ? (
                          <span className="text-emerald-600 dark:text-emerald-400">· {group.fullCount} كاملة</span>
                        ) : null}
                        {group.partialCount > 0 ? (
                          <span className="text-amber-600 dark:text-amber-400">· {group.partialCount} جزئية</span>
                        ) : null}
                      </div>
                    </div>
                  </div>
                  <div className="shrink-0 text-end">
                    <span className="block text-base font-black text-primary">{fmtKg(group.totalRemaining)}</span>
                    <span className="text-[11px] text-muted-foreground">
                      {isOpen ? "إخفاء الرولات" : "عرض الرولات"}
                    </span>
                  </div>
                </button>

                {isOpen ? (
                  <div className="divide-y divide-border/70 border-t border-border bg-secondary/20">
                    {group.coils.map((coil) => (
                      <button
                        key={coil.id}
                        type="button"
                        onClick={() => setSelectedCoil(coil)}
                        className="grid w-full grid-cols-[auto_minmax(0,1fr)_auto_auto] items-center gap-3 px-4 py-3 text-start text-sm transition-colors hover:bg-secondary/60"
                      >
                        <span className="font-mono text-sm font-black text-primary" dir="ltr">
                          {coil.qrCode}
                        </span>
                        <span className="truncate text-xs text-muted-foreground sm:text-sm">
                          {coil.displaySpec}
                        </span>
                        <span
                          className={`shrink-0 rounded-full px-2.5 py-0.5 text-[11px] font-bold ${
                            coil.status === "partial"
                              ? "bg-amber-500/20 text-amber-700 dark:text-amber-300"
                              : "bg-emerald-500/20 text-emerald-700 dark:text-emerald-300"
                          }`}
                        >
                          {coil.status === "partial" ? "مدرفلة جزئياً" : "كاملة"}
                        </span>
                        <span className="shrink-0 text-end">
                          <strong className="block text-sm font-black text-foreground">{fmtKg(coil.remainingWeight)}</strong>
                          {coil.status === "partial" ? (
                            <span className="block text-[10px] text-muted-foreground">من أصل {fmtKg(coil.originalWeight)}</span>
                          ) : null}
                        </span>
                      </button>
                    ))}
                  </div>
                ) : null}
              </div>
            );
          })}
        </div>
      )}

      <CoilDetailsDialog
        coil={selectedCoil}
        warehouseName={selectedCoil?.warehouseId ? whMap.get(selectedCoil.warehouseId) : undefined}
        onClose={() => setSelectedCoil(null)}
        onOpenMovementDetails={onOpenMovementDetails}
      />
    </div>
  );
}
