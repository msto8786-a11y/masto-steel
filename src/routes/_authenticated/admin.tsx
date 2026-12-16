import { useState } from "react";
import { createFileRoute } from "@tanstack/react-router";
import { AppShell } from "@/components/AppShell";
import { Button } from "@/components/ui/button";
import { ArchiveBotCard, TelegramLinkCard } from "@/components/AdminExtras";
import { StaffManager, WarehousesManager } from "@/components/AdminWarehouses";
import { MaterialsManager } from "@/components/MaterialsManager";
import { PrintersManager } from "@/components/AdminPrinters";
import { WarehouseBotsManager } from "@/components/AdminBots";
import { requireRoleHome } from "@/lib/role-guard";
export const Route = createFileRoute("/_authenticated/admin")({
  beforeLoad: () => requireRoleHome("admin"),
  head: () => ({ meta: [
    { title: "واجهة الإدارة | مسطو ستيل" }, { name: "description", content: "الإدارة المركزية للمستودعات والحسابات والمواد والمواصفات وبوت تيليجرام." },
    { property: "og:title", content: "واجهة الإدارة | مسطو ستيل" }, { property: "og:description", content: "إدارة فروع مسطو ستيل وحساباتها وخدمات تيليجرام." },
    { property: "og:type", content: "website" }, { name: "twitter:card", content: "summary_large_image" },
  ] }), component: AdminPage,
});
function AdminPage() {
  const [tab, setTab] = useState("warehouses");
  return <AppShell title="واجهة الإدارة" subtitle="الإدارة المركزية لجميع الفروع">
    <div className="mb-5 grid grid-cols-2 gap-2 md:grid-cols-5">
      {[["warehouses", "المستودعات"], ["staff", "الحسابات"], ["materials", "المواد والمواصفات"], ["printers", "الطابعات والفاتورة"], ["telegram", "بوت تيليجرام"]].map(([key, label]) => <Button key={key} className="h-auto min-h-12 whitespace-normal" variant={tab === key ? "default" : "secondary"} onClick={() => setTab(key ?? "warehouses")}>{label}</Button>)}
    </div>
    {tab === "warehouses" ? <WarehousesManager /> : tab === "staff" ? <StaffManager /> : tab === "materials" ? <MaterialsManager /> : tab === "printers" ? <PrintersManager /> : <div className="space-y-6"><WarehouseBotsManager /><div><h3 className="mb-2 text-sm font-bold text-muted-foreground">البوت العام — يُستخدم للمستودعات التي ليس لها بوت خاص</h3><div className="grid gap-4 md:grid-cols-2"><TelegramLinkCard /><ArchiveBotCard /></div></div></div>}
  </AppShell>;
}
