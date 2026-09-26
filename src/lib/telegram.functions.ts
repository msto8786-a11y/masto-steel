import { createServerFn } from "@tanstack/react-start";
import { z } from "zod";
import { requireSupabaseAuth } from "@/integrations/supabase/auth-middleware";

export const notifyInvoice = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .inputValidator((d) => z.object({ invoiceId: z.string().uuid() }).parse(d))
  .handler(async ({ data, context }) => {
    // caller must be able to see the invoice (staff) — RLS enforces
    const { data: inv } = await context.supabase.from("invoices").select("id").eq("id", data.invoiceId).maybeSingle();
    if (!inv) throw new Error("not found");
    const { sendInvoiceForPricing } = await import("./telegram.server");
    try {
      return await sendInvoiceForPricing(data.invoiceId);
    } catch (e) {
      return { sent: false, reason: (e as Error).message };
    }
  });

export const getTelegramLink = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .handler(async ({ context }) => {
    const { data: isAdmin } = await context.supabase.rpc("has_role", { _user_id: context.userId, _role: "admin" });
    if (!isAdmin) throw new Error("Forbidden");
    const { supabaseAdmin } = await import("@/integrations/supabase/client.server");
    const { tg } = await import("./telegram.server");
    const { data: s } = await supabaseAdmin.from("telegram_settings").select("link_code, chat_id").eq("id", 1).single();
    const me = await tg("getMe", {});
    return { linked: !!s?.chat_id, link: `https://t.me/${me.username}?start=${s?.link_code}`, username: me.username as string };
  });

export const getArchiveBotLink = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .handler(async ({ context }) => {
    const { data: isAdmin } = await context.supabase.rpc("has_role", { _user_id: context.userId, _role: "admin" });
    if (!isAdmin) throw new Error("Forbidden");
    if (!process.env["TELEGRAM_ARCHIVE_BOT_TOKEN"]) return { configured: false as const };
    const { supabaseAdmin } = await import("@/integrations/supabase/client.server");
    const { atg, archiveWebhookSecret, archiveToken } = await import("./archive-bot.server");
    await atg("setWebhook", {
      url: "https://project--4bc44608-2a6b-406c-8ffd-75bc5f9fa3ec-dev.lovable.app/api/public/telegram/archive-webhook",
      secret_token: archiveWebhookSecret(archiveToken()),
      allowed_updates: ["message"],
    });
    const { data: s } = await supabaseAdmin.from("telegram_settings").select("archive_link_code, archive_chat_id").eq("id", 1).single();
    const me = await atg("getMe", {});
    return { configured: true as const, linked: !!s?.archive_chat_id, link: `https://t.me/${me.username}?start=${s?.archive_link_code}`, username: me.username as string };
  });
