import type { SupabaseClient } from "@supabase/supabase-js";
import type { Database } from "@/integrations/supabase/types";
import { dayBounds, previousDamascusDay, type DailySnapshot } from "./daily-report";
import { generateDailyPdf } from "./daily-report-pdf.server";
import { sendArchiveDocument } from "./archive.server";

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

export async function deliverDailyReport(day = previousDamascusDay()) {
  const { supabaseAdmin: db } = await import("@/integrations/supabase/client.server");
  const { data: claimed, error: claimError } = await db.rpc("claim_daily_report", { _day: day });
  if(claimError) throw claimError;
  if(!claimed) return { sent: false, reason: "already_sent_or_busy" };
  try {
    const { data: cached, error: cacheError } = await db.from("daily_reports").select("*").eq("report_day",day).single();
    if(cacheError) throw cacheError;
    let base64 = cached.pdf_base64;
    let filename = cached.filename || `Masto_Daily_${day}.pdf`;
    let pageCount = cached.page_count ?? 0;
    if(!base64) {
      const report = await buildDailyReport(db,day);
      base64 = report.base64; filename = report.filename; pageCount = report.pageCount;
      const { error } = await db.from("daily_reports").update({ pdf_base64:base64, filename, page_count:pageCount, generated_at:new Date().toISOString() }).eq("id",cached.id);
      if(error) throw error;
    }
    const { data: settings, error: settingsError } = await db.from("telegram_settings").select("archive_chat_id").eq("id",1).single();
    if(settingsError) throw settingsError;
    if(!settings.archive_chat_id) throw new Error("بوت الأرشيف غير مربوط");
    const bytes = Uint8Array.from(atob(base64),(c)=>c.charCodeAt(0));
    const result = await sendArchiveDocument(settings.archive_chat_id, bytes, filename, `التقرير اليومي الشامل — ماستو ستيل — ${day}\nالوارد والصادر، الفواتير، الدرفلة، الهالك، المخزون والمرفقات. ${pageCount} صفحات.`);
    const { error } = await db.from("daily_reports").update({ status:"sent", sent_at:new Date().toISOString(), telegram_message_id:result.message_id, last_error:null }).eq("id",cached.id);
    if(error) throw error;
    return { sent:true, reason:null };
  } catch(e) {
    await db.from("daily_reports").update({ status:"failed", last_error:e instanceof Error ? e.message : "تعذر الإرسال" }).eq("report_day",day);
    throw e;
  }
}

export async function deliverDueReports() {
  const { supabaseAdmin: db } = await import("@/integrations/supabase/client.server");
  const day = previousDamascusDay();
  const { data, error } = await db.from("daily_reports").select("report_day").neq("status","sent").lte("report_day",day).order("report_day").limit(2);
  if(error) throw error;
  const due = [...new Set([...(data ?? []).map((r)=>r.report_day),day])];
  const results = [];
  // At most three reports per run; failed reports stay saved for the next scheduled run.
  for(const d of due) results.push({ day:d, ...await deliverDailyReport(d) });
  return results;
}