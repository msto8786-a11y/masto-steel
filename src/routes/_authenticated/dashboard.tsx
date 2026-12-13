import { createFileRoute, Link } from "@tanstack/react-router";
import { useQuery } from "@tanstack/react-query";
import { ArrowDownToLine, ArrowUpFromLine, Wrench, Table2, ShieldCheck, Boxes, Archive } from "lucide-react";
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
          <p className="text-xs text-muted-foreground">{(stats?.importWeight ?? 0).toLocaleString("ar-EG")} كغ</p>
        </div>
        <div className="panel p-4">
          <p className="text-xs text-muted-foreground">صادرات اليوم</p>
          <p className="mt-1 text-2xl font-bold text-accent">{stats?.exportCount ?? 0}</p>
          <p className="text-xs text-muted-foreground">{(stats?.exportWeight ?? 0).toLocaleString("ar-EG")} كغ</p>
        </div>
      </div>

      <div className="grid grid-cols-2 gap-2 sm:gap-3 lg:grid-cols-3">
        {tiles.filter((t) => !("svc" in t) || staff?.services.includes("archive")).map((t) => (
          <Link
            key={t.title}
            to={t.to}
            params={t.params}
            className="panel group flex min-h-16 min-w-0 items-center gap-2 p-3 transition-colors hover:border-primary hover:bg-secondary focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary sm:gap-3 sm:p-4"
          >
            <span className="inline-flex size-8 shrink-0 items-center justify-center rounded-md bg-secondary text-primary transition-colors group-hover:bg-primary group-hover:text-primary-foreground sm:size-10">
              <t.icon className="size-4 sm:size-5" />
            </span>
            <span className="min-w-0">
              <span className="block text-sm font-bold leading-5 sm:text-base">{t.title}</span>
              <span className="hidden text-xs text-muted-foreground sm:mt-1 sm:block">{t.desc}</span>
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
