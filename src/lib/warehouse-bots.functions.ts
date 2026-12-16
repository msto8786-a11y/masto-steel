import { createServerFn } from "@tanstack/react-start";
import { z } from "zod";
import { requireSupabaseAuth } from "@/integrations/supabase/auth-middleware";
import { parseBotToken, parseChatId, webhookUrl } from "./warehouse-bots";

async function assertAdmin(ctx: { supabase: any; userId: string }) {
  const { data } = await ctx.supabase.rpc("has_role", { _user_id: ctx.userId, _role: "admin" });
  if (!data) throw new Error("Forbidden");
}
const kind = z.enum(["invoice", "archive"]);

/** Tokens never leave the server: the admin screen only learns whether one is saved. */
export const listWarehouseBots = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .inputValidator((d) => z.object({ warehouseId: z.string().uuid() }).parse(d))
  .handler(async ({ data, context }) => {
    await assertAdmin(context);
    const { supabaseAdmin } = await import("@/integrations/supabase/client.server");
    const { data: rows, error } = await supabaseAdmin.from("warehouse_bots").select("id, kind, bot_username, chat_id, receives_replies").eq("warehouse_id", data.warehouseId);
    if (error) throw new Error("تعذر قراءة إعدادات البوتات");
    return (rows ?? []).map((r) => ({ id: r.id, kind: r.kind as "invoice" | "archive", username: r.bot_username, chatId: r.chat_id == null ? "" : String(r.chat_id), receivesReplies: r.receives_replies }));
  });

export const saveWarehouseBot = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .inputValidator((d) => z.object({ warehouseId: z.string().uuid(), kind, token: z.string().max(200), chatId: z.string().max(40) }).parse(d))
  .handler(async ({ data, context }) => {
    await assertAdmin(context);
    const { supabaseAdmin: db } = await import("@/integrations/supabase/client.server");
    const { botCall, publicBase, warehouseBot, warehouseBotSecret } = await import("./warehouse-bots.server");
    const existing = await warehouseBot(data.warehouseId, data.kind);
    const token = data.token.trim() ? parseBotToken(data.token) : existing?.token ?? null;
    if (!token) return { ok: false as const, error: data.token.trim() ? "رمز البوت غير صحيح. انسخه كما هو من BotFather." : "أدخل رمز البوت." };
    const chatId = data.chatId.trim() ? parseChatId(data.chatId) : null;
    if (data.chatId.trim() && chatId == null) return { ok: false as const, error: "معرّف المحادثة يجب أن يكون رقماً فقط." };
    let username = "";
    try { username = String((await botCall(token, "getMe", {})).username ?? ""); }
    catch { return { ok: false as const, error: "تيليجرام رفض رمز البوت. تأكد منه ثم أعد المحاولة." }; }
    const { data: clash } = await db.from("warehouse_bots").select("id").eq("bot_token", token).neq("warehouse_id", data.warehouseId).limit(1);
    const { data: clashSame } = await db.from("warehouse_bots").select("id").eq("bot_token", token).eq("warehouse_id", data.warehouseId).neq("kind", data.kind).limit(1);
    if (clash?.length || clashSame?.length) return { ok: false as const, error: "هذا البوت مستخدم في مكان آخر. أنشئ بوتاً مستقلاً لكل غرض ولكل مستودع." };
    const { data: saved, error } = await db.from("warehouse_bots")
      .upsert({ warehouse_id: data.warehouseId, kind: data.kind, bot_token: token, bot_username: username, chat_id: chatId, updated_at: new Date().toISOString() }, { onConflict: "warehouse_id,kind" })
      .select("id").single();
    if (error || !saved) return { ok: false as const, error: "تعذر حفظ البوت." };
    // Replies (pricing, chat-id lookup) reach us only over https; sending works without it.
    let receivesReplies = false;
    const url = webhookUrl(publicBase(), saved.id);
    if (url) {
      try {
        await botCall(token, "setWebhook", { url, secret_token: warehouseBotSecret(token), allowed_updates: ["message", "callback_query"] });
        receivesReplies = true;
      } catch { receivesReplies = false; }
    }
    await db.from("warehouse_bots").update({ receives_replies: receivesReplies }).eq("id", saved.id);
    return { ok: true as const, username, receivesReplies, hasChat: chatId != null };
  });

export const testWarehouseBot = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .inputValidator((d) => z.object({ warehouseId: z.string().uuid(), kind }).parse(d))
  .handler(async ({ data, context }) => {
    await assertAdmin(context);
    const { supabaseAdmin: db } = await import("@/integrations/supabase/client.server");
    const { botCall, warehouseBot } = await import("./warehouse-bots.server");
    const bot = await warehouseBot(data.warehouseId, data.kind);
    if (!bot) return { ok: false as const, error: "احفظ البوت أولاً." };
    if (bot.chatId == null) return { ok: false as const, error: "أدخل معرّف المحادثة واحفظ أولاً." };
    const { data: wh } = await db.from("warehouses").select("name").eq("id", data.warehouseId).maybeSingle();
    try {
      await botCall(bot.token, "sendMessage", { chat_id: bot.chatId, text: `✅ رسالة اختبار من مسطو ستيل — ${wh?.name ?? "المستودع"}\n${data.kind === "invoice" ? "ستصل فواتير هذا المستودع إلى هنا للتسعير." : "سيصل الأرشيف اليومي لهذا المستودع إلى هنا."}` });
      return { ok: true as const };
    } catch {
      return { ok: false as const, error: "لم تصل الرسالة. تأكد من معرّف المحادثة، وأن صاحبها ضغط Start في البوت أو أن البوت مضاف للمجموعة." };
    }
  });

export const deleteWarehouseBot = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .inputValidator((d) => z.object({ warehouseId: z.string().uuid(), kind }).parse(d))
  .handler(async ({ data, context }) => {
    await assertAdmin(context);
    const { supabaseAdmin: db } = await import("@/integrations/supabase/client.server");
    const { botCall, warehouseBot } = await import("./warehouse-bots.server");
    const bot = await warehouseBot(data.warehouseId, data.kind);
    if (!bot) return { ok: true as const };
    try { await botCall(bot.token, "deleteWebhook", {}); } catch { /* the bot may already be revoked */ }
    const { error } = await db.from("warehouse_bots").delete().eq("id", bot.id);
    return error ? { ok: false as const, error: "تعذر الحذف." } : { ok: true as const };
  });
