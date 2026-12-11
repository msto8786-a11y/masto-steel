export type Role = "admin" | "keeper" | "accountant" | "manager" | "modifier";

export function resolveRole(rows: readonly { role: string }[]): Role | null {
  return (["admin", "modifier", "manager", "accountant", "keeper"] as const)
    .find((role) => rows.some((row) => row.role === role)) ?? null;
}

export function roleHome(role: Role) {
  const homes = { admin: "/admin", modifier: "/modifier", manager: "/manager", accountant: "/accountant", keeper: "/dashboard" } as const;
  return homes[role];
}

/** Role landing pages are separate; existing shared tools retain their access. */
export function canOpenRoleHome(role: Role, page: Role) {
  return role === page || (role === "admin" && page !== "manager" && page !== "modifier");
}

export function roleBackTo(role: Role | null | undefined, requested: string) {
  if (!role) return "/";
  if (role === "keeper" || role === "admin") return requested;
  // Manager/accountant read shared records without entering keeper tools.
  if (["/dashboard", "/services", "/admin", "/manager", "/accountant", "/modifier"].includes(requested)) return roleHome(role);
  return requested;
}
export function hasGlobalWarehouseAccess(role: Role | null | undefined) { return role === "admin" || role === "modifier"; }
export function requiresWarehouse(role: Role) { return !hasGlobalWarehouseAccess(role); }
