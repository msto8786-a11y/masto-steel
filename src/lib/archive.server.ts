import { PDFDocument } from "pdf-lib";
import { isStorageArchiveRef } from "./archive-meta";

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

export async function sendArchiveDocument(chatId: number, pdfBytes: Uint8Array, filename: string, caption: string, botToken?: string) {
  const token = botToken ?? process.env["ARCHIVE_BOT_TOKEN"];
  if (!token) throw new Error("ARCHIVE_BOT_TOKEN is not configured");
  const form = new FormData();
  form.append("chat_id", String(chatId));
  form.append("caption", caption);
  form.append("document", new Blob([pdfBytes as unknown as BlobPart], { type: "application/pdf" }), filename);
  const res = await fetch(`https://api.telegram.org/bot${token}/sendDocument`, { method: "POST", body: form });
  const json = (await res.json()) as { ok: boolean; description?: string; result?: { message_id: number } };
  if (!res.ok || !json.ok) throw new Error(`Telegram sendDocument failed [${res.status}]: ${json.description}`);
  if (!json.result) throw new Error("لم يؤكد بوت الأرشيف استلام الملف");
  return json.result;
}

export async function migrateDailyArchive(warehouseId?: string | null): Promise<{ sent: boolean; count: number; reason?: string }> {
  const { supabaseAdmin } = await import("@/integrations/supabase/client.server");
  const dayStart = riyadhDayStart();

  const { data: rowsRaw, error } = await supabaseAdmin
    .from("archives")
    .select("id, name, notes, image_base64, created_at, warehouse_id")
    .gte("created_at", dayStart.toISOString())
    .order("created_at");
  const legacyOnly = (rowsRaw ?? []).filter((r) => !isStorageArchiveRef(r.image_base64));
  const all = warehouseId ? legacyOnly.filter((r) => r.warehouse_id === warehouseId) : legacyOnly;
  if (error) throw error;
  if (all.length === 0) return { sent: false, count: 0, reason: "empty" };
  const rows = all;

  const { data: settings } = await supabaseAdmin.from("telegram_settings").select("archive_chat_id").eq("id", 1).single();
  if (!settings?.archive_chat_id) return { sent: false, count: rows.length, reason: "not_linked" };

  const { data: whs } = await supabaseAdmin.from("warehouses").select("id, name");
  const whName = (id: string | null) => whs?.find((w) => w.id === id)?.name ?? "بدون مستودع";
  const groups = new Map<string | null, typeof rows>();
  for (const r of rows) groups.set(r.warehouse_id, [...(groups.get(r.warehouse_id) ?? []), r]);
  const label = riyadhTodayLabel();
  for (const [wid, list] of groups) {
    const pdf = await PDFDocument.create();
    for (const row of list) {
      const bytes = Uint8Array.from(atob(row.image_base64), (c) => c.charCodeAt(0));
      const img = await pdf.embedJpg(bytes);
      const maxW = 595;
      const scale = maxW / img.width;
      const page = pdf.addPage([maxW, img.height * scale]);
      page.drawImage(img, { x: 0, y: 0, width: maxW, height: img.height * scale });
    }
    const pdfBytes = await pdf.save();
    await sendArchiveDocument(settings.archive_chat_id, pdfBytes, `Archive_${label}.pdf`, `📦 أرشيف ${whName(wid)} — يوم ${label} — ${list.length} صورة`);
    const { error: delErr } = await supabaseAdmin.from("archives").delete().in("id", list.map((r) => r.id));
    if (delErr) throw delErr;
  }
  return { sent: true, count: rows.length };
}
