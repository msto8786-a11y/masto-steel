import { createFileRoute } from "@tanstack/react-router";
import { AppShell } from "@/components/AppShell";
import { RollingLog } from "@/components/RollingLog";
import { useCurrentStaff } from "@/lib/session";

export const Route = createFileRoute("/_authenticated/rolling-log")({
  head: () => ({
    meta: [
      { title: "سجل الدرفلة | مسطو ستيل" },
      { name: "description", content: "سجل تفصيلي لكل عمليات الدرفلة والألواح المنتجة في مستودعات مسطو ستيل." },
      { property: "og:title", content: "سجل الدرفلة | مسطو ستيل" },
      { property: "og:description", content: "تتبع عمليات الدرفلة والألواح المنتجة بالتفصيل." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: Page,
});

function Page() {
  const { data: staff } = useCurrentStaff();
  return (
    <AppShell title="سجل الدرفلة" subtitle="كل عمليات الدرفلة والألواح المنتجة" backTo="/services">
      <RollingLog showWarehouse={staff?.role === "admin"} />
    </AppShell>
  );
}
