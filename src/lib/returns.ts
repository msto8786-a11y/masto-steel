export const RETURN_REASONS = {
  damaged: "تالف",
  wrong_size: "خطأ مقاس",
  surplus: "فائض طلب",
  spec_rejected: "رفض مواصفة",
} as const;
export type ReturnReason = keyof typeof RETURN_REASONS;

/** Weight still returnable for an export, never below zero (kg, 3 decimals). */
export function remainingReturnable(exportWeight: number, returned: readonly number[]): number {
  const left = exportWeight - returned.reduce((s, w) => s + w, 0);
  return Math.max(0, Math.round(left * 1000) / 1000);
}

export function canReturn(exportWeight: number, returned: readonly number[], weight: number): boolean {
  return weight > 0 && weight <= remainingReturnable(exportWeight, returned) + 0.0005;
}
