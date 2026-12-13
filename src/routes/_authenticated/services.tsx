import { createFileRoute, Link } from "@tanstack/react-router";
import { Layers, ReceiptText, QrCode, Archive, History, Recycle } from "lucide-react";
import { useCurrentStaff, type ServiceKey } from "@/lib/session";
import { AppShell } from "@/components/AppShell";
import { requireRoleHome } from "@/lib/role-guard";

export const Route = createFileRoute("/_authenticated/services")({
  beforeLoad: () => requireRoleHome("keeper"),
  head: () => ({
    meta: [
      { title: "الخدمات | ماستو ستيل" },
      { name: "description", content: "خدمات المستودع: الدرفلة، الفوترة، وإدارة رموز QR السريعة." },
      { property: "og:title", content: "الخدمات | ماستو ستيل" },
      { property: "og:description", content: "الدرفلة والفوترة وإدارة QR في مستودع ماستو ستيل." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: Services,
});

const items = [
  { to: "/customer-coils", svc: "rolling", title: "أمانات التفريد", desc: "استلام وتفريد وتسليم رولات العملاء", icon: Layers },
  { to: "/rolling", svc: "rolling", title: "الدرفلة", desc: "مسح QR وتفصيل الألواح المنتجة", icon: Layers },
  { to: "/rolling-log", svc: "rolling", title: "سجل الدرفلة", desc: "تتبع كل عمليات الدرفلة بالتفصيل", icon: History },
  { to: "/scrap-log", svc: "rolling", title: "سجل الهالك", desc: "هالك الدرفلة حسب الرول والتاريخ", icon: Recycle },
  { to: "/invoices", svc: "invoice", title: "سجل الفواتير", desc: "الفواتير وتفاصيل المواد والأوزان", icon: History },
  { to: "/invoice", svc: "invoice", title: "الفوترة", desc: "إصدار فاتورة بترقيم تسلسلي", icon: ReceiptText },
  { to: "/qr", svc: "qr", title: "إدارة QR السريعة", desc: "بحث وإعادة طباعة البطاقات", icon: QrCode },
  { to: "/archive", svc: "archive", title: "الأرشفة", desc: "أرشفة صور اليوم وترحيلها للتليجرام", icon: Archive },
] as const;

function Services() {
  const { data: staff } = useCurrentStaff();
  const allowed = items.filter((i) => staff?.services.includes(i.svc as ServiceKey));
  return (
    <AppShell title="الخدمات" subtitle={staff?.warehouse?.name ?? "خدمات المستودع"} backTo="/dashboard">
      {allowed.length === 0 ? <div className="panel p-8 text-center text-sm text-muted-foreground">لا توجد خدمات مفعّلة لهذا المستودع.</div> : null}
      <div className="grid grid-cols-2 gap-2 sm:gap-3 lg:grid-cols-3">
        {allowed.map((i) => (
          <Link
            key={i.to}
            to={i.to}
            className="panel group flex min-h-16 min-w-0 items-center gap-2 p-3 transition-colors hover:border-primary hover:bg-secondary focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary sm:gap-3 sm:p-4"
          >
            <span className="inline-flex size-8 shrink-0 items-center justify-center rounded-md bg-secondary text-primary transition-colors group-hover:bg-primary group-hover:text-primary-foreground sm:size-10">
              <i.icon className="size-4 sm:size-5" />
            </span>
            <span className="min-w-0">
              <span className="block text-sm font-bold leading-5 sm:text-base">{i.title}</span>
              <span className="hidden text-xs text-muted-foreground sm:mt-1 sm:block">{i.desc}</span>
            </span>
          </Link>
        ))}
      </div>
    </AppShell>
  );
}
