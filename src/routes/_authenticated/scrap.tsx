import { createFileRoute } from "@tanstack/react-router";
import { AppShell } from "@/components/AppShell";
import { Inventory } from "@/components/Inventory";
import { useCurrentStaff } from "@/lib/session";

export const Route = createFileRoute("/_authenticated/scrap")({
  head: () => ({ meta: [
    { title: "الهالك | ماستو ستيل" },
    { name: "description", content: "رصيد الهالك الناتج عن الدرفلة حسب المادة والملكية والمستودع." },
    { property: "og:title", content: "الهالك | ماستو ستيل" },
    { property: "og:description", content: "تتبع أوزان الهالك وأكوادها وملاحظاتها في مستودعات ماستو ستيل." },
    { property: "og:type", content: "website" },
    { name: "twitter:card", content: "summary_large_image" },
  ] }),
  component: ScrapPage,
});

function ScrapPage() {
  const { data: staff } = useCurrentStaff();
  return <AppShell title="الهالك" subtitle={staff?.warehouse?.name ?? "كل المستودعات"} backTo="/services">
    <Inventory stockClass="scrap" showWarehouse={staff?.role === "admin"} />
  </AppShell>;
}