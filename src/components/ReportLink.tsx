import { FileDown } from "lucide-react";
import { Button } from "@/components/ui/button";

export type Report = { title: string; columns: string[]; rows: string[][]; summary?: string | undefined };

const cell = (c: unknown) => (c === null || c === undefined || c === "" ? "-" : String(c));

/** Splits assistant text into prose and reports (```report JSON blocks, or Markdown tables as fallback). */
export function splitReports(text: string): { prose: string; reports: Report[] } {
  const reports: Report[] = [];
  let prose = text.replace(/```(?:report|json)?\s*(\{[\s\S]*?\})\s*```/g, (all, body) => {
    try {
      const r = JSON.parse(body);
      if (r && Array.isArray(r.columns) && Array.isArray(r.rows)) {
        reports.push({ title: String(r.title ?? "تقرير"), columns: r.columns.map(String), rows: r.rows.map((row: unknown) => (Array.isArray(row) ? row.map(cell) : [])), summary: r.summary ? String(r.summary) : undefined });
        return "";
      }
    } catch { /* not a report */ }
    return all;
  });
  // Markdown table fallback
  prose = prose.replace(/((?:^\|.*\|[ \t]*\n?){3,})/gm, (block) => {
    const lines = block.trim().split("\n").map((l) => l.trim().replace(/^\||\|$/g, "").split("|").map((c) => c.trim()));
    const [head, sep] = lines;
    if (!head || !sep || lines.length < 3 || !sep.every((c) => /^:?-{2,}:?$/.test(c))) return block;
    reports.push({ title: "تقرير", columns: head, rows: lines.slice(2).map((r) => r.map(cell)) });
    return "";
  });
  return { prose: prose.trim(), reports };
}

export function ReportLink({ report }: { report: Report }) {
  const open = () => {
    localStorage.setItem("masto-report", JSON.stringify(report));
    const w = window.open("/report", "_blank");
    if (!w) window.location.href = "/report";
  };
  return (
    <div className="my-2 flex flex-wrap items-center gap-3 rounded-lg border border-primary/40 bg-primary/10 p-3">
      <FileDown className="size-5 text-primary" />
      <div className="min-w-0 flex-1"><p className="font-bold">{report.title}</p><p className="text-xs text-muted-foreground">{report.rows.length} سطر · تقرير PDF</p></div>
      <Button size="sm" onClick={open}>فتح PDF</Button>
    </div>
  );
}
