const CHAR_REPLACEMENTS: Record<string, string> = {
  "\u00A0": " ",
  "\u202F": " ",
  "—": "-",
  "–": "-",
  "−": "-",
  "·": "|",
  "•": "-",
  "▪": "-",
  "…": "...",
  "✓": "OK",
  "✔": "OK",
  "✗": "X",
  "✕": "X",
  "×": "x",
  "″": '"',
  "′": "'",
  "“": '"',
  "”": '"',
  "‘": "'",
  "’": "'",
  "←": "<-",
  "→": "->",
};

/**
 * Cleans arbitrary text before PDF generation (pdf-lib / Helvetica WinAnsi + subset Arabic font):
 * - Strips hidden control, BiDi, zero-width, soft-hyphen, and emoji/surrogate characters that render as tofu boxes (☒/□).
 * - Normalizes Arabic-Indic and Persian digits to standard 0-9.
 * - Replaces non-WinAnsi symbols (em-dash, bullets, checkmarks, curly quotes, etc.) with safe ASCII equivalents.
 */
export function sanitizePdfText(input: string | null | undefined, fallback = ""): string {
  if (!input) return fallback;
  let out = String(input);

  out = out
    .replace(/[٠-٩]/g, (d) => String(d.charCodeAt(0) - 0x0660))
    .replace(/[۰-۹]/g, (d) => String(d.charCodeAt(0) - 0x06f0));

  for (const [from, to] of Object.entries(CHAR_REPLACEMENTS)) {
    if (out.includes(from)) out = out.replaceAll(from, to);
  }

  // Strip control chars, BiDi marks, zero-width chars, BOM, soft hyphen, and UTF-16 surrogates (emojis)
  out = out.replace(
    /[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060-\u206F\uFEFF\u00AD\uD800-\uDFFF]/g,
    "",
  );

  // Keep only printable ASCII, whitespace, and Arabic Unicode ranges
  out = out.replace(
    /[^\n\r\t\u0020-\u007E\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]/g,
    "",
  );

  const trimmed = out.trim();
  return trimmed || fallback;
}

export function isArabicPdfChar(char: string): boolean {
  return /[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]/.test(char);
}

/**
 * Ensures any non-Arabic glyph routed to StandardFonts.Helvetica is strictly printable ASCII
 * so pdf-lib never throws a WinAnsi encoding error or draws a missing-glyph box.
 */
export function safePdfChar(char: string): string {
  if (!char) return "";
  if (isArabicPdfChar(char)) return char;
  const code = char.charCodeAt(0);
  if (code >= 0x20 && code <= 0x7e) return char;
  return " ";
}
