import { expect, test } from "bun:test";
import { buildSpec, findCategory } from "./catalog.ts";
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
