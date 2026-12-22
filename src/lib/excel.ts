import * as XLSX from "xlsx";

/**
 * Exports rows to a true `.xlsx` Excel workbook with RTL sheet view for Arabic data.
 */
export function exportToExcel(
  filename: string,
  sheetName: string,
  headers: string[],
  rows: (string | number | boolean | null | undefined)[][],
) {
  const safeSheet = (sheetName || "Sheet1").slice(0, 31);
  const aoa = [headers, ...rows.map((r) => r.map((v) => v ?? ""))];
  const ws = XLSX.utils.aoa_to_sheet(aoa);
  ws["!views"] = [{ rightToLeft: true }];
  // Auto column widths based on max cell length
  ws["!cols"] = headers.map((h, colIdx) => {
    let max = h.length;
    for (const r of rows) {
      const len = String(r[colIdx] ?? "").length;
      if (len > max) max = len;
    }
    return { wch: Math.min(Math.max(max + 4, 12), 45) };
  });
  const wb = XLSX.utils.book_new();
  XLSX.utils.book_append_sheet(wb, ws, safeSheet);
  const cleanName = filename.endsWith(".xlsx") ? filename : `${filename}.xlsx`;
  XLSX.writeFile(wb, cleanName);
}
