/** Fixed steel categories and the ordered dropdowns each one asks for. */
export type CatalogField = { key: string; label: string; options: string[]; numeric?: boolean };
export type CatalogCategory = { name: string; fields: CatalogField[]; join: "dims" | "dot" };

const len = (o = ["6", "12"]): CatalogField => ({ key: "len", label: "الطول (م)", options: o, numeric: true });
const thick = (o: string[]): CatalogField => ({ key: "t", label: "السماكة (مم)", options: o, numeric: true });
const barWeight: CatalogField = { key: "weight", label: "وزن القضيب (كغ)", options: [], numeric: true };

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
    barWeight,
    len(),
  ] },
  { name: "جسر", join: "dot", fields: [
    { key: "size", label: "المقاس", options: ["8", "10", "12", "14", "16", "18", "20", "24", "30"] },
    barWeight, len(),
  ] },
  { name: "مجاري", join: "dot", fields: [
    { key: "size", label: "المقاس", options: ["6", "8", "10", "12", "14", "16", "20", "25"] },
    barWeight, len(),
  ] },
  { name: "زوايا", join: "dot", fields: [
    { key: "size", label: "المقاس (سم)", options: ["3×3", "4×4", "5×5", "6×6", "7×7", "8×8", "10×10"] },
    barWeight, len(),
  ] },
  { name: "مبسط", join: "dot", fields: [
    { key: "w", label: "العرض (مم)", options: ["20", "25", "30", "40", "50", "60", "80", "100"], numeric: true },
    thick(["3", "4", "5", "6", "8", "10"]),
    len(),
  ] },
  { name: "بروفيل", join: "dot", fields: [
    { key: "type", label: "النوع", options: ["مربع", "مستطيل"] },
    { key: "size", label: "الأبعاد (مم)", options: ["20×20", "30×30", "40×40", "20×40", "40×80", "50×100"] },
    len(),
    barWeight,
  ] },
  { name: "بواري", join: "dot", fields: [
    { key: "type", label: "النوع", options: ["أسود", "مجلفن", "صناعي"] },
    { key: "d", label: "القطر", options: ['1/2"', '3/4"', '1"', '1.25"', '1.5"', '2"', '3"', '4"'] },
    len(),
    barWeight,
  ] },
];

export const findCategory = (name: string) => CATALOG.find((c) => c.name === name);

/** Names are part of the stored "catalog|<category>|<field>=<value>" tag, so they cannot hold its separators. */
export const cleanCategoryName = (value: string) => value.replace(/[|=]/g, " ").replace(/\s+/g, " ").trim();

/** A type added by a keeper: one free specification, saved like any other catalog value. */
export const customCategory = (name: string): CatalogCategory => ({ name, join: "dot", fields: [{ key: "spec", label: "المواصفة", options: [] }] });

/** Fixed categories first, then added types that do not repeat a fixed name. */
export function categoryNames(added: string[]): string[] {
  const fixed = CATALOG.map((c) => c.name);
  const extra = [...new Set(added.map(cleanCategoryName))].filter((n) => n && !fixed.includes(n));
  return [...fixed, ...extra];
}

/** Classifies legacy names for display only; never rewrites the movement ledger. */
export function inventoryCategory(row: { material: string; stock_class: string }): string {
  if (row.stock_class === "scrap") return "هالك";
  if (row.stock_class === "sheets") return "لوح حديد";
  const name = row.material.trim();
  if (findCategory(name)) return name;
  if (/رول|روله|لفة|coil/i.test(name)) return "رول حديد";
  if (/لوح|ألواح|الواح|plate|sheet/i.test(name)) return "لوح حديد";
  if (/جسر\s*[hH]|[hH][ -]?\d|h.?beam/i.test(name)) return "جسر H";
  if (/جسر|جسور/.test(name)) return "جسر";
  if (/مجاري|مجراية|مجرى/.test(name)) return "مجاري";
  if (/زاوية|زوايا/.test(name)) return "زوايا";
  if (/مبسط/.test(name)) return "مبسط";
  if (/بروفيل|profile|(?:أنبوب|انبوب|أنابيب|انابيب)\s*(?:مربع|مستطيل)/i.test(name)) return "بروفيل";
  if (/بواري|بوري|أنبوب|انبوب|أنابيب|انابيب|pipe|tube/i.test(name)) return "بواري";
  return "مواد أخرى";
}

export function validCatalogValue(category: string, field: CatalogField, value: string, values: Record<string, string>): boolean {
  if (field.numeric) return Number.isFinite(Number(value)) && Number(value) > 0;
  if (category !== "بروفيل" || field.key !== "size") return Boolean(value.trim());
  const sides = value.split(/[×xX*]/).map((v) => Number(v.trim()));
  const [a, b] = sides;
  if (sides.length !== 2 || a === undefined || b === undefined || !Number.isFinite(a) || !Number.isFinite(b) || a <= 0 || b <= 0) return false;
  return values["type"] === "مربع" ? a === b : values["type"] === "مستطيل" && a !== b;
}

export function catalogOptions(cat: CatalogCategory, field: CatalogField, values: Record<string, string>, extra: string[] = []): string[] {
  return [...new Set([...field.options, ...extra])].filter((v) => validCatalogValue(cat.name, field, v, values));
}

/** Builds the stored spec. dims: "النوع · سماكة×عرض[×طول]" (rolling reads سماكة×عرض); dot: values joined with " · ". */
export function buildSpec(cat: CatalogCategory, values: Record<string, string>): string {
  if (cat.fields.some((f) => !values[f.key]?.trim() || !validCatalogValue(cat.name, f, values[f.key] ?? "", values))) return "";
  if (cat.join === "dims") {
    const dims = cat.fields.filter((f) => f.key !== "type").map((f) => values[f.key]?.trim() ?? "").join("×");
    return [values["type"]?.trim(), dims].filter(Boolean).join(" · ");
  }
  return cat.fields.map((f) => {
    const v = values[f.key]?.trim() ?? "";
    if (f.key === "len") return `${v}م`;
    if (f.key === "t") return `${v}مم`;
    if (f.key === "weight" && f.numeric) return `${v}كغ`;
    return v;
  }).join(" · ");
}

/** Read existing specs for display only; the stored ledger grouping stays unchanged. */
export function specDetails(material: string, spec: string | null): { label: string; value: string }[] {
  if (!spec?.trim()) return [];
  const cat = findCategory(inventoryCategory({ material, stock_class: "standard" }));
  if (!cat) return [{ label: "المواصفة", value: spec }];
  const parts = spec.split(" · ").map((part) => part.trim());
  if (cat.join === "dims") {
    const dims = parts.at(-1)?.split("×") ?? [];
    const fields = cat.fields.filter((field) => field.key !== "type");
    if (dims.length !== fields.length) return [{ label: "المواصفة", value: spec }];
    return [
      ...(parts.length > 1 ? [{ label: "النوع", value: parts[0] ?? "" }] : []),
      ...fields.map((field, index) => ({ label: field.label, value: dims[index] ?? "" })),
    ];
  }
  if (parts.length !== cat.fields.length) return [{ label: "المواصفة", value: spec }];
  return cat.fields.map((field, index) => ({ label: field.label, value: parts[index] ?? "" }));
}

export function displaySpec(material: string, spec: string | null): string {
  return specDetails(material, spec).map(({ label, value }) => `${label}: ${value}`).join(" · ");
}

/** Weight stored in the catalog is per whole bar, never per metre. */
export function barWeightPerMetre(material: string, spec: string | null): number | null {
  const cat = findCategory(inventoryCategory({ material, stock_class: "standard" }));
  const parts = spec?.split(" · ") ?? [];
  if (!cat || cat.join !== "dot" || parts.length !== cat.fields.length) return null;
  const weightIndex = cat.fields.findIndex((field) => field.key === "weight");
  const lengthIndex = cat.fields.findIndex((field) => field.key === "len");
  const weight = Number(parts[weightIndex]?.replace(/كغ$/, "").trim());
  const length = Number(parts[lengthIndex]?.replace(/م$/, "").trim());
  return weight > 0 && length > 0 && Number.isFinite(weight) && Number.isFinite(length) ? weight / length : null;
}
