import { describe, it, expect } from "bun:test";
import { dayBounds, previousDamascusDay, withinDay, dailySections } from "./daily-report";
describe("daily archive report rules", () => {
  it("midnight closes yesterday in Damascus, not the newly started day", () => {
    expect(previousDamascusDay(new Date("2026-11-13T21:00:20Z"))).toBe("2026-11-13");
    expect(dayBounds("2026-11-13")).toEqual({ start: "2026-11-12T21:00:00.000Z", end: "2026-11-13T21:00:00.000Z" });
  });
  it("includes the first instant and excludes the next day", () => {
    expect(withinDay("2026-11-12T21:00:00.000Z", "2026-11-13")).toBe(true);
    expect(withinDay("2026-11-13T21:00:00.000Z", "2026-11-13")).toBe(false);
  });
  it("rejects impossible dates", () => expect(() => dayBounds("2026-02-30")).toThrow());
  it("keeps independent sections even on a day without activity", () => {
    const sections = dailySections({ day: "2026-11-13", cutoff: dayBounds("2026-11-13").end, generatedAt: "2026-11-13T21:00:00Z", warehouses: [], movements: [], invoices: [], rolling: [], audits: [], archives: [] });
    expect(sections).toHaveLength(19);
    expect(sections[0].rows[4][1]).toBe("0");
  });
  it("does not count rolling or scrap as operational imports and keeps the remaining inventory", () => {
    const base={id:"r",created_at:"2026-11-13T08:00:00Z",kind:"import",ownership:"owned",weight:1000,material:"رول",material_spec:"3×150",party_name:null,qr_code:"R1",warehouse_id:"w",stock_class:"standard",item_count:0,notes:null,rolling_job_id:null,source_movement_id:null};
    const sections=dailySections({day:"2026-11-13",cutoff:dayBounds("2026-11-13").end,generatedAt:"2026-11-13T21:10:00Z",warehouses:[{id:"w",name:"دمشق"}],movements:[base,{...base,id:"export",kind:"export",weight:600,rolling_job_id:"job",source_movement_id:"r"},{...base,id:"scrap",weight:100,stock_class:"scrap",rolling_job_id:"job"}],invoices:[],rolling:[],audits:[],archives:[]});
    expect(sections[1].rows).toHaveLength(1);
    expect(sections[2].rows).toHaveLength(0);
    expect(sections[6].rows[0][3]).toBe("400");
  });
  it("customer-owned flattening has zero impact on company stock, rolling and scrap", () => {
    const sections=dailySections({day:"2026-11-13",cutoff:dayBounds("2026-11-13").end,generatedAt:"2026-11-13T21:10:00Z",warehouses:[],movements:[],invoices:[],rolling:[],audits:[],archives:[],customerCoilEvents:[{created_at:"2026-11-13T08:00:00Z",warehouse_id:"w",action:"flattened",actor_name:"أمين",details:{code:"TR1",owner_name:"صاحب الأمانة",material:"رول",thickness:3,width:150,weight:1000,sheets:[{length:600,weight:990,count:0}],scrap_weight:10}}]});
    expect(sections[0].rows[3][1]).toBe("0 / 0");
    expect(sections[0].rows[4][1]).toBe("0");
    expect(sections[0].rows[5][1]).toBe("0");
    expect(sections.find((s) => s.title === "أمانات التفريد للغير — خارج مخزون الشركة").rows).toHaveLength(1);
    expect(sections[6].rows).toHaveLength(0);
  });
});
it("daily stock report keeps profile and pipe balances in their own sections", () => {
  const base = { created_at: "2026-11-13T08:00:00Z", kind: "import", ownership: "owned", weight: 300, material_spec: "6م · 30كغ", party_name: null, warehouse_id: "w", stock_class: "standard", item_count: 10, notes: null, rolling_job_id: null, source_movement_id: null };
  const sections = dailySections({ day: "2026-11-13", cutoff: dayBounds("2026-11-13").end, generatedAt: "2026-11-13T21:10:00Z", warehouses: [], movements: [{ ...base, id: "p", material: "بروفيل", qr_code: "M1" }, { ...base, id: "t", material: "بواري", qr_code: "M2" }], invoices: [], rolling: [], audits: [], archives: [] });
  expect(sections.find((s) => s.title === "المخزون الفعلي — بروفايل").rows[0][3]).toBe("300");
  expect(sections.find((s) => s.title === "المخزون الفعلي — بواري").rows[0][4]).toBe("10");
});