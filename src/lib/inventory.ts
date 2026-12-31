import { canonicalLedgerMaterial, canonicalSpecKey, inventoryCategory } from "./catalog";

export type InvRow = {
  id: string;
  created_at: string;
  kind: "import" | "export";
  ownership: "owned" | "trust";
  weight: number;
  material: string;
  material_spec: string | null;
  party_name: string | null;
  qr_code: string;
  warehouse_id: string | null;
  stock_class: string;
  item_count: number;
  notes: string | null;
  rolling_job_id: string | null;
  source_movement_id: string | null;
};

export type InvGroup = {
  key: string;
  material: string;
  spec: string;
  ownership: string;
  owner: string;
  /** imports counted inside the selected period */
  inW: number;
  outW: number;
  inC: number;
  outC: number;
  /** balance carried up to the end of the selected period */
  balW: number;
  balInC: number;
  balOutC: number;
  items: InvRow[];
};

const dayStart = (d: string) => (d ? new Date(`${d}T00:00:00`).getTime() : -Infinity);
const dayEnd = (d: string) => (d ? new Date(`${d}T23:59:59.999`).getTime() : Infinity);

/**
 * Groups movements by canonical material + spec + ownership + stock_class.
 * `from`/`to` limit the import/export columns to the selected period, while the
 * balance always reflects everything carried up to the last day of that period.
 */
export function groupInventory(
  rows: InvRow[],
  opts: { cls?: string; category?: string; wh?: string; own?: string; term?: string; from?: string; to?: string } = {},
): InvGroup[] {
  const { cls, category = "all", wh = "all", own = "all", term = "", from = "", to = "" } = opts;
  const normalizedCategory =
    category === "رول حديد"
      ? "رول"
      : category === "لوح حديد"
        ? "لوح"
        : category === "جسر"
          ? "جسر عادي"
          : category === "بروفيل"
            ? "بروفايل"
            : category;
  const fromTs = dayStart(from);
  const toTs = dayEnd(to);
  const map = new Map<string, InvGroup>();
  const used = new Map<string, number>();

  for (const r of rows) {
    if (r.kind !== "export" || !r.source_movement_id) continue;
    if (new Date(r.created_at).getTime() > toTs) continue;
    used.set(r.source_movement_id, (used.get(r.source_movement_id) ?? 0) + Number(r.weight));
  }
  const depleted = new Set(
    rows
      .filter(
        (r) =>
          r.kind === "import" &&
          r.stock_class === "standard" &&
          used.has(r.id) &&
          Number(r.weight) - (used.get(r.id) ?? 0) <= 0.001,
      )
      .map((r) => r.id),
  );

  for (const r of rows) {
    if (r.ownership !== "owned") continue;
    if (r.stock_class === "scrap") continue;
    if (cls && r.stock_class !== cls) continue;
    if (normalizedCategory !== "all" && inventoryCategory(r) !== normalizedCategory) continue;
    if (depleted.has(r.id) || (r.source_movement_id && depleted.has(r.source_movement_id))) continue;
    if (wh !== "all" && r.warehouse_id !== wh) continue;
    const ts = new Date(r.created_at).getTime();
    if (ts > toTs) continue; // movement happened after the period ends

    const owner = "";
    const canonMat = canonicalLedgerMaterial(r.material, r.stock_class);
    const canonSpec = canonicalSpecKey(r.material_spec);
    const key = [canonMat, canonSpec, r.ownership, owner, r.stock_class].join("|");
    let g = map.get(key);
    if (!g) {
      g = {
        key,
        material: r.material,
        spec: r.material_spec ?? "",
        ownership: r.ownership,
        owner,
        inW: 0,
        outW: 0,
        inC: 0,
        outC: 0,
        balW: 0,
        balInC: 0,
        balOutC: 0,
        items: [],
      };
      map.set(key, g);
    }

    const w = Number(r.weight);
    const c = r.item_count ?? 0;
    if (r.kind === "import") {
      g.balW += w;
      g.balInC += c;
    } else {
      g.balW -= w;
      g.balOutC += c;
    }

    if (ts >= fromTs) {
      if (r.kind === "import") {
        g.inW += w;
        g.inC += c;
      } else {
        g.outW += w;
        g.outC += c;
      }
      g.items.push(r);
    }
  }

  const t = term.trim().toLowerCase();
  return [...map.values()]
    .filter((g) => own === "all" || g.ownership === own)
    .filter((g) => g.items.length > 0 || Math.abs(g.balW) > 0.001)
    .filter((g) => !t || [g.material, g.spec, g.owner].some((v) => v.toLowerCase().includes(t)))
    .sort((a, b) => a.material.localeCompare(b.material, "ar"));
}

/** Average weight of one piece for a stock line, or null when it was never counted. */
export function avgPieceWeight(inW: number, inC: number): number | null {
  if (!(inC > 0) || !(inW > 0)) return null;
  return inW / inC;
}

/** Weight implied by a piece count, rounded to 2 decimals, or null when unknown. */
export function suggestedWeight(count: string | number, avg: number | null): number | null {
  const n = Math.floor(Number(count));
  if (avg === null || !Number.isFinite(n) || n <= 0) return null;
  return Math.round(avg * n * 100) / 100;
}

export type InvPiece = { row: InvRow; used: number; remaining: number };

/** Splits a stock card into the incoming pieces it holds and the exports taken from it. */
export function cardBreakdown(g: InvGroup) {
  const imports = g.items.filter((r) => r.kind === "import");
  const exports = g.items.filter((r) => r.kind === "export");
  const pieces: InvPiece[] = imports.map((row) => {
    const used = exports.filter((e) => e.source_movement_id === row.id).reduce((s, e) => s + Number(e.weight), 0);
    return { row, used, remaining: Math.max(0, Number(row.weight) - used) };
  });
  const totalIn = imports.reduce((s, r) => s + Number(r.weight), 0);
  const totalOut = exports.reduce((s, r) => s + Number(r.weight), 0);
  return { pieces, exports, totalIn, totalOut, balance: totalIn - totalOut };
}
