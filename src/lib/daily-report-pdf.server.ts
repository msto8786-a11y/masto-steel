import { PDFDocument, rgb, StandardFonts, type PDFPage } from "pdf-lib";
import fontkit from "@pdf-lib/fontkit";
import shaper from "arabic-persian-reshaper";
import bidiFactory from "bidi-js";
import { reportFontBase64 } from "./report-font.server";
import { dailySections, type DailySnapshot } from "./daily-report";
import { isArabicPdfChar, safePdfChar, sanitizePdfText } from "./pdf-text";
import { formatArchiveNotesSummary, isStorageArchiveRef } from "./archive-meta";

const palette = { ink: rgb(.08,.09,.1), muted: rgb(.35,.36,.37), line: rgb(.78,.79,.8), band: rgb(.93,.94,.95), accent: rgb(.9,.3,.02) };
const bidi = bidiFactory();
export async function generateDailyPdf(snapshot: DailySnapshot) {
  const pdf = await PDFDocument.create();
  pdf.registerFontkit({ create: (bytes: Uint8Array) => {
    const parsed = fontkit.create(bytes);
    // The renderer already shapes each glyph; bypass fontkit's script planner in Workers.
    return new Proxy(parsed, { get(target, property) {
      if(property === "layout") return (text: string) => ({ glyphs: [...text].map((char) => target.glyphForCodePoint(char.codePointAt(0) ?? 32)) });
      const value = Reflect.get(target, property, target);
      return typeof value === "function" ? value.bind(target) : value;
    } });
  } });
  // Presentation forms are already shaped/reordered; avoid fontkit's RTL shaping a second time.
  const font = await pdf.embedFont(Uint8Array.from(atob(reportFontBase64), (c) => c.charCodeAt(0)), { subset: true, features: { liga: false, rlig: false, calt: false, init: false, medi: false, fina: false } });
  const latin = await pdf.embedFont(StandardFonts.Helvetica);
  const glyphFont = (char: string) => (isArabicPdfChar(char) ? font : latin);
  const visual = (s: string) => {
    const clean = sanitizePdfText(s)
      .replace(/[\r\n\t]+/g, " ")
      .replace(/[A-Za-z0-9][A-Za-z0-9xX.,:/+\-_@]*/g, (run) => `\u2066${run}\u2069`);
    if (!clean) return "";
    const shaped = shaper.ArabicShaper.convertArabic(clean);
    return bidi.getReorderedString(shaped, bidi.getEmbeddingLevels(shaped, "rtl")).replace(/[\u2066-\u2069]/g, "");
  };
  const glyphWidth = (char: string, size: number) => {
    const safe = safePdfChar(char);
    return safe ? glyphFont(safe).widthOfTextAtSize(safe, size) : 0;
  };
  const width = (s: string, size: number) => [...visual(s)].reduce((sum, c) => sum + glyphWidth(c, size), 0);
  // Drawing individual pre-shaped glyphs prevents fontkit from reversing the already reordered line.
  const write = (page: PDFPage, s: string, right: number, y: number, size = 10) => {
    const v = visual(s); let x = right - width(s, size);
    for (const char of v) {
      const safe = safePdfChar(char);
      if (!safe) continue;
      page.drawText(safe, { x, y, size, font: glyphFont(safe), color: palette.ink });
      x += glyphWidth(safe, size);
    }
  };
  const wrap = (s: string, max: number, size = 10) => {
    const cleaned = sanitizePdfText(s, "-");
    const lines: string[] = []; let line = "";
    for (const word of cleaned.split(/\s+/)) {
      if (width(word, size) > max) {
        if (line) { lines.push(line); line = ""; }
        let fragment = "";
        for (const char of word) { if (fragment && width(fragment + char, size) > max) { lines.push(fragment); fragment = ""; } fragment += char; }
        line = fragment;
      } else if (line && width(`${line} ${word}`, size) > max) { lines.push(line); line = word; }
      else line = line ? `${line} ${word}` : word;
    }
    lines.push(line || "-"); return lines;
  };
  const W = 842, H = 595, margin = 28, usable = W - margin * 2;
  let page: PDFPage = pdf.addPage([W,H]); let y = H - 80;
  const newPage = (title: string) => {
    page = pdf.addPage([W,H]);
    write(page, "مسطو ستيل — التقرير اليومي الشامل", W - margin, H - 28, 18);
    write(page, `${snapshot.day} | ${title}`, W - margin, H - 49, 12);
    page.drawLine({ start: { x: margin, y: H - 59 }, end: { x: W - margin, y: H - 59 }, thickness: 2, color: palette.accent });
    y = H - 78;
  };
  for (const section of dailySections(snapshot)) {
    newPage(section.title);
    const colW = usable / section.columns.length;
    const drawHeader = () => {
      page.drawRectangle({ x: margin, y: y - 27, width: usable, height: 27, color: palette.band });
      section.columns.forEach((c, i) => write(page, c, W - margin - i * colW - 5, y - 17, 9));
      y -= 27;
    };
    drawHeader();
    if (!section.rows.length) { write(page, "لا توجد سجلات في هذا القسم", W - margin - 8, y - 25, 12); continue; }
    for (const row of section.rows) {
      const cells = row.map((c) => wrap(c, colW - 12, 9));
      const lines = Math.max(...cells.map((c) => c.length));
      let offset = 0;
      while (offset < lines) {
        if (y < 70) { newPage(`${section.title} — تابع`); drawHeader(); }
        const visible = Math.min(lines - offset, Math.floor((y - 45) / 15) - 1);
        if (visible <= 0) { newPage(`${section.title} — تابع`); drawHeader(); continue; }
        const height = visible * 15 + 10;
        row.forEach((_, i) => {
          const right = W - margin - i * colW;
          page.drawRectangle({ x: right - colW, y: y - height, width: colW, height, borderColor: palette.line, borderWidth: .5 });
          cells[i]?.slice(offset, offset + visible).forEach((line, l) => write(page, line, right - 6, y - 15 - l * 15, 9));
        });
        y -= height; offset += visible;
      }
    }
  }
  for (const archive of snapshot.archives) {
    // Internal WebP archives live permanently in Storage and are already indexed in "فهرس الصور والمرفقات".
    if (!archive.image_base64 || isStorageArchiveRef(archive.image_base64)) continue;
    try {
      const bytes = Uint8Array.from(atob(archive.image_base64), (c) => c.charCodeAt(0));
      const image = bytes[0] === 0x89 ? await pdf.embedPng(bytes) : await pdf.embedJpg(bytes);
      newPage(`مرفق — ${archive.name || "صورة"}`);
      const scale = Math.min(usable / image.width, (H - 150) / image.height);
      page.drawImage(image, { x: (W - image.width * scale) / 2, y: 55, width: image.width * scale, height: image.height * scale });
      write(page, formatArchiveNotesSummary(archive.notes), W - margin, H - 78, 9);
    } catch {
      // Skip non-PNG/JPEG or malformed legacy payloads without failing the entire report.
    }
  }
  pdf.removePage(0);
  const pages = pdf.getPages();
  pages.forEach((p, i) => { write(p, `صفحة ${i + 1} / ${pages.length} | الأوزان بالكيلوغرام — الأسعار للطن | ${snapshot.day}`, W - margin, 18, 9); });
  pdf.setTitle(`Masto Steel Daily Report ${snapshot.day}`);
  pdf.setAuthor("Masto Steel");
  return { bytes: await pdf.save(), pageCount: pages.length };
}