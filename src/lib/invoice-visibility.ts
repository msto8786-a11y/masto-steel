import type { Role } from "./role-navigation";

/** Fail closed while the protected staff role is loading or missing. */
export function canViewInvoicePrices(role: Role | null | undefined): boolean {
  return role === "admin" || role === "modifier" || role === "manager" || role === "accountant";
}
