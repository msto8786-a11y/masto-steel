import { PDFDocument } from "pdf-lib";

function riyadhDayStart(): Date {
  // start of the current day in Asia/Riyadh, as a UTC Date
  const parts = new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Riyadh",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).formatToParts(new Date());
  const y = parts.find((p) => p.type === "year")!.value;
  const m = parts.find((p) => p.type === "month")!.value;
  const d = parts.find((p) => p.type === "day")!.value;
  return new Date(Date.UTC(Number(y), Number(m) - 1, Number(d), -3, 0, 0)); // midnight Riyadh = 21:00 UTC prev day
}

export function riyadhTodayLabel(): string {
  return new Intl.DateTimeFormat("en-CA", { timeZone: "Asia/Riyadh" }).format(new Date());
}

async function sendDocument(chatId: number, pdfBytes: Uint8Array, filename: string, caption: string) {
  const token = process.env["TELEGRAM_ARCHIVE_BOT_TOKEN"];
  if (!token) throw new Error("TELEGRAM_ARCHIVE_BOT_TOKEN is not configured");
  const form = new FormData();
  form.append("chat_id", String(chatId));
  form.append("caption", caption);
  form.append("document", new Blob([pdfBytes as unknown as BlobPart], { type: "application/pdf" }), filename);
  const res = await fetch(`https://api.telegram.org/bot${token}/sendDocument`, { method: "POST", body: form });
  const json = (await res.json()) as { ok: boolean; description?: string };
  if (!res.ok || !json.ok) throw new Error(`Telegram sendDocument failed [${res.status}]: ${json.description}`);
}

export async function migrateDailyArchive(): Promise<{ sent: boolean; count: number; reason?: string }> {
  const { supabaseAdmin } = await import("@/integrations/supabase/client.server");
  const dayStart = riyadhDayStart();

  const { data: rows, error } = await supabaseAdmin
    .from("archives")
    .select("id, name, notes, image_base64, created_at")
    .gte("created_at", dayStart.toISOString())
    .order("created_at");
  if (error) throw error;
  if (!rows || rows.length === 0) return { sent: false, count: 0, reason: "empty" };

  const { data: settings } = await supabaseAdmin.from("telegram_settings").select("archive_chat_id").eq("id", 1).single();
  if (!settings?.archive_chat_id) return { sent: false, count: rows.length, reason: "not_linked" };

  const pdf = await PDFDocument.create();
  for (const row of rows) {
    const bytes = Uint8Array.from(atob(row.image_base64), (c) => c.charCodeAt(0));
    const img = await pdf.embedJpg(bytes);
    const maxW = 595; // A4 width in points
    const scale = maxW / img.width;
    const page = pdf.addPage([maxW, img.height * scale]);
    page.drawImage(img, { x: 0, y: 0, width: maxW, height: img.height * scale });
  }
  const pdfBytes = await pdf.save();

  const label = riyadhTodayLabel();
  await sendDocument(settings.archive_chat_id, pdfBytes, `Archive_${label}.pdf`, `📦 أرشيف يوم ${label} — ${rows.length} صورة`);

  const { error: delErr } = await supabaseAdmin.from("archives").delete().gte("created_at", dayStart.toISOString());
  if (delErr) throw delErr;
  return { sent: true, count: rows.length };
}
