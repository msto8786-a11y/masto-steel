import { createFileRoute } from "@tanstack/react-router";
import { AppShell } from "@/components/AppShell";
import { Inventory } from "@/components/Inventory";

export const Route = createFileRoute("/_authenticated/inventory")({
  head: () => ({
    meta: [
      { title: "المخزون | ماستو ستيل" },
      { name: "description", content: "رصيد المواد في مستودع ماستو ستيل مجمّعاً حسب المادة والمواصفة والملكية." },
      { property: "og:title", content: "المخزون | ماستو ستيل" },
      { property: "og:description", content: "عرض تفصيلي ومجمّع لمواد المستودع." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: () => (
    <AppShell title="المخزون" subtitle="المواد المتشابهة مجمّعة — اضغط للتفاصيل" backTo="/dashboard">
      <Inventory />
    </AppShell>
  ),
});
