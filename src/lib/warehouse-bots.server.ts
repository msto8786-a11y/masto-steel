import { createHash } from "crypto";
import { getRequestHeader } from "@tanstack/react-start/server";
import type { BotKind } from "./warehouse-bots";

export type WarehouseBot = { id: string; warehouseId: string; kind: BotKind; token: string; chatId: number | null };

export function warehouseBotSecret(token: string) {
  return createHash("sha256").update(`warehouse-bot:${token}`).digest("base64url");
}

export async function botCall(token: string, method: string, body: Record<string, unknown>) {
  const res = await fetch(`https://api.telegram.org/bot${token}/${method}`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body),
  });
  const json = (await res.json()) as { ok: boolean; result?: any; description?: string };
  if (!res.ok || !json.ok) {
    console.error(`Telegram ${method} failed [${res.status}]: ${json.description}`);
    throw new Error(`Telegram ${method} failed [${res.status}]: ${json.description}`);
  }
  return json.result;
}

type Row = { id: string; warehouse_id: string; kind: string; bot_token: string; chat_id: number | null };
const toBot = (row: Row): WarehouseBot => ({ id: row.id, warehouseId: row.warehouse_id, kind: row.kind as BotKind, token: row.bot_token, chatId: row.chat_id });

/** The warehouse's own bot for this purpose, or null so callers fall back to the shared bot. */
export async function warehouseBot(warehouseId: string | null | undefined, kind: BotKind): Promise<WarehouseBot | null> {
  if (!warehouseId) return null;
  const { supabaseAdmin } = await import("@/integrations/supabase/client.server");
  const { data } = await supabaseAdmin.from("warehouse_bots").select("id, warehouse_id, kind, bot_token, chat_id").eq("warehouse_id", warehouseId).eq("kind", kind).maybeSingle();
  return data ? toBot(data) : null;
}

export async function warehouseBotById(id: string): Promise<WarehouseBot | null> {
  const { supabaseAdmin } = await import("@/integrations/supabase/client.server");
  const { data } = await supabaseAdmin.from("warehouse_bots").select("id, warehouse_id, kind, bot_token, chat_id").eq("id", id).maybeSingle();
  return data ? toBot(data) : null;
}

/** Public address of this deployment, so each bot can deliver replies back to it. */
export function publicBase(): string | null {
  const fixed = process.env["PUBLIC_APP_URL"];
  if (fixed) return fixed;
  const host = getRequestHeader("x-forwarded-host") ?? getRequestHeader("host");
  if (!host) return null;
  const proto = (getRequestHeader("x-forwarded-proto") ?? "https").split(",")[0]!.trim();
  // The sign-in protected preview address cannot receive outside calls; use its public twin.
  const preview = /^id-preview--([0-9a-f-]+)\.(.+)$/.exec(host);
  return preview ? `https://project--${preview[1]}-dev.${preview[2]}` : `${proto}://${host}`;
}
