import { describe, it, expect } from "bun:test";
import { buildLiveCoilInventory, parseCoilDimensions } from "./coil-stock";

const baseCoil = {
  created_at: "2026-12-20T08:00:00Z",
  kind: "import",
  ownership: "owned",
  material: "رول حديد",
  material_spec: "3×150",
  party_name: "شركة الهدى",
  warehouse_id: "wh-1",
  stock_class: "standard",
  item_count: 0,
  notes: null,
  rolling_job_id: null,
  source_movement_id: null,
};

describe("live coil inventory engine", () => {
  it("parses coil thickness and width dimensions", () => {
    expect(parseCoilDimensions("3×150")).toEqual({ thickness: "3", width: "150" });
    expect(parseCoilDimensions("2.5x125")).toEqual({ thickness: "2.5", width: "125" });
    expect(parseCoilDimensions("")).toEqual({ thickness: "", width: "" });
  });

  it("shows only live company coils (> 0 kg), tracks partial remainders, hides depleted/scrap/trust", () => {
    const rows = [
      { ...baseCoil, id: "c1", qr_code: "R1", weight: 5000 },
      { ...baseCoil, id: "c2", qr_code: "R2", weight: 4000 },
      // Partial rolling of R2: 1500 kg consumed -> 2500 kg remaining
      { ...baseCoil, id: "e2", kind: "export", qr_code: "R2", weight: 1500, source_movement_id: "c2", rolling_job_id: "job-1" },
      // Fully depleted coil R3: 3000 - 3000 = 0 -> must be hidden
      { ...baseCoil, id: "c3", qr_code: "R3", weight: 3000 },
      { ...baseCoil, id: "e3", kind: "export", qr_code: "R3", weight: 3000, source_movement_id: "c3", rolling_job_id: "job-2" },
      // Customer trust coil -> must be excluded from company stock
      { ...baseCoil, id: "c4", qr_code: "T1", ownership: "trust", weight: 2000 },
      // Scrap -> must be excluded
      { ...baseCoil, id: "s1", qr_code: "SC1", stock_class: "scrap", weight: 200 },
      // Rolled sheets -> not a coil
      { ...baseCoil, id: "sh1", qr_code: "SH1", stock_class: "sheets", material: "لوح حديد", material_spec: "3×150×600", weight: 1400 },
    ];

    const res = buildLiveCoilInventory(rows);
    expect(res.totalCoils).toBe(2);
    expect(res.totalWeight).toBe(7500);
    expect(res.groups).toHaveLength(1);
    expect(res.groups[0].coilCount).toBe(2);
    expect(res.groups[0].fullCount).toBe(1);
    expect(res.groups[0].partialCount).toBe(1);
    expect(res.groups[0].totalRemaining).toBe(7500);

    const r1 = res.coils.find((c) => c.qrCode === "R1");
    const r2 = res.coils.find((c) => c.qrCode === "R2");
    expect(r1?.status).toBe("full");
    expect(r1?.remainingWeight).toBe(5000);
    expect(r2?.status).toBe("partial");
    expect(r2?.originalWeight).toBe(4000);
    expect(r2?.consumedWeight).toBe(1500);
    expect(r2?.remainingWeight).toBe(2500);
    expect(r2?.consumptions).toHaveLength(1);
  });

  it("filters by status, thickness, width, and search query", () => {
    const rows = [
      { ...baseCoil, id: "c1", qr_code: "R1", material_spec: "3×150", weight: 5000 },
      { ...baseCoil, id: "c2", qr_code: "R2", material_spec: "2×125", weight: 4000, party_name: "أبو خالد" },
      { ...baseCoil, id: "e2", kind: "export", qr_code: "R2", material_spec: "2×125", weight: 1000, source_movement_id: "c2" },
    ];

    expect(buildLiveCoilInventory(rows, { status: "partial" }).coils.map((c) => c.qrCode)).toEqual(["R2"]);
    expect(buildLiveCoilInventory(rows, { thickness: "3" }).coils.map((c) => c.qrCode)).toEqual(["R1"]);
    expect(buildLiveCoilInventory(rows, { width: "125" }).coils.map((c) => c.qrCode)).toEqual(["R2"]);
    expect(buildLiveCoilInventory(rows, { term: "r2 خالد" }).coils.map((c) => c.qrCode)).toEqual(["R2"]);
  });
});
