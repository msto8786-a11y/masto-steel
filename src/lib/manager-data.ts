import { groupInventory, type InvRow } from "./inventory";
import { isOperationalMovement, hasRollingScrap } from "./movement-log";

export function stockCategory(row: { stock_class: string; material: string }) {
  if (row.stock_class === "scrap") return "هالك";
  if (row.stock_class === "sheets") return "ألواح";
  return /رول|coil/i.test(row.material) ? "رول" : "مواد أخرى";
}

export function currentStock(rows: InvRow[]) {
  const warehouses = [...new Set(rows.map((r) => r.warehouse_id))];
  return warehouses.flatMap((warehouseId) => groupInventory(rows.filter((r) => r.warehouse_id === warehouseId && r.stock_class !== "scrap"))
    .filter((g) => g.balW > 0.001)
    .map((g) => ({ ...g, warehouseId, category: stockCategory(g.items[0] ?? { stock_class: "standard", material: g.material }), count: Math.max(0, g.balInC - g.balOutC) })));
}

export function operationalTotals(rows: { kind: string; weight: number; rolling_job_id: string | null; stock_class: string }[]) {
  const operational = rows.filter(isOperationalMovement);
  return {
    count: operational.length,
    inW: operational.filter((r) => r.kind === "import").reduce((sum, r) => sum + Number(r.weight), 0),
    outW: operational.filter((r) => r.kind === "export").reduce((sum, r) => sum + Number(r.weight), 0),
  };
}

export function scrapSnapshot<T extends { scrap_weight: number | string | null }>(jobs: T[]) {
  const rows = jobs.filter(hasRollingScrap);
  return { rows, total: rows.reduce((sum, r) => sum + Number(r.scrap_weight), 0) };
}