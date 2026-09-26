import { createHash } from "crypto";

export function archiveToken() {
  const t = process.env["TELEGRAM_ARCHIVE_BOT_TOKEN"];
  if (!t) throw new Error("TELEGRAM_ARCHIVE_BOT_TOKEN is not configured");
  return t;
}

export function archiveWebhookSecret(token: string) {
  return createHash("sha256").update(`archive-webhook:${token}`).digest("base64url");
}

export async function atg(method: string, body: Record<string, unknown>) {
  const res = await fetch(`https://api.telegram.org/bot${archiveToken()}/${method}`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body),
  });
  const json = (await res.json()) as { ok: boolean; result?: any; description?: string };
  if (!res.ok || !json.ok) throw new Error(`Archive bot ${method} failed [${res.status}]: ${json.description}`);
  return json.result;
}

export async function handleArchiveUpdate(update: any) {
  const { supabaseAdmin: db } = await import("@/integrations/supabase/client.server");
  const msg = update.message;
  if (!msg?.text || !msg.chat?.id) return;
  const text = String(msg.text).trim();
  const { data: s } = await db.from("telegram_settings").select("archive_link_code").eq("id", 1).single();
  if (text.startsWith("/start")) {
    const code = text.split(/\s+/)[1];
    if (code && code === s?.archive_link_code) {
      await db.from("telegram_settings").update({ archive_chat_id: msg.chat.id }).eq("id", 1);
      await atg("sendMessage", { chat_id: msg.chat.id, text: "✅ تم ربط بوت الأرشفة. سيصلك ملف PDF للأرشيف اليومي هنا." });
    } else {
      await atg("sendMessage", { chat_id: msg.chat.id, text: "بوت أرشفة ماستو ستيل. استخدم رابط الربط من واجهة الإدارة." });
    }
  }
}
