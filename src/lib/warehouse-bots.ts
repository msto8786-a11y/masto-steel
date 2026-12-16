/** Pure input rules for per-warehouse Telegram bots; shared by the admin form and the server. */
export type BotKind = "invoice" | "archive";
export const BOT_KINDS: BotKind[] = ["invoice", "archive"];
export const BOT_LABELS: Record<BotKind, string> = { invoice: "بوت الفواتير والتسعير", archive: "بوت الأرشيف اليومي" };

const digits = (value: string) => value.replace(/[٠-٩]/g, (d) => String("٠١٢٣٤٥٦٧٨٩".indexOf(d)));

/** BotFather tokens look like 123456789:AAH... ; returns the trimmed token or null. */
export function parseBotToken(value: string): string | null {
  const token = value.trim();
  return /^\d{6,12}:[A-Za-z0-9_-]{30,}$/.test(token) ? token : null;
}

/** Chat IDs are whole numbers; groups and channels are negative. Returns null when invalid. */
export function parseChatId(value: string): number | null {
  const text = digits(value.trim());
  if (!/^-?\d{4,16}$/.test(text)) return null;
  const id = Number(text);
  return Number.isSafeInteger(id) && id !== 0 ? id : null;
}

/** Telegram only delivers replies to an https address. */
export function webhookUrl(base: string | null, botId: string): string | null {
  if (!base || !base.startsWith("https://")) return null;
  return `${base.replace(/\/+$/, "")}/api/public/telegram/bot/${botId}`;
}
