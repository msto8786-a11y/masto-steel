/**
 * تفقيط أوزان الفواتير: يحوّل الوزن بالكيلوغرام إلى نص عربي مقروء.
 * مثال: 18222 → «فقط ثمانية عشر طناً و مئتان واثنان وعشرون كيلوغرام لا غير»
 */

const ONES = [
  "",
  "واحد",
  "اثنان",
  "ثلاثة",
  "أربعة",
  "خمسة",
  "ستة",
  "سبعة",
  "ثمانية",
  "تسعة",
  "عشرة",
  "أحد عشر",
  "اثنا عشر",
  "ثلاثة عشر",
  "أربعة عشر",
  "خمسة عشر",
  "ستة عشر",
  "سبعة عشر",
  "ثمانية عشر",
  "تسعة عشر",
];

const TENS = ["", "", "عشرون", "ثلاثون", "أربعون", "خمسون", "ستون", "سبعون", "ثمانون", "تسعون"];

const HUNDREDS = [
  "",
  "مئة",
  "مئتان",
  "ثلاثمئة",
  "أربعمئة",
  "خمسمئة",
  "ستمئة",
  "سبعمئة",
  "ثمانمئة",
  "تسعمئة",
];

function under1000(n: number): string {
  const hundreds = Math.floor(n / 100);
  const rest = n % 100;
  const parts: string[] = [];
  if (hundreds > 0) parts.push(HUNDREDS[hundreds] ?? "");
  if (rest > 0) {
    if (rest < 20) {
      parts.push(ONES[rest] ?? "");
    } else {
      const unit = rest % 10;
      const ten = TENS[Math.floor(rest / 10)] ?? "";
      parts.push(unit === 0 ? ten : `${ONES[unit] ?? ""} و${ten}`);
    }
  }
  return parts.join(" و");
}

/** كتابة عدد صحيح (0 – 999999) بالحروف العربية. */
export function integerToArabicWords(n: number): string {
  const value = Math.floor(Number(n));
  if (!Number.isFinite(value) || value <= 0) return "صفر";
  const thousands = Math.floor(value / 1000);
  const rest = value % 1000;
  const parts: string[] = [];
  if (thousands > 0) {
    if (thousands === 1) parts.push("ألف");
    else if (thousands === 2) parts.push("ألفان");
    else if (thousands < 11) parts.push(`${under1000(thousands)} آلاف`);
    else parts.push(`${integerToArabicWords(thousands)} ألف`);  }
  if (rest > 0) parts.push(under1000(rest));
  return parts.join(" و");
}

function tonPhrase(n: number): string {
  if (n === 1) return "طن واحد";
  if (n === 2) return "طِنان";
  if (n <= 10) return `${integerToArabicWords(n)} أطنان`;
  if (n < 100) return `${integerToArabicWords(n)} طناً`;
  return `${integerToArabicWords(n)} طن`;
}

function kilogramPhrase(n: number): string {
  if (n === 1) return "كيلوغرام واحد";
  if (n === 2) return "كيلوغرامان";
  if (n <= 10) return `${integerToArabicWords(n)} كيلوغرامات`;
  if (n < 100) return `${integerToArabicWords(n)} كيلوغراماً`;
  return `${integerToArabicWords(n)} كيلوغرام`;
}

/** نص الوزن الإجمالي للفاتورة: «فقط ... لا غير». يُقرَّب الكسور إلى أقرب كيلوغرام. */
export function weightToArabicWords(kg: number): string {
  const total = Math.max(0, Math.round(Number(kg) || 0));
  if (total === 0) return "فقط صفر كيلوغرام لا غير";
  const tons = Math.floor(total / 1000);
  const remainder = total % 1000;
  const parts: string[] = [];
  if (tons > 0) parts.push(tonPhrase(tons));
  if (remainder > 0) parts.push(kilogramPhrase(remainder));
  return `فقط ${parts.join(" و ")} لا غير`;
}
