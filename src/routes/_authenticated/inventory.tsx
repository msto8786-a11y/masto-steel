import { createFileRoute } from "@tanstack/react-router";
import { AppShell } from "@/components/AppShell";
import { Inventory } from "@/components/Inventory";

export const Route = createFileRoute("/_authenticated/inventory")({
  head: () => ({
    meta: [
      { title: "المخزون | مسطو ستيل" },
      { name: "description", content: "رصيد المواد في مستودع مسطو ستيل مجمّعاً حسب المادة والمواصفة والملكية." },
      { property: "og:title", content: "المخزون | مسطو ستيل" },
      { property: "og:description", content: "عرض تفصيلي ومجمّع لمواد المستودع." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: () => (
    <AppShell title="المخزون" subtitle="الأرصدة الفعلية حسب الصنف والمواصفة" backTo="/dashboard">
      <Inventory />
    </AppShell>
  ),
});
