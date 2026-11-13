import { describe, it, expect } from "bun:test";
import { currentStock, stockCategory, scrapSnapshot, operationalTotals } from "./manager-data";

const row = (o) => ({ id: "1", created_at: "2026-11-13T08:00:00Z", kind: "import", ownership: "owned", weight: 1000, material: "رول", material_spec: "3×150", party_name: null, qr_code: "R1", warehouse_id: "w1", stock_class: "standard", item_count: 0, notes: null, rolling_job_id: null, source_movement_id: null, ...o });
describe("consistent manager data", () => {
  it("reads 499 + 1 kg of rolling scrap, not zero", () => {
    const snapshot = scrapSnapshot([{ scrap_weight: 499 }, { scrap_weight: 1 }, { scrap_weight: 0 }]);
    expect(snapshot.total).toBe(500);
    expect(snapshot.rows).toHaveLength(2);
  });
  it("does not classify scrap or beams as coils", () => {
    expect(stockCategory({ stock_class: "scrap", material: "رول" })).toBe("هالك");
    expect(stockCategory({ stock_class: "standard", material: "جسر" })).toBe("مواد أخرى");
  });
  it("excludes scrap from stock while preserving rolled sheets and the partial coil balance", () => {
    const stock = currentStock([row({}), row({ id: "2", kind: "export", weight: 600, source_movement_id: "1", rolling_job_id: "j1" }), row({ id: "3", material: "لوح مدرفل", stock_class: "sheets", weight: 500, item_count: 5, rolling_job_id: "j1" }), row({ id: "4", stock_class: "scrap", weight: 100, rolling_job_id: "j1" })]);
    expect(stock.map((g) => g.balW).sort((a,b) => a-b)).toEqual([400, 500]);
    expect(stock.find((g) => g.category === "ألواح").count).toBe(5);
  });
  it("keeps warehouse balances separate", () => {
    const stock = currentStock([row({}), row({ id: "2", warehouse_id: "w2", weight: 200 })]);
    expect(stock.map((g) => g.balW)).toEqual([1000, 200]);
  });
  it("operational totals exclude rolling and scrap", () => {
    expect(operationalTotals([row({}), row({ id: "2", kind: "export", weight: 20 }), row({ id: "3", weight: 499, stock_class: "scrap", rolling_job_id: "j1" }), row({ id: "4", kind: "export", weight: 600, rolling_job_id: "j1" })])).toEqual({ count: 2, inW: 1000, outW: 20 });
  });
});