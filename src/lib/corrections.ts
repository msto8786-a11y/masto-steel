export const CORRECTION_TABLES = ["movements", "invoices", "invoice_items", "materials", "material_specs", "customer_coil_orders"] as const;
export type CorrectionTable = typeof CORRECTION_TABLES[number];
export const CORRECTION_LABELS: Record<CorrectionTable, string> = { movements: "الوارد والصادر", invoices: "الفواتير", invoice_items: "بنود الفواتير", materials: "المواد", material_specs: "المواصفات", customer_coil_orders: "الأمانات" };
export const CORRECTION_FIELDS: Record<CorrectionTable, readonly [string, string, "text" | "number"][]> = {
  movements: [["weight", "الوزن (كغ)", "number"], ["item_count", "العدد", "number"], ["material", "المادة", "text"], ["material_spec", "المواصفة", "text"], ["party_name", "الطرف", "text"], ["notes", "الملاحظات", "text"]],
  invoices: [["customer_name", "العميل", "text"], ["driver_name", "السائق", "text"], ["vehicle_number", "المركبة", "text"], ["gross_weight", "الوزن الإجمالي (كغ)", "number"], ["net_weight", "الوزن الصافي (كغ)", "number"], ["notes", "الملاحظات", "text"]],
  invoice_items: [["material", "المادة", "text"], ["material_spec", "المواصفة", "text"], ["weight", "الوزن (كغ)", "number"], ["quantity", "العدد", "number"], ["unit_price", "سعر الطن", "number"]],
  materials: [["name", "اسم المادة", "text"]], material_specs: [["name", "المواصفة المحفوظة", "text"]],
  customer_coil_orders: [["owner_name", "صاحب الأمانة", "text"], ["phone", "الهاتف", "text"], ["weight", "الوزن (كغ)", "number"], ["thickness", "السماكة (مم)", "number"], ["width", "العرض (م)", "number"], ["notes", "الملاحظات", "text"], ["recipient", "المستلم", "text"], ["output_notes", "ملاحظة الناتج", "text"]],
};
export function correctionPatch(table: CorrectionTable, draft: Record<string, string>) {
  const patch: Record<string, string | number | null> = {};
  for (const [key, , type] of CORRECTION_FIELDS[table]) {
    if (!(key in draft)) continue;
    const value = draft[key] ?? "";
    if (type === "number" && value !== "" && !Number.isFinite(Number(value))) throw new Error("أدخل رقماً صالحاً");
    patch[key] = type === "number" ? value === "" ? null : Number(value) : value;
  }
  return patch;
}
