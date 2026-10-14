import { FileDown } from "lucide-react";
import { Button } from "@/components/ui/button";

export type Report = { title: string; columns: string[]; rows: string[][]; summary?: string | undefined };

const esc = (v: unknown) => String(v ?? "").replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]!);

/** Splits assistant text into prose and ```report JSON blocks. */
export function splitReports(text: string): { prose: string; reports: Report[] } {
  const reports: Report[] = [];
  const prose = text.replace(/```report\s*([\s\S]*?)```/g, (_, body) => {
    try {
      const r = JSON.parse(body);
      if (r && Array.isArray(r.columns) && Array.isArray(r.rows)) reports.push({ title: String(r.title ?? "تقرير"), columns: r.columns.map(String), rows: r.rows.map((row: unknown[]) => (Array.isArray(row) ? row.map((c) => (c === null || c === "" ? "-" : String(c))) : [])), summary: r.summary ? String(r.summary) : undefined });
    } catch { /* ignore malformed */ }
    return "";
  });
  return { prose: prose.trim(), reports };
}

function reportHtml(r: Report) {
  const date = new Date().toLocaleString("ar-EG");
  return `<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><title>${esc(r.title)}</title>
<style>@page{size:A4;margin:12mm}body{font-family:Tahoma,Arial,sans-serif;color:#111;margin:0;padding:16px}
header{display:flex;justify-content:space-between;align-items:flex-end;border-bottom:3px solid #f97316;padding-bottom:8px;margin-bottom:12px}
h1{font-size:18px;margin:0}.brand{font-weight:800;font-size:20px}.muted{color:#555;font-size:12px}
table{width:100%;border-collapse:collapse;font-size:12px}th{background:#222;color:#fff}th,td{border:1px solid #999;padding:5px 6px;text-align:right}
tr:nth-child(even) td{background:#f3f3f3}.sum{margin-top:10px;font-size:13px}.bar{margin-bottom:12px}@media print{.bar{display:none}}
button{padding:8px 16px;font-size:14px;background:#f97316;color:#fff;border:0;border-radius:6px;cursor:pointer}</style></head><body>
<div class="bar"><button onclick="window.print()">حفظ / طباعة PDF</button></div>
<header><div><div class="brand">MASTO STEEL</div><h1>${esc(r.title)}</h1></div><div class="muted">${esc(date)}</div></header>
<table><thead><tr>${r.columns.map((c) => `<th>${esc(c)}</th>`).join("")}</tr></thead><tbody>
${r.rows.map((row) => `<tr>${r.columns.map((_, i) => `<td>${esc(row[i] ?? "-")}</td>`).join("")}</tr>`).join("")}
</tbody></table>${r.summary ? `<p class="sum">${esc(r.summary)}</p>` : ""}
<script>setTimeout(()=>window.print(),400)</script></body></html>`;
}

export function ReportLink({ report }: { report: Report }) {
  const open = () => {
    const url = URL.createObjectURL(new Blob([reportHtml(report)], { type: "text/html;charset=utf-8" }));
    window.open(url, "_blank");
  };
  return (
    <div className="my-2 flex flex-wrap items-center gap-3 rounded-lg border border-primary/40 bg-primary/10 p-3">
      <FileDown className="size-5 text-primary" />
      <div className="min-w-0 flex-1"><p className="font-bold">{report.title}</p><p className="text-xs text-muted-foreground">{report.rows.length} سطر · تقرير PDF</p></div>
      <Button size="sm" onClick={open}>فتح PDF</Button>
    </div>
  );
}
