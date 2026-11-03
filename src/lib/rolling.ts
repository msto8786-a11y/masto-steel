export type RollingRow = { sheet_count: string; length_cm: string; width_cm: string; thickness_mm: string; weight_kg: string };
export const emptyRollingRow: RollingRow = { sheet_count: "", length_cm: "", width_cm: "", thickness_mm: "", weight_kg: "" };

export function rollingTotals(available: number, mode: "full" | "partial", consumed: string, scrap: string, rows: RollingRow[]) {
  const used = mode === "full" ? available : Number(consumed);
  const output = rows.reduce((sum, row) => sum + Number(row.weight_kg || 0), 0);
  const waste = Number(scrap || 0);
  return { used, output, waste, remaining: available - used, difference: used - output - waste };
}

export function validateRolling(available: number, totals: ReturnType<typeof rollingTotals>, rows: RollingRow[]) {
  if (!Number.isFinite(totals.used) || totals.used <= 0 || totals.used > available) return "أدخل وزناً مستخدماً ضمن رصيد الرول";
  if (!Number.isFinite(totals.waste) || totals.waste < 0) return "أدخل وزن هالك صحيحاً";
  if (!rows.length || rows.some((row) => Object.entries(row).some(([key, value]) => key !== "sheet_count" && (!value || !Number.isFinite(Number(value)) || Number(value) <= 0)) || (row.sheet_count !== "" && (!Number.isInteger(Number(row.sheet_count)) || Number(row.sheet_count) <= 0)))) return "أكمل الأبعاد والسماكة ووزن الألواح لكل سطر (العدد اختياري)";
  if (Math.abs(totals.difference) > 0.001) return "وزن الألواح مع الهالك يجب أن يساوي الوزن المستخدم من الرول";
  return null;
}