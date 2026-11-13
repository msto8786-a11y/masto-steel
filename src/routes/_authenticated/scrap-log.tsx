import { createFileRoute } from "@tanstack/react-router";
import { AppShell } from "@/components/AppShell";
import { ScrapLog } from "@/components/ScrapLog";

export const Route = createFileRoute("/_authenticated/scrap-log")({
  head: () => ({ meta: [
    { title: "سجل الهالك | ماستو ستيل" },
    { name: "description", content: "هالك عمليات درفلة الرول في مستودعات ماستو ستيل حسب الرمز والتاريخ." },
    { property: "og:title", content: "سجل الهالك | ماستو ستيل" },
    { property: "og:description", content: "تفاصيل وزن الهالك وملاحظاته لكل رول مدرفل." },
    { property: "og:type", content: "website" },
    { name: "twitter:card", content: "summary_large_image" },
  ] }),
  component: () => <AppShell title="سجل الهالك" backTo="/services"><ScrapLog showWarehouse /></AppShell>,
});
