import { createFileRoute } from "@tanstack/react-router";
import { timingSafeEqual } from "crypto";

export const Route = createFileRoute("/api/public/telegram/bot/$botId")({
  server: {
    handlers: {
      POST: async ({ request, params }) => {
        if (!/^[0-9a-f-]{36}$/.test(params.botId)) return new Response("Unauthorized", { status: 401 });
        const { warehouseBotById, warehouseBotSecret, botCall } = await import("@/lib/warehouse-bots.server");
        const bot = await warehouseBotById(params.botId);
        if (!bot) return new Response("Unauthorized", { status: 401 });
        const expected = Buffer.from(warehouseBotSecret(bot.token));
        const actual = Buffer.from(request.headers.get("X-Telegram-Bot-Api-Secret-Token") ?? "");
        if (actual.length !== expected.length || !timingSafeEqual(actual, expected)) return new Response("Unauthorized", { status: 401 });
        try {
          const update = await request.json();
          if (bot.kind === "invoice") {
            const { handleUpdate } = await import("@/lib/telegram.server");
            await handleUpdate(update, bot);
          } else if (String(update?.message?.text ?? "").trim().startsWith("/start") && update.message.chat?.id) {
            await botCall(bot.token, "sendMessage", { chat_id: update.message.chat.id, text: `بوت أرشيف مسطو ستيل.\nمعرّف هذه المحادثة: ${update.message.chat.id}\nانسخه إلى واجهة الإدارة.` });
          }
        } catch (e) {
          console.error("warehouse bot webhook error", e);
        }
        return Response.json({ ok: true });
      },
    },
  },
});
