import { createFileRoute } from "@tanstack/react-router";
import { z } from "zod";
import { authenticateCronRequest } from "@/integrations/supabase/cron-auth";

export const Route = createFileRoute("/api/public/hooks/daily-report")({
  server: { handlers: { POST: async ({ request }) => {
    const failure = await authenticateCronRequest(request);
    if(failure) return failure;
    const body = z.object({ kind:z.literal("daily-report") }).safeParse(await request.json().catch(()=>null));
    if(!body.success) return Response.json({ error:"Invalid request" },{status:400});
    try { const { deliverDueReports } = await import("@/lib/daily-report.server"); return Response.json({ ok:true, reports:await deliverDueReports() }); }
    catch { return Response.json({ ok:false, error:"Report delivery failed; retained for retry" },{status:500}); }
  } } },
});