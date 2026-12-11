export type CustomerSheet = { length: number; weight: number; count: number };
export function validateCustomerFlatten(weight: number, sheets: CustomerSheet[], scrap: number) {
  if (!Number.isFinite(weight) || weight <= 0 || !sheets.length) return "أدخل الألواح الناتجة";
  if (sheets.some(s => !Number.isFinite(s.length) || s.length <= 0 || !Number.isFinite(s.weight) || s.weight <= 0 || !Number.isInteger(s.count) || s.count < 0)) return "تحقق من أطوال وأوزان وعدد الألواح";
  if (!Number.isFinite(scrap) || scrap < 0) return "وزن الهالك غير صالح";
  if (Math.abs(sheets.reduce((a,s) => a+s.weight,0)+scrap-weight)>0.001) return "وزن الألواح والهالك يجب أن يساوي وزن الرول";
  return null;
}
export const customerStatus = { received: "داخل المستودع", ready: "داخل المستودع (مفرد)", delivered: "تم الإخراج" };
export const customerOwnerList = (rows: { owner_name: string }[]) =>
  [...new Set(rows.map((r) => r.owner_name.trim()).filter(Boolean))].sort((a, b) => a.localeCompare(b, "ar"));
export const customerOwners = customerOwnerList;

export function customerEventLabel(action: string) { return ({ received: "استلام الأمانة", flattened: "درفلة الأمانة", delivered: "تسجيل الناتج والإخراج", verified: "تأكيد متابعة", corrected: "تصحيح الأمانة" } as Record<string, string>)[action] ?? action; }
