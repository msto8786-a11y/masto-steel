import { expect, test } from "bun:test";
import { canViewInvoicePrices } from "./invoice-visibility.ts";
test("warehouse keeper never sees invoice prices", () => {
  expect(canViewInvoicePrices("keeper")).toBe(false);
});
test("unknown or unresolved roles cannot see invoice prices", () => {
  expect(canViewInvoicePrices(null)).toBe(false);
  expect(canViewInvoicePrices(undefined)).toBe(false);
});
test("existing financial viewers retain price display", () => {
  for (const role of ["admin", "manager", "accountant"]) expect(canViewInvoicePrices(role)).toBe(true);
});
