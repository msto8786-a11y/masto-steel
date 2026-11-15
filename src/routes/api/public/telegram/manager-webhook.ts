import { createFileRoute } from "@tanstack/react-router";
import { timingSafeEqual } from "crypto";
import { handleManagerUpdate, managerWebhookSecret } from "@/lib/manager-bot.server";

export const Route = createFileRoute("/api/public/telegram/manager-webhook")({
  server: {
    handlers: {
      POST: async ({ request }) => {
        const token = process.env["MANAGER_BOT_TOKEN"];
        if (!token) return new Response("not configured", { status: 500 });
        const expected = Buffer.from(managerWebhookSecret(token));
        const actual = Buffer.from(request.headers.get("X-Telegram-Bot-Api-Secret-Token") ?? "");
        if (actual.length !== expected.length || !timingSafeEqual(actual, expected)) return new Response("Unauthorized", { status: 401 });
        try {
          await handleManagerUpdate(await request.json());
        } catch (e) {
          console.error("manager bot error", e);
        }
        return Response.json({ ok: true });
      },
    },
  },
});
