import { createServerFn } from "@tanstack/react-start";
import { z } from "zod";
import { requireSupabaseAuth } from "@/integrations/supabase/auth-middleware";
import { damascusDay } from "./daily-report";

export const deliverOfflineBatch = createServerFn({method:"POST"}).middleware([requireSupabaseAuth]).inputValidator((d:unknown)=>z.object({warehouse:z.string().uuid(),operations:z.array(z.string().uuid()).min(1).max(100)}).parse(d)).handler(async({data,context})=>{
  const {data:rows,error}=await context.supabase.from("offline_receipts").select("operation_id,operation_type,occurred_at,result,warehouse_id").eq("user_id",context.userId).eq("warehouse_id",data.warehouse).in("operation_id",data.operations);
  if(error)throw error;
  if(rows.length!==data.operations.length)throw new Error("عمليات المزامنة غير متاحة");
  const {data:access,error:ae}=await context.supabase.rpc("can_see_warehouse",{_wh:data.warehouse});if(ae||!access)throw new Error("المستودع غير متاح");
  const {supabaseAdmin:db}=await import("@/integrations/supabase/client.server");
  const invoices=[];
  for(const row of rows.filter(r=>r.operation_type==="invoice")) {
    const result=row.result as {id?:string};if(!result.id)continue;
    const {sendInvoiceForPricing}=await import("./telegram.server");
    try {const sent=await sendInvoiceForPricing(result.id);invoices.push({operation:row.operation_id,sent:sent.sent,reason:sent.sent?null:sent.reason??"تعذر الإرسال"});}catch{invoices.push({operation:row.operation_id,sent:false,reason:"تعذر إرسال الفاتورة للبوت"});}
  }
  const reports=[];
  for(const day of [...new Set(rows.map(r=>damascusDay(new Date(r.occurred_at))))]) {
    const stamp=rows.filter(r=>damascusDay(new Date(r.occurred_at))===day).map(r=>r.operation_id).sort().join(",");
    const {data:previous}=await db.from("offline_deliveries").select("status").eq("user_id",context.userId).eq("warehouse_id",data.warehouse).eq("report_day",day).eq("batch_key",stamp).maybeSingle();
    if(previous?.status==="sent"){reports.push({day,sent:true});continue;}
    try {
      const {buildDailyReport}=await import("./daily-report.server");
      const report=await buildDailyReport(db,day,data.warehouse);
      const {data:settings}=await db.from("telegram_settings").select("archive_chat_id").eq("id",1).single();
      if(!settings?.archive_chat_id)throw new Error("بوت الأرشيف غير مربوط");
      const {sendArchiveDocument}=await import("./archive.server");
      await sendArchiveDocument(settings.archive_chat_id,report.bytes,`Masto_Offline_Update_${day}.pdf`,`ماستو ستيل — تحديث ${day} بعد عودة الاتصال؛ عمليات المستودع المتزامنة`);
      const {error:saveError}=await db.from("offline_deliveries").upsert({user_id:context.userId,warehouse_id:data.warehouse,report_day:day,batch_key:stamp,status:"sent",pdf_base64:report.base64,filename:report.filename},{onConflict:"user_id,warehouse_id,report_day,batch_key"});if(saveError)throw saveError;
      reports.push({day,sent:true});
    }catch{reports.push({day,sent:false});}
  }
  return {invoices,reports};
});