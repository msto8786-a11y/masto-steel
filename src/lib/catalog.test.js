import { expect, test } from "bun:test";
import {
  categoryNames,
  cleanCategoryName,
  customCategory,
  CATALOG,
  buildSpec,
  findCategory,
  catalogOptions,
  inventoryCategory,
  canonicalLedgerMaterial,
  canonicalSpecKey,
  shortMaterialTitle,
} from "./catalog.ts";

test("coil has no length, no preset dims, and normalizes legacy مزيّت to زيات", () => {
  const c = findCategory("رول حديد");
  expect(c?.name).toBe("رول");
  expect(c.fields.some((f) => f.key === "l" || f.key === "len")).toBe(false);
  expect(c.fields.find((f) => f.key === "t")?.options).toEqual([]);
  expect(c.fields.find((f) => f.key === "w")?.options).toEqual([]);
  expect(c.fields.find((f) => f.key === "type")?.options).toEqual([]);
  expect(c.fields.every((f) => f.allowCustomAdd === true)).toBe(true);
  expect(buildSpec(c, { type: "مزيّت", t: "3", w: "1500" })).toBe("زيات · 3×1500");
});

test("sheet category has no preset dims and builds type · t×w×l spec", () => {
  const s = findCategory("لوح حديد");
  expect(s?.name).toBe("لوح");
  expect(s.fields.map((f) => f.key)).toEqual(["type", "t", "w", "l"]);
  expect(s.fields.find((f) => f.key === "t")?.options).toEqual([]);
  expect(s.fields.every((f) => f.allowCustomAdd === true)).toBe(true);
  expect(buildSpec(s, { type: "محجر", t: "2", w: "125", l: "250" })).toBe("محجّر · 2×125×250");
  expect(buildSpec(s, { type: "أسود", t: "2" })).toBe("");
});

test("only the two core categories (رول and لوح) are fixed", () => {
  expect(CATALOG.map((c) => c.name)).toEqual(["رول", "لوح"]);
  for (const cat of CATALOG) expect(inventoryCategory({ material: cat.name, stock_class: "standard" })).toBe(cat.name);
});

test("legacy and rolled sheet names are classified without rewriting them", () => {
  expect(inventoryCategory({ material: "لوح مدرفل", stock_class: "sheets" })).toBe("لوح");
  expect(inventoryCategory({ material: "لوح حديد", stock_class: "sheets" })).toBe("لوح");
  expect(inventoryCategory({ material: "رول", stock_class: "standard" })).toBe("رول");
  expect(inventoryCategory({ material: "رول حديد", stock_class: "standard" })).toBe("رول");
  expect(inventoryCategory({ material: "مجراية", stock_class: "standard" })).toBe("مجاري");
  expect(inventoryCategory({ material: "بوري", stock_class: "standard" })).toBe("بواري");
  expect(inventoryCategory({ material: "أنبوب مربع", stock_class: "standard" })).toBe("بروفيل");
  expect(inventoryCategory({ material: "أنبوب مستطيل", stock_class: "standard" })).toBe("بروفيل");
});

test("canonical helpers and short titles align with Flutter app", () => {
  expect(canonicalLedgerMaterial("رول حديد", "standard")).toBe("رول");
  expect(canonicalLedgerMaterial("لوح حديد", "sheets")).toBe("لوح");
  expect(canonicalSpecKey("مزيّت · 2×1250")).toBe("زيات · 2×1250");
  expect(canonicalSpecKey("محجر · 2×125×250")).toBe("محجّر · 2×125×250");
  expect(shortMaterialTitle("لوح حديد", "محجّر · 2×125×250", { stockClass: "sheets" })).toBe("لوح محجّر");
  expect(shortMaterialTitle("رول حديد", "مزيّت · 2×1250")).toBe("رول زيات");
  expect(shortMaterialTitle("رول", "محجّر · 2×125×250", { stockClass: "sheets", isRolled: true })).toBe("لوح مدرفل محجّر");
});

test("catalogOptions normalizes extra steel types and keeps custom additions", () => {
  const coil = findCategory("رول");
  const typeField = coil.fields.find((f) => f.key === "type");
  expect(catalogOptions(coil, typeField, {}, ["مزيّت", "مجلفن"])).toEqual(["زيات", "مجلفن"]);
});

test("H30 240 kg at 12 m means a whole-bar weight, with 20 kg per metre", async () => {
  const { barWeightPerMetre } = await import("./catalog.ts");
  expect(barWeightPerMetre("جسر H", "H30 · 240كغ · 12م")).toBe(20);
});

test("unknown legacy specs do not invent a weight per metre", async () => {
  const { barWeightPerMetre } = await import("./catalog.ts");
  expect(barWeightPerMetre("جسر H", "H30 · ثقيل · 12م")).toBe(null);
  expect(barWeightPerMetre("رول حديد", "أسود · 3×1500")).toBe(null);
});

test("a keeper-added type is offered after the fixed ones and stores one free specification", () => {
  expect(categoryNames(["حديد تسليح", "رول حديد", "لوح حديد", " حديد  تسليح "])).toEqual(["رول", "لوح", "حديد تسليح"]);
  expect(cleanCategoryName(" شبك | ملحوم=1 ")).toBe("شبك ملحوم 1");
  const cat = customCategory("حديد تسليح");
  expect(buildSpec(cat, {})).toBe("");
  expect(buildSpec(cat, { spec: "12 مم" })).toBe("12 مم");
});
