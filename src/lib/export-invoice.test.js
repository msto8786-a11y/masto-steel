import { describe, expect, test } from "bun:test";
import { canInvoice, selectionWeight, sharedCustomer } from "./export-invoice.ts";
describe("invoice from selected dispatches", () => {
  test("only dispatches without an invoice can be selected", () => {
    expect(canInvoice({ type: "صادر", invoice: null })).toBe(true);
    expect(canInvoice({ type: "صادر", invoice: "F12" })).toBe(false);
    expect(canInvoice({ type: "وارد", invoice: null })).toBe(false);
  });
  test("invoice weight is the sum of the selected dispatches", () => {
    expect(selectionWeight([{ weight: 1200.5 }, { weight: 300 }, { weight: null }])).toBe(1500.5);
  });
  test("customer is pre-filled only when all dispatches share it", () => {
    expect(sharedCustomer([{ party: "أحمد" }, { party: " أحمد " }])).toBe("أحمد");
    expect(sharedCustomer([{ party: "أحمد" }, { party: "سامر" }])).toBe("");
    expect(sharedCustomer([{ party: "—" }])).toBe("");
  });
});
