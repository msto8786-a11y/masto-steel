import { describe, it, expect } from "bun:test";
import { isOperationalMovement, hasRollingScrap } from "./movement-log";

describe("separate logs", () => {
  it("keeps ordinary imports and exports", () => {
    for (const kind of ["import", "export"]) expect(isOperationalMovement({ kind, rolling_job_id: null, stock_class: "sheets" })).toBe(true);
  });
  it("excludes both sides of rolling from the movement log", () => {
    for (const kind of ["import", "export"]) expect(isOperationalMovement({ kind, rolling_job_id: "job-1", stock_class: "sheets" })).toBe(false);
  });
  it("excludes scrap from ordinary movements", () => {
    expect(isOperationalMovement({ kind: "import", rolling_job_id: null, stock_class: "scrap" })).toBe(false);
  });
  it("does not treat invoices as movements", () => {
    expect(isOperationalMovement({ kind: "invoice", rolling_job_id: null, stock_class: "standard" })).toBe(false);
  });
  it("shows only positive scrap in the dedicated log", () => {
    expect(hasRollingScrap({ scrap_weight: 25 })).toBe(true);
    expect(hasRollingScrap({ scrap_weight: 0 })).toBe(false);
    expect(hasRollingScrap({ scrap_weight: null })).toBe(false);
  });
});