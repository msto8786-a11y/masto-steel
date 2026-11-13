/** Operational receipts/dispatches only; rolling keeps its own immutable ledger. */
export function isOperationalMovement(row: { kind: string; rolling_job_id: string | null; stock_class: string }) {
  return (row.kind === "import" || row.kind === "export") && row.rolling_job_id === null && row.stock_class !== "scrap";
}

export function hasRollingScrap(row: { scrap_weight: number | string | null }) {
  return Number(row.scrap_weight ?? 0) > 0;
}