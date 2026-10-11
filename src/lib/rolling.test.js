import { describe, it, expect } from "bun:test";
import { rollingTotals, validateRolling } from "./rolling";

const rows = [{ sheet_count: "10", length_cm: "200", width_cm: "100", thickness_mm: "2", weight_kg: "3900" }];
describe("rolling weight conservation", () => {
  it("uses only produced sheet weight for partial rolling without scrap", () => {
    const t = rollingTotals(10000, "partial", "3900", "0", rows);
    expect(t.remaining).toBe(6100);
    expect(t.waste).toBe(0);
    expect(validateRolling(10000, t, rows)).toBeNull();
  });
  it("finishes a coil without scrap when sheets equal the remaining weight", () => {
    const t = rollingTotals(3900, "full", "", "0", rows);
    expect(t.remaining).toBe(0);
    expect(validateRolling(3900, t, rows)).toBeNull();
  });
  it("retains partial coil and separates scrap", () => {
    const t = rollingTotals(10000, "partial", "4000", "100", rows);
    expect(t.remaining).toBe(6000);
    expect(t.difference).toBe(0);
    expect(validateRolling(10000, t, rows)).toBeNull();
  });
  it("consumes the remaining coil in full mode", () => {
    const t = rollingTotals(4000, "full", "", "100", rows);
    expect(t.remaining).toBe(0);
    expect(validateRolling(4000, t, rows)).toBeNull();
  });
  it("rejects overconsumption, imbalance, negative scrap and fractional counts", () => {
    for (const [available,used,scrap] of [[3000,"4000","100"],[10000,"4000","0"],[10000,"4000","-1"]]) {
      expect(validateRolling(available, rollingTotals(available,"partial",used,scrap,rows), rows)).not.toBeNull();
    }
    const invalid = [{...rows[0],sheet_count:"1.5"}];
    expect(validateRolling(10000,rollingTotals(10000,"partial","4000","100",invalid),invalid)).not.toBeNull();
  });
});