/** Operational receipts/dispatches only; rolling (including rolled sheet imports & scrap) keeps its own immutable ledger. */
export function isOperationalMovement(row: { kind: string; rolling_job_id: string | null; stock_class: string }) {
  if (row.rolling_job_id !== null || row.stock_class === "scrap") return false;
  if (row.kind === "import" && (row.stock_class === "sheets" || row.stock_class === "sheet")) return false;
  return row.kind === "import" || row.kind === "export";
}

export function hasRollingScrap(row: { scrap_weight: number | string | null }) {
  return Number(row.scrap_weight ?? 0) > 0;
}