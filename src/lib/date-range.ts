/** Local-day range helpers shared by every date-range filter. Empty bounds are open. */
export function todayInput(d = new Date()): string {
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, "0");
  const day = String(d.getDate()).padStart(2, "0");
  return `${y}-${m}-${day}`;
}
export function rangeStartIso(from: string): string | null {
  return from ? new Date(`${from}T00:00:00`).toISOString() : null;
}
export function rangeEndIso(to: string): string | null {
  return to ? new Date(`${to}T23:59:59.999`).toISOString() : null;
}
export function inDateRange(iso: string, from: string, to: string): boolean {
  const t = new Date(iso).getTime();
  const s = rangeStartIso(from);
  const e = rangeEndIso(to);
  if (s && t < new Date(s).getTime()) return false;
  if (e && t > new Date(e).getTime()) return false;
  return true;
}
