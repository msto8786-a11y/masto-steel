import { expect, test } from "bun:test";
import { categoryNames, cleanCategoryName, customCategory, CATALOG, buildSpec, findCategory, catalogOptions, inventoryCategory } from "./catalog.ts";
test("coil has no length and keeps thickness×width", () => {
  const c = findCategory("رول حديد");
  expect(c.fields.some((f) => f.key === "l" || f.key === "len")).toBe(false);
  expect(buildSpec(c, { type: "مزيّت", t: "3", w: "1500" })).toBe("مزيّت · 3×1500");
});
test("H beam: size, bar weight, length", () => {
  expect(buildSpec(findCategory("جسر H"), { size: "H20", weight: "360", len: "12" })).toBe("H20 · 360كغ · 12م");
});
test("incomplete selection yields empty spec", () => {
  expect(buildSpec(findCategory("بواري"), { type: "أسود" })).toBe("");
});
test("bar weight accepts kilograms, not light/medium/heavy descriptions", () => {
  for (const name of ["جسر", "مجاري", "زوايا"]) {
    const cat = findCategory(name);
    const field = cat.fields.find((f) => f.key === "weight");
    expect(catalogOptions(cat, field, {}, ["خفيف", "وسط", "ثقيل", "360", "0", "-5"])).toEqual(["360"]);
    expect(buildSpec(cat, { size: name === "زوايا" ? "3×3" : "20", weight: "360", len: "12" })).toContain("360كغ");
  }
});
test("square profile offers equal sides including custom 3×3 and 4×4", () => {
  const cat = findCategory("بروفيل");
  const field = cat.fields.find((f) => f.key === "size");
  expect(catalogOptions(cat, field, { type: "مربع" }, ["3×3", "4×4", "3×4"])).toEqual(["20×20", "30×30", "40×40", "3×3", "4×4"]);
});
test("rectangular profile offers unequal sides only", () => {
  const cat = findCategory("بروفيل");
  const field = cat.fields.find((f) => f.key === "size");
  expect(catalogOptions(cat, field, { type: "مستطيل" }, ["3×3", "3×4"])).toEqual(["20×40", "40×80", "50×100", "3×4"]);
  expect(buildSpec(cat, { type: "مستطيل", size: "4×4", len: "6", weight: "20" })).toBe("");
});
test("profile spec includes shape, dimensions, bar length and bar weight", () => {
  const cat = findCategory("بروفيل");
  expect(cat.fields.map((f) => f.key)).toEqual(["type", "size", "len", "weight"]);
  expect(buildSpec(cat, { type: "مربع", size: "30×30", len: "6", weight: "25" })).toBe("مربع · 30×30 · 6م · 25كغ");
});
test("pipes include diameter, length and bar weight without thickness", () => {
  const cat = findCategory("بواري");
  expect(cat.fields.map((f) => f.key)).toEqual(["type", "d", "len", "weight"]);
  expect(buildSpec(cat, { type: "أسود", d: '2"', len: "6", weight: "30" })).toBe('أسود · 2" · 6م · 30كغ');
});
test("all nine categories retain their own inventory sections", () => {
  expect(CATALOG).toHaveLength(9);
  for (const cat of CATALOG) expect(inventoryCategory({ material: cat.name, stock_class: "standard" })).toBe(cat.name);
});
test("legacy and rolled sheet names are classified without rewriting them", () => {
  expect(inventoryCategory({ material: "لوح مدرفل", stock_class: "sheets" })).toBe("لوح حديد");
  expect(inventoryCategory({ material: "رول", stock_class: "standard" })).toBe("رول حديد");
  expect(inventoryCategory({ material: "مجراية", stock_class: "standard" })).toBe("مجاري");
  expect(inventoryCategory({ material: "بوري", stock_class: "standard" })).toBe("بواري");
  expect(inventoryCategory({ material: "أنبوب مربع", stock_class: "standard" })).toBe("بروفيل");
  expect(inventoryCategory({ material: "أنبوب مستطيل", stock_class: "standard" })).toBe("بروفيل");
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
  expect(categoryNames(["حديد تسليح", "جسر", " حديد  تسليح "]).slice(-2)).toEqual(["بواري", "حديد تسليح"]);
  expect(cleanCategoryName(" شبك | ملحوم=1 ")).toBe("شبك ملحوم 1");
  const cat = customCategory("حديد تسليح");
  expect(buildSpec(cat, {})).toBe("");
  expect(buildSpec(cat, { spec: "12 مم" })).toBe("12 مم");
});
