import { describe, it, expect, test } from "bun:test";
import { groupInventory, avgPieceWeight, suggestedWeight } from "./inventory";

const row = (o) => ({
  id: o.id,
  created_at: o.at,
  kind: o.kind,
  ownership: o.ownership ?? "owned",
  weight: o.weight,
  material: o.material ?? "لوح",
  material_spec: o.spec ?? "3×150×600",
  party_name: o.party ?? null,
  qr_code: o.qr ?? `MST-${o.id}`,
  warehouse_id: o.wh ?? null,
  stock_class: o.cls ?? "sheets",
  item_count: o.count ?? 0,
  notes: null,
  rolling_job_id: null,
  source_movement_id: o.src ?? null,
});

describe("inventory period filter", () => {
  const rows = [
    row({ id: "1", at: "2026-10-01T09:00:00Z", kind: "import", weight: 1000, count: 10 }),
    row({ id: "2", at: "2026-10-05T09:00:00Z", kind: "export", weight: 400, count: 4 }),
  ];

  it("excludes discontinued consignment stock", () => {
    const mixed = [...rows, row({ id: "retired", at: "2026-10-01T09:00:00Z", kind: "import", weight: 5000, ownership: "trust" })];
    const groups = groupInventory(mixed, { cls: "sheets" });
    expect(groups).toHaveLength(1);
    expect(groups[0].balW).toBe(600);
  });

  it("shows only movements inside the period but keeps the balance carried to its last day", () => {
    const [g] = groupInventory(rows, { cls: "sheets", from: "2026-10-03", to: "2026-10-06" });
    expect(g.inW).toBe(0);
    expect(g.outW).toBe(400);
    expect(g.balW).toBe(600);
  });

  it("keeps stock that did not move inside the period, with its carried balance", () => {
    const [g] = groupInventory(rows, { cls: "sheets", from: "2026-10-03", to: "2026-10-04" });
    expect(g.items.length).toBe(0);
    expect(g.balW).toBe(1000);
  });

  it("excludes movements that happened after the period ends", () => {
    const [g] = groupInventory(rows, { cls: "sheets", from: "2026-10-01", to: "2026-10-02" });
    expect(g.inW).toBe(1000);
    expect(g.outW).toBe(0);
    expect(g.balW).toBe(1000);
  });

  it("subtracts exported pieces from the counted balance", () => {
    const [g] = groupInventory(rows, { cls: "sheets" });
    expect(g.balInC - g.balOutC).toBe(6);
  });

  it("keeps coils and sheets apart", () => {
    const mixed = [...rows, row({ id: "3", at: "2026-10-02T09:00:00Z", kind: "import", weight: 900, cls: "standard", spec: "3×150" })];
    expect(groupInventory(mixed, { cls: "standard" }).map((g) => g.spec)).toEqual(["3×150"]);
    expect(groupInventory(mixed, { cls: "sheets" }).length).toBe(1);
  });

  it("hides a fully rolled coil from the coil section", () => {
    const rolled = [
      row({ id: "4", at: "2026-10-01T09:00:00Z", kind: "import", weight: 500, cls: "standard", spec: "3×150" }),
      row({ id: "5", at: "2026-10-02T09:00:00Z", kind: "export", weight: 500, cls: "standard", spec: "3×150", src: "4" }),
    ];
    expect(groupInventory(rolled, { cls: "standard" }).length).toBe(0);
  });
});

describe("count based weight suggestion", () => {
  it("derives average piece weight from counted stock", () => {
    expect(avgPieceWeight(10000, 100)).toBe(100);
  });

  it("returns unknown average when the line was never counted", () => {
    expect(avgPieceWeight(10000, 0)).toBeNull();
  });

  it("suggests 1000 kg for 10 pieces of a 100 kg average line", () => {
    expect(suggestedWeight("10", avgPieceWeight(10000, 100))).toBe(1000);
  });

  it("suggests nothing when the count is empty", () => {
    expect(suggestedWeight("", avgPieceWeight(10000, 100))).toBeNull();
  });
});

describe("steel inventory category filters", () => {
  it("keeps profile and pipe stock out of the coil section and subtracts exports", () => {
    const base = { at: "2026-12-10T08:00:00Z", cls: "standard", spec: "6م · 30كغ" };
    const rows = [
      row({ ...base, id: "p1", material: "بروفيل", kind: "import", weight: 1500, count: 50 }),
      row({ ...base, id: "p2", material: "بروفيل", kind: "export", weight: 600, count: 20 }),
      row({ ...base, id: "t1", material: "بواري", kind: "import", weight: 300, count: 10 }),
      row({ ...base, id: "r1", material: "رول", kind: "import", weight: 2000 }),
    ];
    expect(groupInventory(rows, { category: "رول حديد" }).map((g) => g.material)).toEqual(["رول"]);
    const [profile] = groupInventory(rows, { category: "بروفيل" });
    expect(profile.balW).toBe(900);
    expect(profile.balInC - profile.balOutC).toBe(30);
    expect(groupInventory(rows, { category: "بواري" })[0].balW).toBe(300);
    expect(groupInventory(rows).reduce((s, g) => s + g.balW, 0)).toBe(3200);
  });
  it("includes both incoming and rolled sheets in their section, never scrap", () => {
    const base = { at: "2026-12-10T08:00:00Z", kind: "import", cls: "sheets" };
    const rows = [row({ ...base, id: "s1", material: "لوح", weight: 100 }), row({ ...base, id: "s2", material: "لوح مدرفل", weight: 200 }), row({ ...base, id: "x", material: "لوح", cls: "scrap", weight: 50 })];
    expect(groupInventory(rows, { category: "لوح حديد" }).reduce((s, g) => s + g.balW, 0)).toBe(300);
    expect(groupInventory(rows).reduce((s, g) => s + g.balW, 0)).toBe(300);
    expect(rows[1].material).toBe("لوح مدرفل");
  });
});

test("card breakdown sums same-spec rolls and lists exports", async () => {
  const { groupInventory, cardBreakdown } = await import("./inventory.ts");
  const b = { created_at: "2026-11-13T08:00:00Z", kind: "import", ownership: "owned", material: "رول حديد", material_spec: "3×1", party_name: null, warehouse_id: "w", stock_class: "standard", item_count: 0, notes: null, rolling_job_id: null, source_movement_id: null };
  const rows = [{ ...b, id: "a", qr_code: "R1", weight: 10000 }, { ...b, id: "c", qr_code: "R2", weight: 20000 }, { ...b, id: "e", qr_code: "E1", kind: "export", weight: 4000 }];
  const [g] = groupInventory(rows);
  const r = cardBreakdown(g);
  expect(r.pieces.length).toBe(2);
  expect(r.totalIn).toBe(30000);
  expect(r.totalOut).toBe(4000);
  expect(r.balance).toBe(26000);
});

test("merges legacy رول حديد with رول and مزيّت with زيات in the same inventory group", () => {
  const rows = [
    row({ id: "c-old", at: "2026-12-01T08:00:00Z", kind: "import", cls: "standard", material: "رول حديد", spec: "مزيّت · 2×1250", weight: 5000 }),
    row({ id: "c-exp", at: "2026-12-02T08:00:00Z", kind: "export", cls: "standard", material: "رول", spec: "زيات · 2×1250", weight: 1500, src: "c-old" }),
  ];
  const groups = groupInventory(rows, { category: "رول" });
  expect(groups).toHaveLength(1);
  expect(groups[0].balW).toBe(3500);
});
