import { createHash } from "crypto";
import { botCall, warehouseBot, type WarehouseBot } from "./warehouse-bots.server";

export function webhookSecret(token: string) {
  return createHash("sha256").update(`telegram-webhook:${token}`).digest("base64url");
}

const sharedTg = (method: string, body: Record<string, unknown>) => tg(method, body);

export async function tg(method: string, body: Record<string, unknown>) {
  const token = process.env["INVOICE_BOT_TOKEN"];
  if (!token) throw new Error("INVOICE_BOT_TOKEN is not configured");
  return botCall(token, method, body);
}

async function admin() {
  const { supabaseAdmin } = await import("@/integrations/supabase/client.server");
  return supabaseAdmin;
}

export async function sendInvoiceForPricing(invoiceId: string) {
  const db = await admin();
  const { data: inv } = await db
    .from("invoices")
    .select("id, invoice_number, customer_name, driver_name, vehicle_number, total, created_at, telegram_message_id, warehouse_id")
    .eq("id", invoiceId)
    .single();
  if (!inv) return { sent: false, reason: "not_found" };
  // A warehouse with its own invoice bot never falls back to the shared one, so branches stay separate.
  const own = await warehouseBot(inv.warehouse_id, "invoice");
  let chatId: number | null;
  let send = tg;
  if (own) {
    chatId = own.chatId;
    send = (method, body) => botCall(own.token, method, body);
  } else {
    const { data: settings } = await db.from("telegram_settings").select("chat_id").eq("id", 1).single();
    chatId = settings?.chat_id ?? null;
  }
  if (!chatId) return { sent: false, reason: "not_linked" };
  if(inv.telegram_message_id) return {sent:true};
  const { data: items } = await db
    .from("invoice_items")
    .select("material, material_spec, weight, quantity")
    .eq("invoice_id", invoiceId)
    .order("created_at");
  const lines = (items ?? []).map(
    (it, i) =>
      `${i + 1}) ${it.material}${it.material_spec ? " · " + it.material_spec : ""} — ${it.weight ?? "—"} كغ${
        it.quantity ? " · العدد " + it.quantity : ""
      }`,
  );
  const text =
    `🧾 فاتورة جديدة ${inv.invoice_number}\n` +
    `العميل: ${inv.customer_name}\n` +
    (inv.driver_name ? `السائق: ${inv.driver_name}\n` : "") +
    (inv.vehicle_number ? `المركبة: ${inv.vehicle_number}\n` : "") +
    `الوزن الإجمالي: ${inv.total} كغ\n\n` +
    lines.join("\n") +
    `\n\n✍️ للتسعير: ردّ على هذه الرسالة بسعر الطن لكل بند، كل سعر في سطر بنفس الترتيب (${lines.length} أسعار).`;
  const msg = await send("sendMessage", { chat_id: chatId, text });
  await db.from("invoices").update({ telegram_message_id: msg.message_id }).eq("id", invoiceId);
  return { sent: true };
}

/** `bot` is set when the update came through a warehouse's own invoice bot; otherwise the shared bot. */
export async function handleUpdate(update: any, bot?: WarehouseBot) {
  const db = await admin();
  const { data: shared } = bot ? { data: null } : await db.from("telegram_settings").select("chat_id, link_code").eq("id", 1).single();
  if (!bot && !shared) return;
  const settings = { chat_id: bot ? bot.chatId : shared!.chat_id, link_code: shared?.link_code ?? null };
  const tg = (method: string, body: Record<string, unknown>) => (bot ? botCall(bot.token, method, body) : sharedTg(method, body));
  // Message numbers repeat across bots, so each bot may only touch its own warehouse's invoices.
  const mine = async (warehouseId: string | null) => (bot ? warehouseId === bot.warehouseId : !(await warehouseBot(warehouseId, "invoice")));

  const message = update.message;
  if (message?.text && message.chat?.id) {
    const chatId = message.chat.id as number;
    const text = String(message.text).trim();

    if (text.startsWith("/start") && bot) {
      await tg("sendMessage", { chat_id: chatId, text: `بوت فواتير مسطو ستيل.\nمعرّف هذه المحادثة: ${chatId}\nانسخه إلى واجهة الإدارة.` });
      return;
    }
    if (text.startsWith("/start")) {
      const code = text.split(/\s+/)[1];
      if (code && code === settings.link_code) {
        await db.from("telegram_settings").update({ chat_id: chatId, updated_at: new Date().toISOString() }).eq("id", 1);
        await tg("sendMessage", { chat_id: chatId, text: "✅ تم ربط البوت بحساب الإدارة. ستصلك الفواتير الجديدة هنا للتسعير." });
      } else {
        await tg("sendMessage", { chat_id: chatId, text: "بوت مسطو ستيل. استخدم رابط الربط من واجهة الإدارة." });
      }
      return;
    }

    if (chatId !== settings.chat_id) return;
    const replyId = message.reply_to_message?.message_id;
    if (!replyId) {
      await tg("sendMessage", { chat_id: chatId, text: "للتسعير، ردّ (Reply) على رسالة الفاتورة نفسها." });
      return;
    }
    const { data: inv } = await db
      .from("invoices")
      .select("id, invoice_number, priced, warehouse_id")
      .eq("telegram_message_id", replyId)
      .order("created_at", { ascending: false })
      .limit(20)
      .then(async (r) => {
        for (const row of r.data ?? []) if (await mine(row.warehouse_id)) return { data: row };
        return { data: null };
      });
    if (!inv) return;
    if (inv.priced) {
      await tg("sendMessage", { chat_id: chatId, text: `الفاتورة ${inv.invoice_number} أُرسلت للمحاسب مسبقاً.` });
      return;
    }
    const { data: items } = await db
      .from("invoice_items")
      .select("id, material, material_spec, weight, quantity")
      .eq("invoice_id", inv.id)
      .order("created_at");
    const prices = text
      .split(/[\n,،]+/)
      .map((s) => s.trim().replace(/[٠-٩]/g, (d) => String("٠١٢٣٤٥٦٧٨٩".indexOf(d))))
      .filter(Boolean)
      .map(Number);
    if (!items || prices.length !== items.length || prices.some((p) => !Number.isFinite(p) || p < 0)) {
      await tg("sendMessage", {
        chat_id: chatId,
        reply_to_message_id: message.message_id,
        text: `❌ عدد الأسعار غير صحيح. المطلوب ${items?.length ?? 0} سعر، كل سعر في سطر.`,
      });
      return;
    }
    let total = 0;
    const summary: string[] = [];
    for (let i = 0; i < items.length; i++) {
      const it = items[i]!;
      const price = prices[i]!;
      const base = Number(it.weight ?? it.quantity ?? 0);
      const tons = it.weight != null ? Number(it.weight) / 1000 : base;
      const lineTotal = Math.round(tons * price * 100) / 100;
      total += lineTotal;
      await db.from("invoice_items").update({ unit_price: price, line_total: lineTotal }).eq("id", it.id);
      summary.push(`${i + 1}) ${it.material} — ${it.weight != null ? tons + " طن" : base} × ${price}/طن = ${lineTotal}`);
    }
    await db.from("invoices").update({ priced_total: total }).eq("id", inv.id);
    await tg("sendMessage", {
      chat_id: chatId,
      text: `💰 تسعير ${inv.invoice_number}\n${summary.join("\n")}\n\nالإجمالي: ${total}\n\nيمكنك إعادة الرد بأسعار جديدة للتعديل، أو اضغط إرسال.`,
      reply_markup: { inline_keyboard: [[{ text: "📤 إرسال للمحاسب", callback_data: `send:${inv.id}` }]] },
    });
    return;
  }

  const cb = update.callback_query;
  if (cb?.data && cb.message?.chat?.id === settings.chat_id) {
    const [action, id] = String(cb.data).split(":");
    if (action === "send" && id) {
      const { data: target } = await db.from("invoices").select("warehouse_id").eq("id", id).maybeSingle();
      if (!target || !(await mine(target.warehouse_id))) return;
      const { data: inv } = await db
        .from("invoices")
        .update({ priced: true, priced_at: new Date().toISOString() })
        .eq("id", id)
        .eq("priced", false)
        .select("invoice_number")
        .maybeSingle();
      await tg("answerCallbackQuery", { callback_query_id: cb.id, text: inv ? "أُرسلت للمحاسب" : "أُرسلت مسبقاً" });
      if (inv) {
        await tg("editMessageReplyMarkup", {
          chat_id: cb.message.chat.id,
          message_id: cb.message.message_id,
          reply_markup: { inline_keyboard: [] },
        });
        await tg("sendMessage", { chat_id: cb.message.chat.id, text: `✅ الفاتورة ${inv.invoice_number} وصلت لواجهة المحاسب.` });
      }
    }
  }
}
