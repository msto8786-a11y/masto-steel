/** Fixed steel categories and the ordered dropdowns each one asks for. */
export type CatalogField = { key: string; label: string; options: string[]; numeric?: boolean };
export type CatalogCategory = { name: string; fields: CatalogField[]; join: "dims" | "dot" };

const len = (o = ["6", "12"]): CatalogField => ({ key: "len", label: "الطول (م)", options: o, numeric: true });
const thick = (o: string[]): CatalogField => ({ key: "t", label: "السماكة (مم)", options: o, numeric: true });
const heavy: CatalogField = { key: "weight", label: "الثقل", options: ["خفيف", "وسط", "ثقيل"] };

export const CATALOG: CatalogCategory[] = [
  { name: "رول حديد", join: "dims", fields: [
    { key: "type", label: "النوع", options: ["أسود", "مزيّت", "محجّر"] },
    thick(["1", "1.5", "2", "2.5", "3", "4", "5", "6"]),
    { key: "w", label: "العرض (مم)", options: ["1000", "1250", "1500"], numeric: true },
  ] },
  { name: "لوح حديد", join: "dims", fields: [
    { key: "type", label: "النوع", options: ["أسود", "محجّر", "مزيّت"] },
    thick(["1", "1.5", "2", "3", "4", "5", "6", "8", "10", "12"]),
    { key: "w", label: "العرض (سم)", options: ["100", "125", "150"], numeric: true },
    { key: "l", label: "الطول (سم)", options: ["200", "250", "300", "600"], numeric: true },
  ] },
  { name: "جسر H", join: "dot", fields: [
    { key: "size", label: "المقاس", options: ["H10", "H12", "H14", "H16", "H18", "H20", "H24", "H30", "H40", "H50"] },
    { key: "weight", label: "وزن القضيب (كغ)", options: [], numeric: true },
    len(),
  ] },
  { name: "جسر", join: "dot", fields: [
    { key: "size", label: "المقاس", options: ["8", "10", "12", "14", "16", "18", "20", "24", "30"] },
    heavy, len(),
  ] },
  { name: "مجاري", join: "dot", fields: [
    { key: "size", label: "المقاس", options: ["6", "8", "10", "12", "14", "16", "20", "25"] },
    heavy, len(),
  ] },
  { name: "زوايا", join: "dot", fields: [
    { key: "size", label: "المقاس (سم)", options: ["3×3", "4×4", "5×5", "6×6", "7×7", "8×8", "10×10"] },
    heavy, len(),
  ] },
  { name: "مبسط", join: "dot", fields: [
    { key: "w", label: "العرض (مم)", options: ["20", "25", "30", "40", "50", "60", "80", "100"], numeric: true },
    thick(["3", "4", "5", "6", "8", "10"]),
    len(),
  ] },
  { name: "بروفيل", join: "dot", fields: [
    { key: "type", label: "النوع", options: ["مربع", "مستطيل"] },
    { key: "size", label: "الأبعاد (مم)", options: ["20×20", "30×30", "40×40", "20×40", "40×80", "50×100"] },
    thick(["1", "1.2", "1.5", "2", "2.5", "3"]),
    len(),
  ] },
  { name: "بواري", join: "dot", fields: [
    { key: "type", label: "النوع", options: ["أسود", "مجلفن", "صناعي"] },
    { key: "d", label: "القطر", options: ['1/2"', '3/4"', '1"', '1.25"', '1.5"', '2"', '3"', '4"'] },
    thick(["1.5", "2", "2.5", "3", "4"]),
    len(),
  ] },
];

export const findCategory = (name: string) => CATALOG.find((c) => c.name === name);

/** Builds the stored spec. dims: "النوع · سماكة×عرض[×طول]" (rolling reads سماكة×عرض); dot: values joined with " · ". */
export function buildSpec(cat: CatalogCategory, values: Record<string, string>): string {
  if (cat.fields.some((f) => !values[f.key]?.trim())) return "";
  if (cat.join === "dims") {
    const dims = cat.fields.filter((f) => f.key !== "type").map((f) => values[f.key]!.trim()).join("×");
    return [values["type"]?.trim(), dims].filter(Boolean).join(" · ");
  }
  return cat.fields.map((f) => {
    const v = values[f.key]!.trim();
    if (f.key === "len") return `${v}م`;
    if (f.key === "t") return `${v}مم`;
    if (f.key === "weight" && f.numeric) return `${v}كغ`;
    return v;
  }).join(" · ");
}
