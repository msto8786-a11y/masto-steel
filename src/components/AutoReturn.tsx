import { useEffect, useState } from "react";
import { Link, useNavigate } from "@tanstack/react-router";
import { CheckCircle2 } from "lucide-react";

export function AutoReturn({ active, seconds = 6 }: { active: boolean; seconds?: number }) {
  const navigate = useNavigate();
  const [left, setLeft] = useState(seconds);

  useEffect(() => {
    if (!active) return;
    setLeft(seconds);
    const t = setInterval(() => setLeft((l) => l - 1), 1000);
    return () => clearInterval(t);
  }, [active, seconds]);

  useEffect(() => {
    if (active && left <= 0) navigate({ to: "/dashboard" });
  }, [active, left, navigate]);

  if (!active) return null;

  return (
    <div className="no-print flex items-center justify-between gap-3 rounded-md border border-success/40 bg-success/10 px-3 py-2 text-sm">
      <span className="flex items-center gap-2 font-semibold">
        <CheckCircle2 className="size-4 text-success" />
        تمت العملية بنجاح — العودة للواجهة الرئيسية خلال {left} ثوانٍ
      </span>
      <Link to="/dashboard" className="shrink-0 font-bold text-primary underline underline-offset-4">
        العودة الآن
      </Link>
    </div>
  );
}
