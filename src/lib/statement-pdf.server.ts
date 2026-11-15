import { PDFDocument, rgb, StandardFonts, type PDFPage } from "pdf-lib";
import fontkit from "@pdf-lib/fontkit";
import shaper from "arabic-persian-reshaper";
import bidiFactory from "bidi-js";
import { reportFontBase64 } from "./report-font.server";

/** Simple Arabic A4 table PDF (used for party statements sent by the manager bot). */
const bidi = bidiFactory();
export async function generateTablePdf(title: string, subtitle: string, headers: string[], rows: string[][], footer: string) {
  const pdf = await PDFDocument.create();
  pdf.registerFontkit({ create: (bytes: Uint8Array) => {
    const parsed = fontkit.create(bytes);
    return new Proxy(parsed, { get(target, property) {
      if (property === "layout") return (text: string) => ({ glyphs: [...text].map((c) => target.glyphForCodePoint(c.codePointAt(0) ?? 32)) });
      const value = Reflect.get(target, property, target);
      return typeof value === "function" ? value.bind(target) : value;
    } });
  } });
  const font = await pdf.embedFont(Uint8Array.from(atob(reportFontBase64), (c) => c.charCodeAt(0)), { subset: true, features: { liga: false, rlig: false, calt: false, init: false, medi: false, fina: false } });
  const latin = await pdf.embedFont(StandardFonts.Helvetica);
  const gf = (c: string) => (/[\u0600-\u06ff\ufb50-\ufdff\ufe70-\ufeff]/.test(c) ? font : latin);
  const visual = (s: string) => {
    const clean = s.replace(/[\u0000-\u001f]/g, " ").replace(/[A-Za-z0-9][A-Za-z0-9×.,:\-]*/g, (r) => `\u2066${r}\u2069`);
    const shaped = shaper.ArabicShaper.convertArabic(clean);
    return bidi.getReorderedString(shaped, bidi.getEmbeddingLevels(shaped, "rtl")).replace(/[\u2066-\u2069]/g, "");
  };
  const cw = (c: string, size: number) => gf(c).widthOfTextAtSize(c, size);
  const width = (s: string, size: number) => [...visual(s)].reduce((a, c) => a + cw(c, size), 0);
  const fit = (s: string, max: number, size: number) => { let t = s; while (t.length > 1 && width(t, size) > max) t = t.slice(0, -1); return t; };
  const write = (p: PDFPage, s: string, right: number, y: number, size = 9) => {
    let x = right - width(s, size);
    for (const c of visual(s)) { p.drawText(c, { x, y, size, font: gf(c), color: rgb(.08, .09, .1) }); x += cw(c, size); }
  };
  const W = 595, H = 842, m = 28, usable = W - 2 * m;
  const colW = usable / headers.length;
  let page = pdf.addPage([W, H]); let y = 0;
  const header = () => {
    write(page, title, W - m, H - 36, 16); write(page, subtitle, W - m, H - 56, 10);
    page.drawLine({ start: { x: m, y: H - 64 }, end: { x: W - m, y: H - 64 }, thickness: 2, color: rgb(.9, .3, .02) });
    y = H - 84;
    page.drawRectangle({ x: m, y: y - 5, width: usable, height: 18, color: rgb(.93, .94, .95) });
    headers.forEach((h, i) => write(page, h, W - m - i * colW - 3, y, 9));
    y -= 20;
  };
  header();
  for (const r of rows) {
    if (y < 50) { page = pdf.addPage([W, H]); header(); }
    r.forEach((v, i) => write(page, fit(v || "-", colW - 6, 8), W - m - i * colW - 3, y, 8));
    page.drawLine({ start: { x: m, y: y - 5 }, end: { x: W - m, y: y - 5 }, thickness: .4, color: rgb(.78, .79, .8) });
    y -= 17;
  }
  if (y < 50) { page = pdf.addPage([W, H]); header(); }
  write(page, footer, W - m, y - 8, 11);
  pdf.setTitle(title); pdf.setAuthor("Masto Steel");
  return pdf.save();
}
