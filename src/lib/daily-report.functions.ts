import { createServerFn } from "@tanstack/react-start";
import { z } from "zod";
import { requireSupabaseAuth } from "@/integrations/supabase/auth-middleware";
import { damascusDay, dayBounds } from "./daily-report";

const input = z.object({ day:z.string().regex(/^\d{4}-\d{2}-\d{2}$/), send:z.boolean().default(false) });
export const dailyReport = createServerFn({ method:"POST" }).middleware([requireSupabaseAuth]).inputValidator((data:unknown)=>input.parse(data)).handler(async ({ data, context }) => {
  const { data:roles, error } = await context.supabase.from("user_roles").select("role").eq("user_id",context.userId);
  if(error || !(roles ?? []).some((r)=>["admin","manager"].includes(r.role as string))) throw new Error("التقرير الشامل متاح للإدارة ومدير الشركة فقط");
  dayBounds(data.day);
  if(data.day > damascusDay()) throw new Error("اختر اليوم أو تاريخاً سابقاً");
  const { supabaseAdmin:db } = await import("@/integrations/supabase/client.server");
  const { buildDailyReport, deliverDailyReport } = await import("./daily-report.server");
  if(data.send && data.day < damascusDay()) {
    const result = await deliverDailyReport(data.day);
    return { sent:result.sent, reason:result.reason, base64:null, filename:null };
  }
  const report = await buildDailyReport(db,data.day);
  if(data.send) {
    const { data:settings, error:settingsError } = await db.from("telegram_settings").select("archive_chat_id").eq("id",1).single();
    if(settingsError || !settings?.archive_chat_id) throw new Error("اربط بوت الأرشيف من الإدارة أولاً");
    const { sendArchiveDocument } = await import("./archive.server");
    await sendArchiveDocument(settings.archive_chat_id,report.bytes,report.filename,`ماستو ستيل — تقرير ${data.day} حتى وقت الإصدار — ${report.pageCount} صفحات`);
    return { sent:true, reason:null, base64:null, filename:report.filename };
  }
  return { sent:false, reason:null, base64:report.base64, filename:report.filename };
});