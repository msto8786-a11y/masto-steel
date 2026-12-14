import { useEffect, useState } from "react";
import { createFileRoute } from "@tanstack/react-router";
import type { Report } from "@/components/ReportLink";

export const Route = createFileRoute("/report")({
  head: () => ({
    meta: [
      { title: "تقرير PDF | ماستو ستيل" },
      { name: "description", content: "تقرير قابل للحفظ والطباعة بصيغة PDF من مساعد مدير ماستو ستيل." },
      { property: "og:title", content: "تقرير PDF | ماستو ستيل" },
      { property: "og:description", content: "تقرير جاهز للحفظ كـ PDF." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary" },
      { name: "robots", content: "noindex" },
    ],
  }),
  component: ReportPage,
});

const css = `@page{size:A4;margin:12mm}
.rp{background:#fff;color:#111;min-height:100vh;padding:16px;font-family:Tahoma,Arial,sans-serif}
.rp header{display:flex;justify-content:space-between;align-items:flex-end;border-bottom:3px solid #f97316;padding-bottom:8px;margin-bottom:12px}
.rp h1{font-size:18px;margin:0}.rp .brand{font-weight:800;font-size:20px}.rp .muted{color:#555;font-size:12px}
.rp .wrap{overflow-x:auto}.rp table{width:100%;border-collapse:collapse;font-size:12px}
.rp th{background:#222;color:#fff}.rp th,.rp td{border:1px solid #999;padding:5px 6px;text-align:right}
.rp tr:nth-child(even) td{background:#f3f3f3}.rp .bar{display:flex;gap:8px;margin-bottom:12px}
.rp button{padding:10px 18px;font-size:15px;background:#f97316;color:#fff;border:0;border-radius:6px}
.rp button.sec{background:#444}
@media print{.rp .bar{display:none}.rp .wrap{overflow:visible}html,body{background:#fff}}`;

function ReportPage() {
  const [r, setR] = useState<Report | null | undefined>(undefined);
  useEffect(() => {
    try { setR(JSON.parse(localStorage.getItem("masto-report") ?? "null")); } catch { setR(null); }
  }, []);
  if (r === undefined) return null;
  return (
    <div className="rp" dir="rtl">
      <style>{css}</style>
      {!r ? <p>لا يوجد تقرير. ارجع للمساعد واطلب التقرير من جديد.</p> : (
        <>
          <div className="bar">
            <button onClick={() => window.print()}>حفظ PDF / طباعة</button>
            <button className="sec" onClick={() => history.length > 1 ? history.back() : window.close()}>رجوع</button>
          </div>
          <header><div><div className="brand">MASTO STEEL</div><h1>{r.title}</h1></div><div className="muted">{new Date().toLocaleString("en-GB")}</div></header>
          <div className="wrap"><table><thead><tr>{r.columns.map((c, i) => <th key={i}>{c}</th>)}</tr></thead>
            <tbody>{r.rows.map((row, i) => <tr key={i}>{r.columns.map((_, k) => <td key={k}>{row[k] ?? "-"}</td>)}</tr>)}</tbody></table></div>
          {r.summary ? <p style={{ marginTop: 10, fontSize: 13 }}>{r.summary}</p> : null}
          <p className="muted bar" style={{ marginTop: 12 }}>للحفظ: اضغط «حفظ PDF» ثم اختر «حفظ كملف PDF» من نافذة الطباعة.</p>
        </>
      )}
    </div>
  );
}
