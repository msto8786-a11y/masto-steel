import QRCode from "react-qr-code";
import { Printer } from "lucide-react";
import { Button } from "@/components/ui/button";

export type TicketLine = { label: string; value: string };

export function QrTicket({
  code,
  title,
  lines,
}: {
  code: string;
  title: string;
  lines: TicketLine[];
}) {
  function printTicket() {
    const escape = (value: string) => value.replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c] ?? c);
    const html = `<!doctype html><html dir="rtl" lang="ar"><head><meta charset="utf-8" />
      <title>${escape(code)}</title>
      <style>
        @page { size: 80mm auto; margin: 3mm; }
        body { font-family: "Cairo", Arial, sans-serif; color:#000; width:74mm; }
        h2 { font-size:14px; margin:0 0 2mm; text-align:center; }
        .code { text-align:center; font-weight:700; font-size:15px; margin:2mm 0; letter-spacing:1px; }
        table { width:100%; font-size:12px; border-collapse:collapse; }
        td { padding:1mm 0; border-bottom:1px dashed #999; }
        td:last-child { text-align:left; font-weight:600; }
        .qr { text-align:center; margin:2mm 0; }
      </style></head><body>
      <h2>MASTO STEEL — ماستو ستيل</h2>
      <div class="qr">${document.getElementById(`qr-${code}`)?.innerHTML ?? ""}</div>
      <div class="code">${escape(code)}</div>
      <table>${lines.map((l) => `<tr><td>${escape(l.label)}</td><td>${escape(l.value)}</td></tr>`).join("")}</table>
      <p style="text-align:center;font-size:11px;margin-top:3mm">${escape(title)}</p>
      <script>window.onload = () => { window.print(); setTimeout(() => window.close(), 400); };</script>
      </body></html>`;
    const w = window.open("", "_blank", "width=420,height=640");
    if (!w) return;
    w.document.write(html);
    w.document.close();
  }

  return (
    <div className="panel print-sheet p-4">
      <p className="text-center text-xs text-muted-foreground">{title}</p>
      <div id={`qr-${code}`} className="mx-auto my-3 w-fit rounded-md bg-white p-3">
        <QRCode value={code} size={132} />
      </div>
      <p className="text-center text-lg font-bold tracking-widest text-primary">{code}</p>
      <dl className="mt-3 space-y-1.5 text-sm">
        {lines.map((l) => (
          <div key={l.label} className="flex justify-between gap-3 border-b border-dashed border-border pb-1">
            <dt className="text-muted-foreground">{l.label}</dt>
            <dd className="font-semibold">{l.value}</dd>
          </div>
        ))}
      </dl>
      <Button className="mt-4 w-full gap-2 no-print" onClick={printTicket}>
        <Printer className="size-4" />
        طباعة على الطابعة الحرارية
      </Button>
    </div>
  );
}
