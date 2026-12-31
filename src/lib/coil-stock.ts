import { COIL_CATEGORY, canonicalLedgerMaterial, canonicalSpecKey, displaySpec, inventoryCategory } from "./catalog";
import type { InvRow } from "./inventory";

export type CoilStatus = "full" | "partial";

export interface LiveCoilItem {
  id: string;
  qrCode: string;
  material: string;
  spec: string;
  displaySpec: string;
  thickness: string;
  width: string;
  warehouseId: string | null;
  partyName: string | null;
  createdAt: string;
  notes: string | null;
  originalWeight: number;
  consumedWeight: number;
  remainingWeight: number;
  status: CoilStatus;
  consumptions: InvRow[];
  row: InvRow;
}

export interface LiveCoilGroup {
  key: string;
  material: string;
  spec: string;
  displaySpec: string;
  thickness: string;
  width: string;
  coilCount: number;
  fullCount: number;
  partialCount: number;
  totalRemaining: number;
  totalOriginal: number;
  coils: LiveCoilItem[];
}

export interface CoilStockFilter {
  warehouseId?: string;
  term?: string;
  status?: "all" | CoilStatus;
  thickness?: string;
  width?: string;
  to?: string;
}

const dayEnd = (d?: string) => (d ? new Date(`${d}T23:59:59.999`).getTime() : Infinity);

/** Extracts thickness and width tokens from coil specs like "3×150" or "2.5x125". */
export function parseCoilDimensions(spec: string | null | undefined): { thickness: string; width: string } {
  const s = (spec ?? "").trim();
  if (!s) return { thickness: "", width: "" };
  const m = s.match(/(\d+(?:\.\d+)?)\s*[×xX*]\s*(\d+(?:\.\d+)?)/);
  if (!m) return { thickness: "", width: "" };
  return { thickness: m[1] ?? "", width: m[2] ?? "" };
}

/**
 * Computes live company-owned steel coils (`remainingWeight > 0.001`) grouped by
 * canonical material + specification, excluding depleted coils, scrap, and customer trust coils.
 */
export function buildLiveCoilInventory(
  rows: readonly InvRow[],
  filter: CoilStockFilter = {},
): {
  groups: LiveCoilGroup[];
  coils: LiveCoilItem[];
  totalWeight: number;
  totalCoils: number;
  thicknesses: string[];
  widths: string[];
} {
  const toTs = dayEnd(filter.to);
  const wh = filter.warehouseId ?? "all";

  // 1) Collect all consumption exports per source coil up to `toTs`.
  const consumptionsBySource = new Map<string, InvRow[]>();
  for (const r of rows) {
    if (r.kind !== "export" || !r.source_movement_id) continue;
    if (new Date(r.created_at).getTime() > toTs) continue;
    const list = consumptionsBySource.get(r.source_movement_id);
    if (list) list.push(r);
    else consumptionsBySource.set(r.source_movement_id, [r]);
  }

  // 2) Build all live company-owned coils (before search/status/dim filters so filter facets stay complete).
  const allLiveCoils: LiveCoilItem[] = [];
  for (const r of rows) {
    if (r.kind !== "import") continue;
    if (r.ownership !== "owned") continue;
    if (r.stock_class === "scrap") continue;
    if (inventoryCategory(r) !== COIL_CATEGORY) continue;
    if (wh !== "all" && r.warehouse_id !== wh) continue;
    if (new Date(r.created_at).getTime() > toTs) continue;

    const consumptions = [...(consumptionsBySource.get(r.id) ?? [])].sort(
      (a, b) => new Date(b.created_at).getTime() - new Date(a.created_at).getTime(),
    );
    const originalWeight = Number(r.weight);
    const consumedWeight = consumptions.reduce((s, c) => s + Number(c.weight), 0);
    const remainingWeight = Math.max(0, Math.round((originalWeight - consumedWeight) * 1000) / 1000);
    if (remainingWeight <= 0.001) continue;

    const spec = (r.material_spec ?? "").trim();
    const { thickness, width } = parseCoilDimensions(spec);
    allLiveCoils.push({
      id: r.id,
      qrCode: r.qr_code,
      material: r.material.trim(),
      spec,
      displaySpec: displaySpec(r.material, spec) || spec || "—",
      thickness,
      width,
      warehouseId: r.warehouse_id,
      partyName: r.party_name,
      createdAt: r.created_at,
      notes: r.notes,
      originalWeight,
      consumedWeight,
      remainingWeight,
      status: consumedWeight > 0.001 ? "partial" : "full",
      consumptions,
      row: r,
    });
  }

  // Available facets for thickness & width filters
  const numSort = (a: string, b: string) => Number(a) - Number(b) || a.localeCompare(b, "en");
  const thicknesses = [...new Set(allLiveCoils.map((c) => c.thickness).filter(Boolean))].sort(numSort);
  const widths = [...new Set(allLiveCoils.map((c) => c.width).filter(Boolean))].sort(numSort);

  // 3) Apply user filters (status, thickness, width, multi-word search).
  const statusFilter = filter.status ?? "all";
  const thicknessFilter = filter.thickness && filter.thickness !== "all" ? filter.thickness : "";
  const widthFilter = filter.width && filter.width !== "all" ? filter.width : "";
  const queryTerms = (filter.term ?? "").trim().toLowerCase().split(/\s+/).filter(Boolean);

  const filteredCoils = allLiveCoils
    .filter((c) => {
      if (statusFilter !== "all" && c.status !== statusFilter) return false;
      if (thicknessFilter && c.thickness !== thicknessFilter) return false;
      if (widthFilter && c.width !== widthFilter) return false;
      if (queryTerms.length > 0) {
        const hay = [
          c.qrCode,
          c.material,
          c.spec,
          c.displaySpec,
          c.partyName ?? "",
          c.notes ?? "",
          c.status === "partial" ? "مدرفلة جزئيا جزئياً" : "كاملة",
        ]
          .join(" ")
          .toLowerCase();
        if (!queryTerms.every((t) => hay.includes(t))) return false;
      }
      return true;
    })
    .sort((a, b) => new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime());

  // 4) Group by canonical material + spec for the Accordion view.
  const groupMap = new Map<string, LiveCoilGroup>();
  for (const c of filteredCoils) {
    const key = `${canonicalLedgerMaterial(c.material, "standard")}|${canonicalSpecKey(c.spec)}`;
    let g = groupMap.get(key);
    if (!g) {
      g = {
        key,
        material: c.material,
        spec: c.spec,
        displaySpec: c.displaySpec,
        thickness: c.thickness,
        width: c.width,
        coilCount: 0,
        fullCount: 0,
        partialCount: 0,
        totalRemaining: 0,
        totalOriginal: 0,
        coils: [],
      };
      groupMap.set(key, g);
    }
    g.coilCount += 1;
    if (c.status === "partial") g.partialCount += 1;
    else g.fullCount += 1;
    g.totalRemaining = Math.round((g.totalRemaining + c.remainingWeight) * 1000) / 1000;
    g.totalOriginal = Math.round((g.totalOriginal + c.originalWeight) * 1000) / 1000;
    g.coils.push(c);
  }

  const groups = [...groupMap.values()].sort(
    (a, b) =>
      (Number(a.thickness || 0) - Number(b.thickness || 0)) ||
      (Number(a.width || 0) - Number(b.width || 0)) ||
      b.totalRemaining - a.totalRemaining,
  );

  const totalWeight = Math.round(filteredCoils.reduce((s, c) => s + c.remainingWeight, 0) * 1000) / 1000;

  return {
    groups,
    coils: filteredCoils,
    totalWeight,
    totalCoils: filteredCoils.length,
    thicknesses,
    widths,
  };
}
