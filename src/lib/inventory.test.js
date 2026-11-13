import { describe, it, expect } from "bun:test";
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
