import type { Database } from "@/integrations/supabase/types";
import { currentStock, operationalTotals, scrapSnapshot } from "./manager-data";
import { isOperationalMovement } from "./movement-log";
import { CATALOG } from "./catalog";
import { formatArchiveNotesSummary } from "./archive-meta";

type Tables = Database["public"]["Tables"];
export type Movement = Tables["movements"]["Row"];
export type Invoice = Tables["invoices"]["Row"] & { invoice_items: Tables["invoice_items"]["Row"][] };
export type RollingJob = Tables["rolling_jobs"]["Row"] & { sheets: (Tables["rolling_sheets"]["Row"] & { output: { qr_code: string } | null })[]; movement: { material: string; material_spec: string | null } | null };
export type DailySnapshot = {
  day: string; cutoff: string; generatedAt: string;
  warehouses: { id: string; name: string }[];
  movements: Movement[]; invoices: Invoice[]; rolling: RollingJob[];
  audits: Tables["audit_logs"]["Row"][]; archives: Tables["archives"]["Row"][];
  customerCoilEvents?: Tables["customer_coil_events"]["Row"][];
};
export type ReportSection = { title: string; columns: string[]; rows: string[][] };

export function damascusDay(date = new Date()) {
  const parts = new Intl.DateTimeFormat("en-CA", { timeZone: "Asia/Damascus", year: "numeric", month: "2-digit", day: "2-digit" }).formatToParts(date);
  const value = (name: string) => parts.find((p) => p.type === name)?.value ?? "";
  return `${value("year")}-${value("month")}-${value("day")}`;
}
export function dayBounds(day: string) {
  const start = new Date(`${day}T00:00:00+03:00`);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(day) || !Number.isFinite(start.getTime()) || damascusDay(start) !== day) throw new Error("تاريخ غير صالح");
  return { start: start.toISOString(), end: new Date(start.getTime() + 86400000).toISOString() };
}
export function previousDamascusDay(date = new Date()) {
  return damascusDay(new Date(new Date(dayBounds(damascusDay(date)).start).getTime() - 1));
}
export function withinDay(createdAt: string, day: string) {
  const { start, end } = dayBounds(day);
  const timestamp = new Date(createdAt).getTime();
  return timestamp >= new Date(start).getTime() && timestamp < new Date(end).getTime();
}
const n = (value: number | null | undefined) => Number(value ?? 0).toLocaleString("en-US", { maximumFractionDigits: 3 });
const text = (value: string | null | undefined) => value || "—";
const count = (value: number | null | undefined) => value && value > 0 ? n(value) : "—";
const time = (date: string) => new Date(date).toLocaleTimeString("en-GB", { timeZone: "Asia/Damascus", hour: "2-digit", minute: "2-digit" });
const auditFields = ["weight","item_count","material","material_spec","qr_code","invoice_number","customer_name","party_name","notes","verified","verified_by_name","priced","priced_total","scrap_weight","scrap_notes","consumed_weight","output_weight","remaining_weight"];
function auditValues(data: Tables["audit_logs"]["Row"]["new_data"]) {
  if(!data || typeof data !== "object" || Array.isArray(data)) return "—";
  return auditFields.filter((key)=>key in data).map((key)=>`${key}: ${String(data[key] ?? "—")}`).join(" / ") || "—";
}

export function dailySections(s: DailySnapshot): ReportSection[] {
  const wh = (id: string | null) => s.warehouses.find((w) => w.id === id)?.name ?? "غير محدد";
  const daily = s.movements.filter((r) => withinDay(r.created_at, s.day));
  const operational = daily.filter(isOperationalMovement);
  const totals = operationalTotals(daily);
  const jobs = s.rolling.filter((j) => withinDay(j.created_at, s.day));
  const invoices = s.invoices.filter((i) => withinDay(i.created_at, s.day));
  const scrap = scrapSnapshot(jobs);
  const stock = currentStock(s.movements.filter((r) => new Date(r.created_at).getTime() < new Date(s.cutoff).getTime()));
  const movementSection = (kind: string, title: string): ReportSection => ({ title, columns: ["الوقت / الرمز", "المستودع / المادة", "المواصفة", "الوزن كغ / العدد", "الطرف / المنفذ", "التأكيد / الملاحظات"], rows: operational.filter((r) => r.kind === kind).map((r) => [ `${time(r.created_at)} / ${r.qr_code}`, `${wh(r.warehouse_id)} / ${r.material}`, text(r.material_spec), `${n(r.weight)} / ${count(r.item_count)}`, `${text(r.party_name)} / ${text(r.created_by_name)}`, `${r.verified ? `مؤكد: ${text(r.verified_by_name)}` : "غير مؤكد"} / ${text(r.notes)}` ]) });
  return [
    { title: "ملخص اليوم", columns: ["البند", "القيمة"], rows: [
      ["عدد الواردات / وزنها كغ", `${operational.filter((r) => r.kind === "import").length} / ${n(totals.inW)}`],
      ["عدد الصادرات / وزنها كغ", `${operational.filter((r) => r.kind === "export").length} / ${n(totals.outW)}`],
      ["الفواتير / وزن بنودها كغ", `${invoices.length} / ${n(invoices.reduce((a, i) => a + i.total, 0))}`],
      ["عمليات الدرفلة / المستهلك كغ", `${jobs.length} / ${n(jobs.reduce((a, j) => a + Number(j.consumed_weight ?? 0), 0))}`],
      ["هالك اليوم كغ", n(scrap.total)], ["رصيد المخزون الفعلي كغ", n(stock.reduce((a, g) => a + g.balW, 0))],
      ["آخر بيانات مشمولة", new Date(s.cutoff).toLocaleString("en-GB", { timeZone: "Asia/Damascus" })],
      ["ملاحظة", "الفواتير والدرفلة والهالك أقسام مستقلة؛ لا تُجمع أوزانها مع الوارد والصادر لتجنب التكرار."],
    ] },
    movementSection("import", "الواردات"), movementSection("export", "الصادرات"),
    { title: "الفواتير وتفاصيل البنود", columns: ["الفاتورة / المستودع", "العميل / السائق / السيارة", "المادة / المواصفة", "الوزن كغ / العدد", "سعر الطن / المبلغ", "الحالة / الملاحظات"], rows: invoices.flatMap((i) => (i.invoice_items.length ? i.invoice_items : [null]).map((it) => [ `${i.invoice_number} / ${time(i.created_at)} / ${wh(i.warehouse_id)}`, `${i.customer_name} / ${text(i.driver_name)} / ${text(i.vehicle_number)}`, it ? `${it.material} / ${text(it.material_spec)}` : "لا توجد بنود", `${n(it?.weight)} / ${count(it?.quantity)}`, i.priced ? `${n(it?.unit_price)} / ${n(it?.line_total)}` : "غير مسعرة", `${i.verified ? "مؤكدة" : "غير مؤكدة"} / إجمالي الوزن ${n(i.total)} / إجمالي المبلغ ${i.priced ? n(i.priced_total) : "—"} / ${text(i.notes)}` ])) },
    { title: "الدرفلة والألواح الناتجة", columns: ["الرول / المستودع / الوقت", "المادة / نوع العملية", "مستهلك / ألواح / هالك / متبق كغ", "رمز اللوح / المواصفة", "الوزن كغ / العدد", "المنفذ / الملاحظات"], rows: jobs.flatMap((j) => (j.sheets.length ? j.sheets : [null]).map((sh) => [ `${j.qr_code} / ${wh(j.warehouse_id)} / ${time(j.created_at)}`, `${text(j.movement?.material)} ${text(j.movement?.material_spec)} / ${j.mode === "full" ? "كاملة" : "جزئية"}`, `${n(j.consumed_weight)} / ${n(j.output_weight)} / ${n(j.scrap_weight)} / ${n(j.remaining_weight)}`, sh ? `${text(sh.output?.qr_code)} / ${n(sh.thickness_mm)}×${n(sh.width_cm)}×${n(sh.length_cm)}` : "—", `${n(sh?.weight_kg)} / ${count(sh?.sheet_count)}`, `${text(j.created_by_name)} / ${text(j.notes)}` ])) },
    { title: "الهالك حسب الرول", columns: ["الرول", "المستودع / الوقت", "المادة / المواصفة", "الهالك كغ", "الملاحظات / المنفذ"], rows: scrap.rows.map((j) => [j.qr_code, `${wh(j.warehouse_id)} / ${time(j.created_at)}`, `${text(j.movement?.material)} / ${text(j.movement?.material_spec)}`, n(j.scrap_weight), `${text(j.scrap_notes)} / ${text(j.created_by_name)}`]) },
    ...[...new Set([...CATALOG.map((c) => c.name), ...stock.map((g) => g.category)])].map((category): ReportSection => ({ title: `المخزون الفعلي — ${category}`, columns: ["المستودع", "المادة", "المواصفة", "الرصيد كغ", "العدد", "الأكواد المرتبطة"], rows: stock.filter((g) => g.category === category).map((g) => [wh(g.warehouseId), g.material, g.spec || "—", n(g.balW), category === "رول" ? "—" : count(g.count), [...new Set(g.items.filter((r) => r.kind === "import").map((r) => r.qr_code))].join("، ") || "—"]) })),
    { title: "التعديلات والتأكيدات المسجلة اليوم", columns: ["الوقت / المنفذ", "القسم / العملية", "مرجع السجل", "القيم السابقة", "القيم الجديدة"], rows: s.audits.filter((a) => withinDay(a.created_at, s.day) && ["movements","invoices","invoice_items","rolling_jobs","rolling_sheets"].includes(a.table_name)).map((a) => [ `${time(a.created_at)} / ${text(a.actor_name)}`, `${a.table_name} / ${a.action}`, text(a.record_id), auditValues(a.old_data), auditValues(a.new_data) ]) },
    { title: "فهرس الصور والمرفقات", columns: ["الوقت / المستودع", "الاسم", "الملاحظات", "المنفذ"], rows: s.archives.filter((a) => withinDay(a.created_at, s.day)).map((a) => [ `${time(a.created_at)} / ${wh(a.warehouse_id)}`, text(a.name), formatArchiveNotesSummary(a.notes), text(a.created_by_name) ]) },
    { title: "أمانات التفريد للغير — خارج مخزون الشركة", columns: ["الوقت / المستودع / الرمز", "العملية / صاحب الأمانة", "المادة / مواصفة الرول / الوزن كغ", "الألواح: المواصفة / كغ / العدد", "هالك الأمانة / المستلم", "المنفذ / الملاحظات"], rows: (s.customerCoilEvents ?? []).filter(e=>withinDay(e.created_at,s.day)).map(e=>{
      const o=e.details as unknown as Tables["customer_coil_orders"]["Row"];
      const sheets=o.sheets as unknown as {length:number;weight:number;count:number}[];
      return [`${time(e.created_at)} / ${wh(e.warehouse_id)} / ${o.code}`, `${({received:"استلام",flattened:"تفريد",delivered:"تسليم",verified:"تأكيد متابعة",corrected:"تصحيح الأمانة"} as Record<string,string>)[e.action]} / ${o.owner_name}`, `${o.material} / ${o.thickness}×${o.width} / ${n(o.weight)}`, sheets.map(sh=>`${o.thickness}×${o.width}×${sh.length} / ${n(sh.weight)} / ${count(sh.count)}`).join("؛ ")||"—", `${n(o.scrap_weight)} / ${text(o.recipient)}`, `${e.actor_name} / ${text(o.notes)} / ${text(o.scrap_notes)}`];
    }) },
  ];
}