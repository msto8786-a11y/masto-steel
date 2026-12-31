/** Fixed steel categories and the ordered fields each one asks for. */
export type CatalogField = { key: string; label: string; options: string[]; numeric?: boolean; allowCustomAdd?: boolean };
export type CatalogCategory = { name: string; fields: CatalogField[]; join: "dims" | "dot" };

export const COIL_CATEGORY = "رول";
export const SHEET_CATEGORY = "لوح";
export const H_BEAM_CATEGORY = "جسر H";
export const NORMAL_BEAM_CATEGORY = "جسر عادي";
export const CHANNEL_CATEGORY = "مجاري";
export const ANGLE_CATEGORY = "زوايا";
export const FLAT_BAR_CATEGORY = "مبسط";
export const PROFILE_CATEGORY = "بروفايل";
export const PIPE_CATEGORY = "بواري";
export const ROUND_BAR_CATEGORY = "مبروم";
export const DEFAULT_TYPES: string[] = [];

/**
 * The 10 core steel categories with empty user-populated dropdowns
 * (no preset types/sizes/weights, and no meter length on bar/profile items).
 */
export const CATALOG: CatalogCategory[] = [
  {
    name: COIL_CATEGORY,
    join: "dims",
    fields: [
      { key: "type", label: "النوع", options: DEFAULT_TYPES, allowCustomAdd: true },
      { key: "t", label: "السماكة (مم)", options: [], numeric: true, allowCustomAdd: true },
      { key: "w", label: "العرض (مم)", options: [], numeric: true, allowCustomAdd: true },
    ],
  },
  {
    name: SHEET_CATEGORY,
    join: "dims",
    fields: [
      { key: "type", label: "النوع", options: DEFAULT_TYPES, allowCustomAdd: true },
      { key: "t", label: "السماكة (مم)", options: [], numeric: true, allowCustomAdd: true },
      { key: "w", label: "العرض (سم)", options: [], numeric: true, allowCustomAdd: true },
      { key: "l", label: "الطول (سم)", options: [], numeric: true, allowCustomAdd: true },
    ],
  },
  {
    name: H_BEAM_CATEGORY,
    join: "dot",
    fields: [
      { key: "size", label: "القياس", options: [], allowCustomAdd: true },
      { key: "len", label: "الطول (م)", options: [], numeric: true, allowCustomAdd: true },
      { key: "weight", label: "وزن القضيب (كغ)", options: [], numeric: true, allowCustomAdd: true },
    ],
  },
  {
    name: NORMAL_BEAM_CATEGORY,
    join: "dot",
    fields: [
      { key: "size", label: "القياس", options: [], allowCustomAdd: true },
      { key: "len", label: "الطول (م)", options: [], numeric: true, allowCustomAdd: true },
      { key: "weight", label: "وزن القضيب (كغ)", options: [], numeric: true, allowCustomAdd: true },
    ],
  },
  {
    name: CHANNEL_CATEGORY,
    join: "dot",
    fields: [
      { key: "size", label: "القياس", options: [], allowCustomAdd: true },
      { key: "len", label: "الطول (م)", options: [], numeric: true, allowCustomAdd: true },
      { key: "weight", label: "وزن القضيب (كغ)", options: [], numeric: true, allowCustomAdd: true },
    ],
  },
  {
    name: ANGLE_CATEGORY,
    join: "dot",
    fields: [
      { key: "size", label: "القياس", options: [], allowCustomAdd: true },
      { key: "len", label: "الطول (م)", options: [], numeric: true, allowCustomAdd: true },
      { key: "weight", label: "وزن القضيب (كغ)", options: [], numeric: true, allowCustomAdd: true },
    ],
  },
  {
    name: FLAT_BAR_CATEGORY,
    join: "dot",
    fields: [
      { key: "size", label: "القياس", options: [], allowCustomAdd: true },
      { key: "len", label: "الطول (م)", options: [], numeric: true, allowCustomAdd: true },
      { key: "weight", label: "وزن القضيب (كغ)", options: [], numeric: true, allowCustomAdd: true },
    ],
  },
  {
    name: PROFILE_CATEGORY,
    join: "dot",
    fields: [
      { key: "type", label: "الشكل / النوع", options: [], allowCustomAdd: true },
      { key: "size", label: "القياس", options: [], allowCustomAdd: true },
      { key: "len", label: "الطول (م)", options: [], numeric: true, allowCustomAdd: true },
      { key: "weight", label: "وزن القضيب (كغ)", options: [], numeric: true, allowCustomAdd: true },
    ],
  },
  {
    name: PIPE_CATEGORY,
    join: "dot",
    fields: [
      { key: "type", label: "النوع", options: [], allowCustomAdd: true },
      { key: "d", label: "القطر", options: [], allowCustomAdd: true },
      { key: "len", label: "الطول (م)", options: [], numeric: true, allowCustomAdd: true },
      { key: "weight", label: "وزن القضيب (كغ)", options: [], numeric: true, allowCustomAdd: true },
    ],
  },
  {
    name: ROUND_BAR_CATEGORY,
    join: "dot",
    fields: [
      { key: "d", label: "القطر (مم)", options: [], numeric: true, allowCustomAdd: true },
      { key: "len", label: "الطول (م)", options: [], numeric: true, allowCustomAdd: true },
      { key: "weight", label: "وزن القضيب (كغ)", options: [], numeric: true, allowCustomAdd: true },
    ],
  },
];

/** Normalizes steel type labels so legacy «مزيّت» / «محجر» match «زيات» / «محجّر». */
export function normalizeTypeLabel(raw: string): string {
  const clean = raw.trim();
  if (clean === "مزيّت" || clean === "مزيت") return "زيات";
  if (clean === "محجر") return "محجّر";
  return clean;
}

/** Finds a fixed category with backward compatibility for legacy aliases. */
export function findCategory(name: string): CatalogCategory | undefined {
  const clean = name.trim();
  if (clean === COIL_CATEGORY || clean === "رول حديد") return CATALOG[0];
  if (clean === SHEET_CATEGORY || clean === "لوح حديد") return CATALOG[1];
  if (clean === NORMAL_BEAM_CATEGORY || clean === "جسر") return CATALOG[3];
  if (clean === PROFILE_CATEGORY || clean === "بروفيل") return CATALOG[7];
  return CATALOG.find((c) => c.name === clean);
}

/** Names are part of the stored "catalog|<category>|<field>=<value>" tag, so they cannot hold its separators. */
export const cleanCategoryName = (value: string) => value.replace(/[|=]/g, " ").replace(/\s+/g, " ").trim();

/** A type added by a keeper: one free specification dropdown, saved like any other catalog value. */
export const customCategory = (name: string): CatalogCategory => ({
  name,
  join: "dot",
  fields: [{ key: "spec", label: "المواصفة", options: [], allowCustomAdd: true }],
});

/** Fixed categories first, then added types that do not repeat a fixed name or legacy alias. */
export function categoryNames(added: string[]): string[] {
  const fixed = CATALOG.map((c) => c.name);
  const blocked = new Set([...fixed, "رول حديد", "لوح حديد", "جسر", "بروفيل"]);
  const extra = [...new Set(added.map(cleanCategoryName))].filter((n) => n && !blocked.has(n));
  return [...fixed, ...extra];
}

/** Canonical material key for inventory grouping so legacy aliases merge seamlessly. */
export function canonicalLedgerMaterial(material: string, stockClass: string): string {
  const clean = material.trim();
  if (stockClass === "sheets" || stockClass === "sheet") {
    if (clean === "رول حديد" || clean === "رول" || clean === "لوح مدرفل" || clean === "لوح (رول حديد)") {
      return COIL_CATEGORY;
    }
    if (clean === "لوح حديد" || clean === "لوح") return SHEET_CATEGORY;
    return clean;
  }
  if (clean === "رول حديد" || clean === "رول") return COIL_CATEGORY;
  if (clean === "لوح حديد" || clean === "لوح") return SHEET_CATEGORY;
  if (clean === "جسر" || clean === NORMAL_BEAM_CATEGORY) return NORMAL_BEAM_CATEGORY;
  if (clean === "بروفيل" || clean === PROFILE_CATEGORY) return PROFILE_CATEGORY;
  return clean;
}

/** Canonical specification string normalizing type aliases (مزيّت → زيات, محجر → محجّر) and spacing. */
export function canonicalSpecKey(spec: string | null | undefined): string {
  const clean = (spec ?? "").trim();
  if (!clean) return "";
  const parts = clean.split("·").map((p) => p.trim()).filter(Boolean);
  if (parts.length > 1 && !/^(?:قياس|وزن|قطر|طول|سماكة|عرض)\s/.test(parts[0] ?? "") && !/^\d+(?:\.\d+)?\s*[×xX*]/.test(parts[0] ?? "")) {
    parts[0] = normalizeTypeLabel(parts[0] ?? "");
    return parts.join(" · ");
  }
  return clean;
}

/** Classifies legacy and new names for display only; never rewrites the movement ledger. */
export function inventoryCategory(row: { material: string; stock_class: string }): string {
  if (row.stock_class === "scrap") return "هالك";
  if (row.stock_class === "sheets") return SHEET_CATEGORY;
  const name = row.material.trim();
  if (!name) return "مواد أخرى";
  if (name === COIL_CATEGORY || name === "رول حديد") return COIL_CATEGORY;
  if (name === SHEET_CATEGORY || name === "لوح حديد") return SHEET_CATEGORY;
  if (/رول|روله|لفة|coil/i.test(name)) return COIL_CATEGORY;
  if (/لوح|ألواح|الواح|plate|sheet/i.test(name)) return SHEET_CATEGORY;
  if (/جسر\s*[hH]|[hH][ -]?\d|h.?beam/i.test(name)) return H_BEAM_CATEGORY;
  if (/جسر|جسور/.test(name)) return NORMAL_BEAM_CATEGORY;
  if (/مجاري|مجراية|مجرى/.test(name)) return CHANNEL_CATEGORY;
  if (/زاوية|زوايا/.test(name)) return ANGLE_CATEGORY;
  if (/مبسط/.test(name)) return FLAT_BAR_CATEGORY;
  if (/بروفيل|بروفايل|profile|(?:أنبوب|انبوب|أنابيب|انابيب)\s*(?:مربع|مستطيل)/i.test(name)) return PROFILE_CATEGORY;
  if (/بواري|بوري|أنبوب|انبوب|أنابيب|انابيب|pipe|tube/i.test(name)) return PIPE_CATEGORY;
  if (/مبروم|تسليح|شيش|round|rebar/i.test(name)) return ROUND_BAR_CATEGORY;
  return name;
}

export function validCatalogValue(_category: string, field: CatalogField, value: string, _values: Record<string, string>): boolean {
  const clean = value.trim();
  if (!clean) return false;
  if (field.numeric) return Number.isFinite(Number(clean)) && Number(clean) > 0;
  return true;
}

export function catalogOptions(cat: CatalogCategory, field: CatalogField, values: Record<string, string>, extra: string[] = []): string[] {
  const merged = [...field.options, ...extra].map((v) => (field.key === "type" ? normalizeTypeLabel(v) : v.trim()));
  return [...new Set(merged)].filter((v) => validCatalogValue(cat.name, field, v, values));
}

/** Builds the stored spec cleanly with Arabic labels before English numbers. */
export function buildSpec(cat: CatalogCategory, values: Record<string, string>): string {
  if (cat.fields.some((f) => !values[f.key]?.trim() || !validCatalogValue(cat.name, f, values[f.key] ?? "", values))) return "";
  if (cat.join === "dims") {
    const dims = cat.fields.filter((f) => f.key !== "type").map((f) => values[f.key]?.trim() ?? "").join("×");
    const type = values["type"] ? normalizeTypeLabel(values["type"]) : "";
    return [type, dims].filter(Boolean).join(" · ");
  }
  return cat.fields
    .map((f) => {
      const v = values[f.key]?.trim() ?? "";
      if (f.key === "type") return normalizeTypeLabel(v);
      if (f.key === "size") return `قياس ${v}`;
      if (f.key === "d") return f.numeric ? `قطر ${v} مم` : `قطر ${v}`;
      if (f.key === "weight" && f.numeric) return `وزن ${v} كغ`;
      if (f.key === "len") return `طول ${v} م`;
      if (f.key === "t") return `سماكة ${v} مم`;
      return v;
    })
    .join(" · ");
}

/** Extracts the steel type (محجّر / زيات / مربع / أسود / custom) from a spec string if present. */
export function extractMaterialType(spec: string | null | undefined): string | null {
  const clean = (spec ?? "").trim();
  if (!clean) return null;
  const parts = clean.split("·").map((p) => p.trim()).filter(Boolean);
  if (parts.length > 1) {
    const first = parts[0] ?? "";
    if (
      !/^(?:قياس|وزن|قطر|طول|سماكة|عرض)\s/.test(first) &&
      !/^\d+(?:\.\d+)?\s*[×xX*]/.test(first) &&
      !/^[A-Za-z0-9]+(?:\s*[×xX*]\s*[A-Za-z0-9]+)?$/.test(first)
    ) {
      return normalizeTypeLabel(first);
    }
  }
  return null;
}

/** Combined short display title: «لوح محجّر», «رول زيات», «لوح مدرفل محجّر», «بروفايل مربع». */
export function shortMaterialTitle(
  material: string,
  spec: string | null | undefined,
  opts: { stockClass?: string; isRolled?: boolean } = {},
): string {
  const stockClass = opts.stockClass ?? "standard";
  const catName = inventoryCategory({ material, stock_class: stockClass });
  const type = extractMaterialType(spec);
  const rolled = opts.isRolled ?? (stockClass === "sheets" && (material.includes("رول") || material.includes("مدرفل")));
  if (catName === COIL_CATEGORY) return type ? `رول ${type}` : COIL_CATEGORY;
  if (catName === SHEET_CATEGORY) {
    const base = rolled ? "لوح مدرفل" : SHEET_CATEGORY;
    return type ? `${base} ${type}` : base;
  }
  if (catName === PROFILE_CATEGORY || catName === PIPE_CATEGORY) {
    return type ? `${catName} ${type}` : catName;
  }
  return catName;
}

/** Read existing specs for display only; the stored ledger grouping stays unchanged. */
export function specDetails(material: string, spec: string | null): { label: string; value: string }[] {
  if (!spec?.trim()) return [];
  const cat = findCategory(inventoryCategory({ material, stock_class: "standard" }));
  if (!cat) return [{ label: "المواصفة", value: spec }];
  const parts = spec.split("·").map((part) => part.trim()).filter(Boolean);
  if (cat.join === "dims") {
    const dims = parts.at(-1)?.split(/[×xX*]/).map((d) => d.trim()) ?? [];
    const fields = cat.fields.filter((field) => field.key !== "type");
    if (dims.length !== fields.length) return [{ label: "المواصفة", value: spec }];
    return [
      ...(parts.length > 1 ? [{ label: "النوع", value: normalizeTypeLabel(parts[0] ?? "") }] : []),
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
  const catName = inventoryCategory({ material, stock_class: "standard" });
  if (catName === COIL_CATEGORY || catName === SHEET_CATEGORY) return null;
  const parts = spec?.split("·").map((p) => p.trim()) ?? [];
  if (parts.length < 2) return null;
  const weightPart = parts.find((p) => /^\d+(?:\.\d+)?\s*كغ$/.test(p));
  const lengthPart = parts.find((p) => /^\d+(?:\.\d+)?\s*م$/.test(p));
  if (!weightPart || !lengthPart) return null;
  const weight = Number(weightPart.replace(/كغ$/, "").trim());
  const length = Number(lengthPart.replace(/م$/, "").trim());
  return weight > 0 && length > 0 && Number.isFinite(weight) && Number.isFinite(length) ? weight / length : null;
}
