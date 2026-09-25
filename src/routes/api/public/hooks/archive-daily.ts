import { createFileRoute } from "@tanstack/react-router";
import { createHash, timingSafeEqual } from "crypto";

async function authorized(request: Request): Promise<boolean> {
  const match = /^Bearer ([^\s,]+)$/.exec(request.headers.get("authorization") ?? "");
  const token = match?.[1];
  if (!token) return false;
  const envSecret = process.env["LOVABLE_CRON_SECRET"];
  const digest = (v: string) => createHash("sha256").update(v, "utf8").digest();
  if (envSecret && timingSafeEqual(digest(token), digest(envSecret))) return true;
  const { supabaseAdmin } = await import("@/integrations/supabase/client.server");
  const { data } = await supabaseAdmin.from("telegram_settings").select("cron_token").eq("id", 1).single();
  return !!data?.cron_token && timingSafeEqual(digest(token), digest(data.cron_token));
}

export const Route = createFileRoute("/api/public/hooks/archive-daily")({
  server: {
    handlers: {
      POST: async ({ request }) => {
        if (!(await authorized(request))) return new Response("Unauthorized", { status: 401 });
        try {
          const { migrateDailyArchive } = await import("@/lib/archive.server");
          const result = await migrateDailyArchive();
          return Response.json({ ok: true, ...result });
        } catch (e) {
          return Response.json({ ok: false, error: (e as Error).message }, { status: 500 });
        }
      },
    },
  },
});
