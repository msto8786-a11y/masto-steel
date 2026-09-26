import { createFileRoute } from "@tanstack/react-router";
import { timingSafeEqual } from "crypto";
import { archiveWebhookSecret, handleArchiveUpdate } from "@/lib/archive-bot.server";

export const Route = createFileRoute("/api/public/telegram/archive-webhook")({
  server: {
    handlers: {
      POST: async ({ request }) => {
        const token = process.env["TELEGRAM_ARCHIVE_BOT_TOKEN"];
        if (!token) return new Response("not configured", { status: 500 });
        const expected = Buffer.from(archiveWebhookSecret(token));
        const actual = Buffer.from(request.headers.get("X-Telegram-Bot-Api-Secret-Token") ?? "");
        if (actual.length !== expected.length || !timingSafeEqual(actual, expected)) {
          return new Response("Unauthorized", { status: 401 });
        }
        try {
          await handleArchiveUpdate(await request.json());
        } catch (e) {
          console.error("archive webhook error", e);
        }
        return Response.json({ ok: true });
      },
    },
  },
});
