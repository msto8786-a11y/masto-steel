import { createFileRoute } from "@tanstack/react-router";
import { AppShell } from "@/components/AppShell";
import { CorrectionDesk } from "@/components/CorrectionDesk";
import { requireRoleHome } from "@/lib/role-guard";
export const Route = createFileRoute("/_authenticated/modifier")({
  beforeLoad: () => requireRoleHome("modifier"),
  head: () => ({ meta: [
    { title: "حساب المعدل | ماستو ستيل" }, { name: "description", content: "تصحيح أخطاء سجلات المستودعات مع حفظ تاريخ التصحيح وحماية الأرصدة." },
    { property: "og:title", content: "حساب المعدل | ماستو ستيل" }, { property: "og:description", content: "تصحيحات موثقة عبر جميع مستودعات ماستو ستيل." },
    { property: "og:type", content: "website" }, { name: "twitter:card", content: "summary_large_image" },
  ] }), component: ModifierPage,
});
function ModifierPage() { return <AppShell title="حساب المعدل" subtitle="تصحيح أخطاء جميع المستودعات مع سجل تدقيق"><CorrectionDesk /></AppShell>; }
