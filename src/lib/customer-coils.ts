export type CustomerSheet = { length: number; weight: number; count: number };
export function validateCustomerFlatten(weight: number, sheets: CustomerSheet[], scrap: number) {
  if (!Number.isFinite(weight) || weight <= 0 || !sheets.length) return "أدخل الألواح الناتجة";
  if (sheets.some(s => !Number.isFinite(s.length) || s.length <= 0 || !Number.isFinite(s.weight) || s.weight <= 0 || !Number.isInteger(s.count) || s.count < 0)) return "تحقق من أطوال وأوزان وعدد الألواح";
  if (!Number.isFinite(scrap) || scrap < 0) return "وزن الهالك غير صالح";
  if (Math.abs(sheets.reduce((a,s) => a+s.weight,0)+scrap-weight)>0.001) return "وزن الألواح والهالك يجب أن يساوي وزن الرول";
  return null;
}
export const customerStatus = { received: "رول مستلم", ready: "جاهز للتسليم", delivered: "تم التسليم" };