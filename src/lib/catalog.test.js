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

test("all 10 core categories are fixed with empty dropdowns and no meter length", () => {
  expect(CATALOG.map((c) => c.name)).toEqual([
    "رول",
    "لوح",
    "جسر H",
    "جسر عادي",
    "مجاري",
    "زوايا",
    "مبسط",
    "بروفايل",
    "بواري",
    "مبروم",
  ]);
  for (const cat of CATALOG) {
    expect(inventoryCategory({ material: cat.name, stock_class: "standard" })).toBe(cat.name);
    expect(cat.fields.every((f) => f.options.length === 0 && f.allowCustomAdd === true)).toBe(true);
    if (cat.name !== "رول" && cat.name !== "لوح") {
      expect(cat.fields.some((f) => f.key === "len")).toBe(true);
    }
  }
  expect(buildSpec(findCategory("مجاري"), { size: "14", len: "12", weight: "192" })).toBe("قياس 14 · طول 12 م · وزن 192 كغ");
  expect(buildSpec(findCategory("بروفايل"), { type: "مربع", size: "40×40", len: "6", weight: "25" })).toBe("مربع · قياس 40×40 · طول 6 م · وزن 25 كغ");
  expect(buildSpec(findCategory("مبروم"), { d: "14", len: "6", weight: "7.3" })).toBe("قطر 14 مم · طول 6 م · وزن 7.3 كغ");
});

test("legacy and rolled sheet names are classified without rewriting them", () => {
  expect(inventoryCategory({ material: "لوح مدرفل", stock_class: "sheets" })).toBe("لوح");
  expect(inventoryCategory({ material: "لوح حديد", stock_class: "sheets" })).toBe("لوح");
  expect(inventoryCategory({ material: "رول", stock_class: "standard" })).toBe("رول");
  expect(inventoryCategory({ material: "رول حديد", stock_class: "standard" })).toBe("رول");
  expect(inventoryCategory({ material: "جسر", stock_class: "standard" })).toBe("جسر عادي");
  expect(inventoryCategory({ material: "مجراية", stock_class: "standard" })).toBe("مجاري");
  expect(inventoryCategory({ material: "بوري", stock_class: "standard" })).toBe("بواري");
  expect(inventoryCategory({ material: "أنبوب مربع", stock_class: "standard" })).toBe("بروفايل");
  expect(inventoryCategory({ material: "أنبوب مستطيل", stock_class: "standard" })).toBe("بروفايل");
  expect(inventoryCategory({ material: "مبروم", stock_class: "standard" })).toBe("مبروم");
});

test("canonical helpers and short titles align with Flutter app", () => {
  expect(canonicalLedgerMaterial("رول حديد", "standard")).toBe("رول");
  expect(canonicalLedgerMaterial("لوح حديد", "sheets")).toBe("لوح");
  expect(canonicalLedgerMaterial("جسر", "standard")).toBe("جسر عادي");
  expect(canonicalLedgerMaterial("بروفيل", "standard")).toBe("بروفايل");
  expect(canonicalSpecKey("مزيّت · 2×1250")).toBe("زيات · 2×1250");
  expect(canonicalSpecKey("محجر · 2×125×250")).toBe("محجّر · 2×125×250");
  expect(shortMaterialTitle("لوح حديد", "محجّر · 2×125×250", { stockClass: "sheets" })).toBe("لوح محجّر");
  expect(shortMaterialTitle("رول حديد", "مزيّت · 2×1250")).toBe("رول زيات");
  expect(shortMaterialTitle("رول", "محجّر · 2×125×250", { stockClass: "sheets", isRolled: true })).toBe("لوح مدرفل محجّر");
  expect(shortMaterialTitle("بروفايل", "مربع · قياس 40×40 · وزن 25 كغ")).toBe("بروفايل مربع");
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
  expect(categoryNames(["حديد تسليح", "رول حديد", "لوح حديد", "جسر", "بروفيل", " حديد  تسليح "]).slice(-2)).toEqual(["مبروم", "حديد تسليح"]);
  expect(cleanCategoryName(" شبك | ملحوم=1 ")).toBe("شبك ملحوم 1");
  const cat = customCategory("حديد تسليح");
  expect(buildSpec(cat, {})).toBe("");
  expect(buildSpec(cat, { spec: "12 مم" })).toBe("12 مم");
});
