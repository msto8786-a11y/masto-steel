import { test, expect } from "bun:test";
import { hasGlobalWarehouseAccess, requiresWarehouse, roleHome, roleBackTo, resolveRole, canOpenRoleHome } from "./role-navigation";
import { correctionPatch } from "./corrections";
import { customerEventLabel } from "./customer-coils";
import { canViewInvoicePrices } from "./invoice-visibility";
test("branch manager and accountant require a warehouse; only admin and modifier are global", () => {
  for (const role of ["keeper", "accountant", "manager"]) { expect(requiresWarehouse(role)).toBe(true); expect(hasGlobalWarehouseAccess(role)).toBe(false); }
  for (const role of ["admin", "modifier"]) { expect(requiresWarehouse(role)).toBe(false); expect(hasGlobalWarehouseAccess(role)).toBe(true); }
  expect(hasGlobalWarehouseAccess(null)).toBe(false);
});
test("modifier has an isolated home and cannot enter account administration", () => {
  expect(resolveRole([{ role: "modifier" }])).toBe("modifier");
  expect(roleHome("modifier")).toBe("/modifier");
  expect(roleBackTo("modifier", "/dashboard")).toBe("/modifier");
  expect(canOpenRoleHome("modifier", "admin")).toBe(false);
  expect(canOpenRoleHome("modifier", "keeper")).toBe(false);
});
test("correction payload cannot move records between branches or rewrite protected identity", () => {
  expect(correctionPatch("movements", { weight: "10000", warehouse_id: "other", qr_code: "fake", verified: "true" })).toEqual({ weight: 10000 });
});
test("correction numbers must be finite", () => {
  expect(() => correctionPatch("movements", { weight: "NaN" })).toThrow();
  expect(() => correctionPatch("movements", { weight: "Infinity" })).toThrow();
});
test("modifier can review prices for corrections but keeper cannot", () => {
  expect(canViewInvoicePrices("modifier")).toBe(true);
  expect(canViewInvoicePrices("keeper")).toBe(false);
});
test("follow up events remain distinct from physical output events", () => {
  expect(customerEventLabel("verified")).not.toBe(customerEventLabel("delivered"));
  expect(customerEventLabel("corrected")).not.toBe(customerEventLabel("verified"));
});
