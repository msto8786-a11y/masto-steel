import { describe, expect, test } from "bun:test";
import { inDateRange } from "./date-range.ts";
describe("date range filter", () => {
  test("includes whole end day and excludes outside days", () => {
    const iso = new Date("2026-12-10T22:00:00").toISOString();
    expect(inDateRange(iso, "2026-12-01", "2026-12-10")).toBe(true);
    expect(inDateRange(iso, "2026-12-11", "")).toBe(false);
    expect(inDateRange(iso, "", "2026-12-09")).toBe(false);
    expect(inDateRange(iso, "", "")).toBe(true);
  });
});
