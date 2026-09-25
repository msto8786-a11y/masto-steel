import { createFileRoute, Link } from "@tanstack/react-router";
import { Layers, ReceiptText, QrCode, Archive } from "lucide-react";
import { AppShell } from "@/components/AppShell";

export const Route = createFileRoute("/_authenticated/services")({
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
  { to: "/rolling", title: "الدرفلة", desc: "مسح QR وتفصيل الألواح المنتجة", icon: Layers },
  { to: "/invoice", title: "الفوترة", desc: "إصدار فاتورة بترقيم تسلسلي", icon: ReceiptText },
  { to: "/qr", title: "إدارة QR السريعة", desc: "بحث وإعادة طباعة البطاقات", icon: QrCode },
  { to: "/archive", title: "الأرشفة", desc: "أرشفة صور اليوم وترحيلها للتليجرام", icon: Archive },
] as const;

function Services() {
  return (
    <AppShell title="الخدمات" subtitle="الدرفلة · الفوترة · QR" backTo="/dashboard">
      <div className="grid gap-3 sm:grid-cols-3">
        {items.map((i) => (
          <Link
            key={i.to}
            to={i.to}
            className="panel group flex flex-col gap-3 p-5 transition-all hover:border-primary hover:shadow-glow"
          >
            <span className="inline-flex size-12 items-center justify-center rounded-lg bg-secondary text-primary group-hover:bg-primary group-hover:text-primary-foreground">
              <i.icon className="size-6" />
            </span>
            <span className="text-lg font-bold">{i.title}</span>
            <span className="text-sm text-muted-foreground">{i.desc}</span>
          </Link>
        ))}
      </div>
    </AppShell>
  );
}
