import type { SupabaseClient } from "@supabase/supabase-js";
import type { Database } from "@/integrations/supabase/types";
import { dayBounds, previousDamascusDay, type DailySnapshot } from "./daily-report";
import { generateDailyPdf } from "./daily-report-pdf.server";
import { sendArchiveDocument } from "./archive.server";
import { warehouseBot } from "./warehouse-bots.server";

type Client = SupabaseClient<Database>;
// Fetch every page; default database row limits must not silently truncate the report.
async function all<T>(getPage: (from: number, to: number) => PromiseLike<{ data: T[] | null; error: unknown }>) {
  const rows: T[] = [];
  for (let from = 0; ; from += 500) {
    const result = await getPage(from, from + 499);
    if (result.error) throw result.error;
    rows.push(...(result.data ?? []));
    if ((result.data?.length ?? 0) < 500) return rows;
  }
}
export async function readDailySnapshot(db: Client, day: string, warehouseId?: string | null): Promise<DailySnapshot> {
  const { start, end } = dayBounds(day);
  const generatedAt = new Date().toISOString();
  const cutoff = generatedAt < end ? generatedAt : end;
  const movements = await all((from, to) => {
    let q = db.from("movements").select("*").lt("created_at", cutoff).order("created_at").order("id").range(from, to);
    if (warehouseId) q = q.eq("warehouse_id", warehouseId);
    return q;
  });
  const [invoices, rolling, archives, whs, customerCoilEvents] = await Promise.all([
    all((from, to) => { let q = db.from("invoices").select("*, invoice_items(*)").gte("created_at", start).lt("created_at", cutoff).order("created_at").order("id").range(from,to); if (warehouseId) q=q.eq("warehouse_id",warehouseId); return q; }),
    all((from,to) => { let q = db.from("rolling_jobs").select("*, movement:movements!rolling_jobs_movement_id_fkey(material, material_spec), sheets:rolling_sheets!rolling_sheets_job_id_fkey(*, output:movements!rolling_sheets_output_movement_id_fkey(qr_code))").gte("created_at",start).lt("created_at",cutoff).order("created_at").order("id").range(from,to); if(warehouseId) q=q.eq("warehouse_id",warehouseId); return q; }),
    all((from,to) => { let q=db.from("archives").select("*").gte("created_at",start).lt("created_at",cutoff).order("created_at").order("id").range(from,to); if(warehouseId) q=q.eq("warehouse_id",warehouseId); return q; }),
    db.from("warehouses").select("id,name").order("name"),
    all((from,to) => { let q=db.from("customer_coil_events").select("*").gte("created_at",start).lt("created_at",cutoff).order("created_at").order("id").range(from,to); if(warehouseId) q=q.eq("warehouse_id",warehouseId); return q; }),
  ]);
  if (whs.error) throw whs.error;
  // Warehouse-scoped callers never receive global audit JSON belonging to other warehouses.
  const audits = warehouseId ? [] : await all((from,to) => db.from("audit_logs").select("*").gte("created_at",start).lt("created_at",cutoff).order("created_at").order("id").range(from,to));
  return { day, cutoff, generatedAt, movements, invoices, rolling, archives, audits, customerCoilEvents, warehouses: whs.data ?? [] };
}
const encode = (bytes: Uint8Array) => { let binary = ""; for(let i=0;i<bytes.length;i+=8192) binary += String.fromCharCode(...bytes.subarray(i,i+8192)); return btoa(binary); };
export async function buildDailyReport(db: Client, day: string, warehouseId?: string | null) {
  const snapshot = await readDailySnapshot(db,day,warehouseId);
  const pdf = await generateDailyPdf(snapshot);
  return { ...pdf, base64: encode(pdf.bytes), filename: `Masto_Daily_${day}.pdf`, snapshot };
}

export function warehouseReportFilename(name: string, day: string) {
  const safe = name.trim().replace(/[\\/:*?"<>|]+/g, "").replace(/\s+/g, "_") || "Warehouse";
  return `${safe}_${day}.pdf`;
}

export async function deliverDailyReport(day: string, warehouse: { id: string; name: string }) {
  const { supabaseAdmin: db } = await import("@/integrations/supabase/client.server");
  const { data: claimed, error: claimError } = await db.rpc("claim_warehouse_daily_report", { _day: day, _wh: warehouse.id });
  if(claimError) throw claimError;
  if(!claimed) return { sent: false, reason: "already_sent_or_busy" };
  const match = () => db.from("daily_reports").select("*").eq("report_day",day).eq("warehouse_id",warehouse.id);
  try {
    const { data: cached, error: cacheError } = await match().single();
    if(cacheError) throw cacheError;
    let base64 = cached.pdf_base64;
    const filename = warehouseReportFilename(warehouse.name, day);
    let pageCount = cached.page_count ?? 0;
    if(!base64) {
      const report = await buildDailyReport(db,day,warehouse.id);
      base64 = report.base64; pageCount = report.pageCount;
      const { error } = await db.from("daily_reports").update({ pdf_base64:base64, filename, page_count:pageCount, generated_at:new Date().toISOString() }).eq("id",cached.id);
      if(error) throw error;
    }
    // A warehouse with its own archive bot receives only its own file there; others use the shared bot.
    const own = await warehouseBot(warehouse.id, "archive");
    let chatId: number | null;
    if (own) chatId = own.chatId;
    else {
      const { data: settings, error: settingsError } = await db.from("telegram_settings").select("archive_chat_id").eq("id",1).single();
      if(settingsError) throw settingsError;
      chatId = settings.archive_chat_id;
    }
    if(!chatId) throw new Error("بوت الأرشيف غير مربوط");
    const bytes = Uint8Array.from(atob(base64),(c)=>c.charCodeAt(0));
    const result = await sendArchiveDocument(chatId, bytes, filename, `التقرير اليومي — ${warehouse.name} — ${day}\nالوارد والصادر، الفواتير، الدرفلة، الهالك، المخزون والمرفقات. ${pageCount} صفحات.`, own?.token);
    const { error } = await db.from("daily_reports").update({ status:"sent", sent_at:new Date().toISOString(), telegram_message_id:result.message_id, last_error:null }).eq("id",cached.id);
    if(error) throw error;
    return { sent:true, reason:null };
  } catch(e) {
    await db.from("daily_reports").update({ status:"failed", last_error:e instanceof Error ? e.message : "تعذر الإرسال" }).eq("report_day",day).eq("warehouse_id",warehouse.id);
    throw e;
  }
}

/** One file per active warehouse, all sent to the same archive bot; failures stay saved for the next run. */
export async function deliverDueReports() {
  const { supabaseAdmin: db } = await import("@/integrations/supabase/client.server");
  const day = previousDamascusDay();
  const { data: whs, error: whError } = await db.from("warehouses").select("id,name").eq("active", true).order("name");
  if(whError) throw whError;
  const results: { day: string; warehouse: string; sent: boolean; reason: string | null }[] = [];
  for (const wh of whs ?? []) {
    try { results.push({ day, warehouse: wh.name, ...await deliverDailyReport(day, wh) }); }
    catch (e) { results.push({ day, warehouse: wh.name, sent: false, reason: e instanceof Error ? e.message : "failed" }); }
  }
  return results;
}
