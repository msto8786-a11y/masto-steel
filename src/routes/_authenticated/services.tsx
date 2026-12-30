import { createFileRoute, Link } from "@tanstack/react-router";
import { Layers, ReceiptText, QrCode, Archive, History, Recycle, Undo2 } from "lucide-react";
import { useCurrentStaff, type ServiceKey } from "@/lib/session";
import { AppShell } from "@/components/AppShell";
import { requireRoleHome } from "@/lib/role-guard";

export const Route = createFileRoute("/_authenticated/services")({
  beforeLoad: () => requireRoleHome("keeper"),
  head: () => ({
    meta: [
      { title: "الخدمات | مسطو ستيل" },
      { name: "description", content: "خدمات المستودع: الدرفلة، الفوترة، وإدارة رموز QR السريعة." },
      { property: "og:title", content: "الخدمات | مسطو ستيل" },
      { property: "og:description", content: "الدرفلة والفوترة وإدارة QR في مستودع مسطو ستيل." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: Services,
});

const items = [
  { to: "/returns", svc: "all", title: "المرتجعات", desc: "إرجاع صادر من عميل للمخزون", icon: Undo2 },
  { to: "/rolling", svc: "rolling", title: "الدرفلة", desc: "مسح QR وتفصيل الألواح المنتجة", icon: Layers },
  { to: "/rolling-log", svc: "rolling", title: "سجل الدرفلة", desc: "تتبع كل عمليات الدرفلة بالتفصيل", icon: History },
  { to: "/scrap-log", svc: "rolling", title: "سجل الهالك", desc: "هالك الدرفلة حسب الرول والتاريخ", icon: Recycle },
  { to: "/invoices", svc: "invoice", title: "سجل مذكرات الإخراج", desc: "مذكرات الإخراج وتفاصيل المواد والأوزان", icon: History },
  { to: "/invoice", svc: "invoice", title: "مذكرة إخراج", desc: "إصدار مذكرة إخراج بترقيم تسلسلي", icon: ReceiptText },
  { to: "/qr", svc: "qr", title: "إدارة QR السريعة", desc: "بحث وإعادة طباعة البطاقات", icon: QrCode },
  { to: "/archive", svc: "archive", title: "الأرشيف الداخلي", desc: "أرشفة ذكية (WebP) وبحث سريع", icon: Archive },
] as const;

function Services() {
  const { data: staff } = useCurrentStaff();
  const allowed = items.filter((i) => i.svc === "all" || staff?.services.includes(i.svc as ServiceKey));
  return (
    <AppShell title="الخدمات" subtitle={staff?.warehouse?.name ?? "خدمات المستودع"} backTo="/dashboard">
      {allowed.length === 0 ? <div className="panel p-8 text-center text-sm text-muted-foreground">لا توجد خدمات مفعّلة لهذا المستودع.</div> : null}
      <div className="grid grid-cols-2 gap-2 sm:gap-3 lg:grid-cols-3">
        {allowed.map((i) => (
          <Link
            key={i.to}
            to={i.to}
            className="panel masto-tile group flex min-h-24 min-w-0 flex-col items-start gap-3 p-4 transition-all hover:border-primary hover:bg-secondary active:scale-[0.98] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary"
          >
            <span className="inline-flex size-12 shrink-0 items-center justify-center rounded-xl bg-primary/15 text-primary transition-colors group-hover:bg-primary group-hover:text-primary-foreground">
              <i.icon className="size-6" />
            </span>
            <span className="min-w-0">
              <span className="block text-base font-bold leading-6">{i.title}</span>
              <span className="mt-0.5 block text-xs leading-5 text-muted-foreground">{i.desc}</span>
            </span>
          </Link>
        ))}
      </div>
    </AppShell>
  );
}
