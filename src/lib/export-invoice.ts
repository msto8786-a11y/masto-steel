export type InvoiceCandidate = { type: string; invoice: string | null; party: string; weight: number | null };

/** Only dispatches that have not been invoiced yet can be gathered into an invoice. */
export function canInvoice(row: Pick<InvoiceCandidate, "type" | "invoice">): boolean {
  return row.type === "صادر" && !row.invoice;
}

/** Pre-fills the customer only when every selected dispatch names the same one. */
export function sharedCustomer(rows: readonly Pick<InvoiceCandidate, "party">[]): string {
  const names = new Set(rows.map((r) => r.party.trim()));
  const [only] = [...names];
  return names.size === 1 && only && only !== "—" ? only : "";
}

export function selectionWeight(rows: readonly Pick<InvoiceCandidate, "weight">[]): number {
  return Math.round(rows.reduce((sum, r) => sum + (r.weight ?? 0), 0) * 1000) / 1000;
}
