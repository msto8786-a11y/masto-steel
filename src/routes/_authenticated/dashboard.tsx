import { createFileRoute, Link } from "@tanstack/react-router";
import { useQuery } from "@tanstack/react-query";
import { ArrowDownToLine, ArrowUpFromLine, Wrench, Table2, ShieldCheck, Boxes, Archive, Undo2 } from "lucide-react";
import { AppShell } from "@/components/AppShell";
import { supabase } from "@/integrations/supabase/client";
import { useCurrentStaff } from "@/lib/session";
import { isOperationalMovement } from "@/lib/movement-log";
import { requireRoleHome } from "@/lib/role-guard";

export const Route = createFileRoute("/_authenticated/dashboard")({
  beforeLoad: () => requireRoleHome("keeper"),
  head: () => ({
    meta: [
      { title: "لوحة أمين المستودع | ماستو ستيل" },
      { name: "description", content: "الواردات، الصادرات، الخدمات، وسجل الحركات في مستودع ماستو ستيل." },
      { property: "og:title", content: "لوحة أمين المستودع | ماستو ستيل" },
      { property: "og:description", content: "إدارة يومية للواردات والصادرات والخدمات." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: Dashboard,
});

const tiles = [
  {
    to: "/movement/$kind",
    params: { kind: "import" },
    title: "الواردات",
    desc: "تسجيل وارد جديد + QR",
    icon: ArrowDownToLine,
  },
  {
    to: "/movement/$kind",
    params: { kind: "export" },
    title: "الصادرات",
    desc: "تسجيل صادر جديد + QR",
    icon: ArrowUpFromLine,
  },
  { to: "/returns", params: {}, title: "المرتجعات", desc: "إرجاع صادر من عميل للمخزون", icon: Undo2 },
  { to: "/services", params: {}, title: "الخدمات", desc: "الدرفلة، الفوترة، QR", icon: Wrench },
  { to: "/ledger", params: {}, title: "سجل الحركات", desc: "تقرير تفاعلي وتصفية", icon: Table2 },
  { to: "/inventory", params: {}, title: "المخزون", desc: "رصيد المواد مجمّعاً بالتفاصيل", icon: Boxes },
  { to: "/archive", params: {}, title: "الأرشفة", desc: "تصوير وأرشفة وترحيل للتليجرام", icon: Archive, svc: "archive" },
] as const;

function Dashboard() {
  const { data: staff } = useCurrentStaff();

  const { data: stats } = useQuery({
    queryKey: ["today-stats"],
    queryFn: async () => {
      const start = new Date();
      start.setHours(0, 0, 0, 0);
      const { data, error } = await supabase
        .from("movements")
        .select("kind, weight, rolling_job_id, stock_class")
        .is("rolling_job_id", null)
        .neq("stock_class", "scrap")
        .gte("created_at", start.toISOString());
      if (error) throw error;
      const operational = data.filter(isOperationalMovement);
      const imports = operational.filter((m) => m.kind === "import");
      const exports_ = operational.filter((m) => m.kind === "export");
      return {
        importCount: imports.length,
        importWeight: imports.reduce((s, m) => s + Number(m.weight), 0),
        exportCount: exports_.length,
        exportWeight: exports_.reduce((s, m) => s + Number(m.weight), 0),
      };
    },
  });

  return (
    <AppShell title="لوحة التحكم" subtitle={staff?.warehouse?.name ?? "ماستو ستيل"}>
      <div className="mb-5 grid grid-cols-2 gap-3 md:gap-4">
        <div className="panel p-4">
          <p className="text-xs text-muted-foreground">واردات اليوم</p>
          <p className="mt-1 text-2xl font-bold text-primary">{stats?.importCount ?? 0}</p>
          <p className="text-xs text-muted-foreground">{(stats?.importWeight ?? 0).toLocaleString("en-GB")} كغ</p>
        </div>
        <div className="panel p-4">
          <p className="text-xs text-muted-foreground">صادرات اليوم</p>
          <p className="mt-1 text-2xl font-bold text-accent">{stats?.exportCount ?? 0}</p>
          <p className="text-xs text-muted-foreground">{(stats?.exportWeight ?? 0).toLocaleString("en-GB")} كغ</p>
        </div>
      </div>

      <div className="mb-3 grid grid-cols-2 gap-3">
        <Link to="/movement/$kind" params={{ kind: "import" }} className="masto-tile flex min-h-32 flex-col justify-between rounded-2xl bg-primary p-4 text-primary-foreground shadow-lg transition-transform active:scale-[0.97]">
          <ArrowDownToLine className="size-9" />
          <span><span className="block text-lg font-extrabold">وارد جديد</span><span className="text-xs opacity-80">تسجيل + بطاقة QR</span></span>
        </Link>
        <Link to="/movement/$kind" params={{ kind: "export" }} className="masto-tile flex min-h-32 flex-col justify-between rounded-2xl bg-accent p-4 text-accent-foreground shadow-lg transition-transform active:scale-[0.97]">
          <ArrowUpFromLine className="size-9" />
          <span><span className="block text-lg font-extrabold">صادر جديد</span><span className="text-xs opacity-80">حفظ مباشر</span></span>
        </Link>
      </div>

      <div className="grid grid-cols-2 gap-3 lg:grid-cols-3">
        {tiles.filter((t) => !("params" in t && "kind" in t.params)).filter((t) => !("svc" in t) || staff?.services.includes("archive")).map((t) => (
          <Link
            key={t.title}
            to={t.to}
            params={t.params}
            className="panel masto-tile group flex min-h-24 min-w-0 flex-col items-start gap-3 p-4 transition-all hover:border-primary hover:bg-secondary active:scale-[0.98] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary"
          >
            <span className="inline-flex size-12 shrink-0 items-center justify-center rounded-xl bg-primary/15 text-primary transition-colors group-hover:bg-primary group-hover:text-primary-foreground">
              <t.icon className="size-6" />
            </span>
            <span className="min-w-0">
              <span className="block text-base font-bold leading-6">{t.title}</span>
              <span className="mt-0.5 block text-xs leading-5 text-muted-foreground">{t.desc}</span>
            </span>
          </Link>
        ))}
      </div>

      {staff?.role === "admin" ? (
        <Link
          to="/admin"
          className="panel mt-3 flex items-center gap-3 border-primary/50 p-4 text-primary transition-colors hover:bg-secondary"
        >
          <ShieldCheck className="size-5" />
          <span className="font-bold">الانتقال إلى واجهة الإدارة</span>
        </Link>
      ) : null}
    </AppShell>
  );
}
