import { useState } from "react";
import { createFileRoute, Link } from "@tanstack/react-router";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Loader2, Pencil, Save, ShieldAlert, Trash2, X, LayoutDashboard } from "lucide-react";
import { AppShell } from "@/components/AppShell";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { supabase } from "@/integrations/supabase/client";
import { useCurrentStaff } from "@/lib/session";
import { Inventory } from "@/components/Inventory";
import { AdminChecks, ArchiveBotCard, TelegramLinkCard } from "@/components/AdminExtras";
import { InventoryReport, StaffManager, WarehousesManager } from "@/components/AdminWarehouses";
import { RollingLog } from "@/components/RollingLog";
import { MaterialsManager } from "@/components/MaterialsManager";

export const Route = createFileRoute("/_authenticated/admin")({
  head: () => ({
    meta: [
      { title: "واجهة الإدارة | ماستو ستيل" },
      { name: "description", content: "تعديل وحذف سجلات الحركات والفواتير في ماستو ستيل مع سجل تدقيق كامل للتعديلات." },
      { property: "og:title", content: "واجهة الإدارة | ماستو ستيل" },
      { property: "og:description", content: "تحكم كامل بالسجلات وسجل تدقيق للتعديلات." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: AdminPage,
});

type Tab = "movements" | "invoices" | "audit" | "inventory" | "report" | "warehouses" | "staff" | "rolling" | "checks" | "telegram" | "materials";

function AdminPage() {
  const { data: staff, isLoading: staffLoading } = useCurrentStaff();
  const [tab, setTab] = useState<Tab>("report");
  const queryClient = useQueryClient();
  const [editing, setEditing] = useState<string | null>(null);
  const [draft, setDraft] = useState<Record<string, string>>({});
  const [error, setError] = useState<string | null>(null);

  const isAdmin = staff?.role === "admin";

  const movements = useQuery({
    queryKey: ["admin-movements"],
    enabled: isAdmin && tab === "movements",
    queryFn: async () => {
      const { data, error: err } = await supabase
        .from("movements")
        .select("id, created_at, kind, ownership, material, material_spec, weight, party_name, qr_code, notes")
        .order("created_at", { ascending: false })
        .limit(200);
      if (err) throw err;
      return data;
    },
  });

  const invoices = useQuery({
    queryKey: ["admin-invoices"],
    enabled: isAdmin && tab === "invoices",
    queryFn: async () => {
      const { data, error: err } = await supabase
        .from("invoices")
        .select("id, created_at, invoice_number, customer_name, driver_name, vehicle_number, gross_weight, net_weight, total")
        .order("created_at", { ascending: false })
        .limit(200);
      if (err) throw err;
      return data;
    },
  });

  const audit = useQuery({
    queryKey: ["admin-audit"],
    enabled: isAdmin && tab === "audit",
    queryFn: async () => {
      const { data, error: err } = await supabase
        .from("audit_logs")
        .select("id, created_at, actor_name, action, table_name, record_id, old_data, new_data")
        .order("created_at", { ascending: false })
        .limit(200);
      if (err) throw err;
      return data;
    },
  });

  async function logAudit(action: string, table: string, recordId: string, oldData: unknown, newData: unknown) {
    if (!staff) return;
    await supabase.from("audit_logs").insert({
      actor_id: staff.id,
      actor_name: staff.name,
      action,
      table_name: table,
      record_id: recordId,
      old_data: oldData as never,
      new_data: newData as never,
    });
  }

  const updateRow = useMutation({
    mutationFn: async ({
      table,
      row,
    }: {
      table: "movements" | "invoices";
      row: { id: string } & Record<string, unknown>;
    }) => {
      const id = row.id;
      const patch: Record<string, unknown> = {};
      for (const [k, v] of Object.entries(draft)) {
        patch[k] = v === "" ? null : ["weight", "gross_weight", "net_weight", "total"].includes(k) ? Number(v) : v;
      }
      const builder =
        table === "movements"
          ? supabase.from("movements").update(patch as never)
          : supabase.from("invoices").update(patch as never);
      const { error: err } = await builder.eq("id", id);
      if (err) throw err;
      await logAudit("update", table, id, row, patch);
    },
    onSuccess: () => {
      setEditing(null);
      setDraft({});
      queryClient.invalidateQueries({ queryKey: ["admin-movements"] });
      queryClient.invalidateQueries({ queryKey: ["admin-invoices"] });
      queryClient.invalidateQueries({ queryKey: ["ledger"] });
    },
    onError: (e: Error) => setError(e.message),
  });

  const deleteRow = useMutation({
    mutationFn: async ({
      table,
      row,
    }: {
      table: "movements" | "invoices";
      row: { id: string } & Record<string, unknown>;
    }) => {
      const id = row.id;
      const builder = table === "movements" ? supabase.from("movements").delete() : supabase.from("invoices").delete();
      const { error: err } = await builder.eq("id", id);
      if (err) throw err;
      await logAudit("delete", table, id, row, null);
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ["admin-movements"] });
      queryClient.invalidateQueries({ queryKey: ["admin-invoices"] });
      queryClient.invalidateQueries({ queryKey: ["ledger"] });
    },
    onError: (e: Error) => setError(e.message),
  });

  if (staffLoading) {
    return (
      <AppShell title="واجهة الإدارة">
        <div className="panel flex items-center justify-center p-10">
          <Loader2 className="size-5 animate-spin text-primary" />
        </div>
      </AppShell>
    );
  }

  if (!isAdmin) {
    return (
      <AppShell title="واجهة الإدارة" backTo="/dashboard">
        <div className="panel flex flex-col items-center gap-3 p-10 text-center">
          <ShieldAlert className="size-8 text-destructive" />
          <p className="font-bold">هذه الواجهة مخصصة للإدارة فقط</p>
          <Link to="/dashboard" className="text-sm text-primary underline">
            رجوع إلى لوحة أمين المستودع
          </Link>
        </div>
      </AppShell>
    );
  }

  const movementFields = ["weight", "material", "material_spec", "party_name", "notes"];
  const invoiceFields = ["customer_name", "driver_name", "vehicle_number", "gross_weight", "net_weight", "total"];

  return (
    <AppShell title="واجهة الإدارة" subtitle="تحكم كامل بالسجلات وسجل التدقيق">
      <div className="mb-4 flex items-center gap-2 overflow-x-auto pb-1 md:flex-wrap">
        {(
          [
            ["report", "تقارير المخزون"],
            ["inventory", "المخزون التفصيلي"],
            ["warehouses", "المستودعات"],
            ["materials", "المواد والمواصفات"],
            ["staff", "الحسابات"],
            ["rolling", "سجل الدرفلة"],
            ["movements", "الحركات"],
            ["invoices", "الفواتير"],
            ["audit", "سجل التدقيق"],
            ["checks", "التشييكات"],
            ["telegram", "بوت التليجرام"],
          ] as const
        ).map(([v, l]) => (
          <button
            key={v}
            onClick={() => setTab(v)}
            className={`shrink-0 rounded-md border px-3 py-2 text-sm font-semibold transition-colors ${
              tab === v
                ? "border-primary bg-primary text-primary-foreground"
                : "border-border bg-secondary text-muted-foreground hover:text-foreground"
            }`}
          >
            {l}
          </button>
        ))}
        <Link
          to="/dashboard"
          className="ms-auto inline-flex items-center gap-1.5 rounded-md border border-border px-3 py-1.5 text-sm text-muted-foreground hover:text-foreground"
        >
          <LayoutDashboard className="size-4" />
          لوحة المستودع
        </Link>
      </div>

      {error ? (
        <p className="mb-3 rounded-md border border-destructive/40 bg-destructive/10 px-3 py-2 text-sm">{error}</p>
      ) : null}

      {tab === "inventory" ? <Inventory editable showWarehouse /> : null}
      {tab === "report" ? <InventoryReport /> : null}
      {tab === "warehouses" ? <WarehousesManager /> : null}
      {tab === "materials" ? <MaterialsManager /> : null}
      {tab === "staff" ? <StaffManager /> : null}
      {tab === "rolling" ? <RollingLog showWarehouse /> : null}
      {tab === "checks" ? <AdminChecks /> : null}
      {tab === "telegram" ? <div className="grid gap-4 md:grid-cols-2"><TelegramLinkCard /><ArchiveBotCard /></div> : null}

      {tab === "movements" ? (
        <div className="panel overflow-x-auto">
          <table className="w-full min-w-[900px] text-sm">
            <thead className="bg-secondary/60 text-xs text-muted-foreground">
              <tr>
                <th className="p-3 text-start">الرمز</th>
                <th className="p-3 text-start">النوع</th>
                <th className="p-3 text-start">الوزن</th>
                <th className="p-3 text-start">المادة</th>
                <th className="p-3 text-start">المواصفة</th>
                <th className="p-3 text-start">الجهة</th>
                <th className="p-3 text-start">ملاحظات</th>
                <th className="p-3" />
              </tr>
            </thead>
            <tbody>
              {(movements.data ?? []).map((row) => {
                const isEditing = editing === row.id;
                return (
                  <tr key={row.id} className="border-t border-border/60">
                    <td className="p-3 font-mono text-xs text-primary">{row.qr_code}</td>
                    <td className="p-3">{row.kind === "import" ? "وارد" : "صادر"}</td>
                    {movementFields.map((f) => (
                      <td key={f} className="p-2">
                        {isEditing ? (
                          <Input
                            value={draft[f] ?? String((row as Record<string, unknown>)[f] ?? "")}
                            onChange={(e) => setDraft((d) => ({ ...d, [f]: e.target.value }))}
                            className="h-8 min-w-24"
                          />
                        ) : (
                          String((row as Record<string, unknown>)[f] ?? "—")
                        )}
                      </td>
                    ))}
                    <td className="whitespace-nowrap p-2">
                      {isEditing ? (
                        <div className="flex gap-1">
                          <Button
                            size="icon"
                            className="size-8"
                            aria-label="حفظ"
                            onClick={() => updateRow.mutate({ table: "movements", row })}
                          >
                            <Save className="size-4" />
                          </Button>
                          <Button
                            size="icon"
                            variant="secondary"
                            className="size-8"
                            aria-label="إلغاء"
                            onClick={() => {
                              setEditing(null);
                              setDraft({});
                            }}
                          >
                            <X className="size-4" />
                          </Button>
                        </div>
                      ) : (
                        <div className="flex gap-1">
                          <Button
                            size="icon"
                            variant="secondary"
                            className="size-8"
                            aria-label="تعديل"
                            onClick={() => {
                              setEditing(row.id);
                              setDraft({});
                            }}
                          >
                            <Pencil className="size-4" />
                          </Button>
                          <Button
                            size="icon"
                            variant="ghost"
                            className="size-8"
                            aria-label="حذف"
                            onClick={() => {
                              if (confirm(`حذف الحركة ${row.qr_code}؟`))
                                deleteRow.mutate({ table: "movements", row });
                            }}
                          >
                            <Trash2 className="size-4 text-destructive" />
                          </Button>
                        </div>
                      )}
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      ) : null}

      {tab === "invoices" ? (
        <div className="panel overflow-x-auto">
          <table className="w-full min-w-[900px] text-sm">
            <thead className="bg-secondary/60 text-xs text-muted-foreground">
              <tr>
                <th className="p-3 text-start">رقم الفاتورة</th>
                <th className="p-3 text-start">العميل</th>
                <th className="p-3 text-start">السائق</th>
                <th className="p-3 text-start">المركبة</th>
                <th className="p-3 text-start">القائم</th>
                <th className="p-3 text-start">الصافي</th>
                <th className="p-3 text-start">الإجمالي</th>
                <th className="p-3" />
              </tr>
            </thead>
            <tbody>
              {(invoices.data ?? []).map((row) => {
                const isEditing = editing === row.id;
                return (
                  <tr key={row.id} className="border-t border-border/60">
                    <td className="p-3 font-mono text-xs text-primary">{row.invoice_number}</td>
                    {invoiceFields.map((f) => (
                      <td key={f} className="p-2">
                        {isEditing ? (
                          <Input
                            value={draft[f] ?? String((row as Record<string, unknown>)[f] ?? "")}
                            onChange={(e) => setDraft((d) => ({ ...d, [f]: e.target.value }))}
                            className="h-8 min-w-24"
                          />
                        ) : (
                          String((row as Record<string, unknown>)[f] ?? "—")
                        )}
                      </td>
                    ))}
                    <td className="whitespace-nowrap p-2">
                      {isEditing ? (
                        <div className="flex gap-1">
                          <Button
                            size="icon"
                            className="size-8"
                            aria-label="حفظ"
                            onClick={() => updateRow.mutate({ table: "invoices", row })}
                          >
                            <Save className="size-4" />
                          </Button>
                          <Button
                            size="icon"
                            variant="secondary"
                            className="size-8"
                            aria-label="إلغاء"
                            onClick={() => {
                              setEditing(null);
                              setDraft({});
                            }}
                          >
                            <X className="size-4" />
                          </Button>
                        </div>
                      ) : (
                        <div className="flex gap-1">
                          <Button
                            size="icon"
                            variant="secondary"
                            className="size-8"
                            aria-label="تعديل"
                            onClick={() => {
                              setEditing(row.id);
                              setDraft({});
                            }}
                          >
                            <Pencil className="size-4" />
                          </Button>
                          <Button
                            size="icon"
                            variant="ghost"
                            className="size-8"
                            aria-label="حذف"
                            onClick={() => {
                              if (confirm(`حذف الفاتورة ${row.invoice_number}؟`))
                                deleteRow.mutate({ table: "invoices", row });
                            }}
                          >
                            <Trash2 className="size-4 text-destructive" />
                          </Button>
                        </div>
                      )}
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      ) : null}

      {tab === "audit" ? (
        <div className="panel overflow-x-auto">
          <table className="w-full min-w-[720px] text-sm">
            <thead className="bg-secondary/60 text-xs text-muted-foreground">
              <tr>
                <th className="p-3 text-start">التاريخ</th>
                <th className="p-3 text-start">المستخدم</th>
                <th className="p-3 text-start">العملية</th>
                <th className="p-3 text-start">الجدول</th>
                <th className="p-3 text-start">السجل</th>
              </tr>
            </thead>
            <tbody>
              {(audit.data ?? []).map((row) => (
                <tr key={row.id} className="border-t border-border/60">
                  <td className="whitespace-nowrap p-3 text-xs text-muted-foreground">
                    {new Date(row.created_at).toLocaleString("ar-EG")}
                  </td>
                  <td className="p-3">{row.actor_name ?? "—"}</td>
                  <td className="p-3">
                    <span
                      className={`rounded px-2 py-0.5 text-xs font-bold ${
                        row.action === "delete" ? "bg-destructive/20 text-destructive" : "bg-primary/20 text-primary"
                      }`}
                    >
                      {row.action === "delete" ? "حذف" : "تعديل"}
                    </span>
                  </td>
                  <td className="p-3">{row.table_name === "movements" ? "الحركات" : "الفواتير"}</td>
                  <td className="p-3 font-mono text-xs">{row.record_id}</td>
                </tr>
              ))}
              {(audit.data ?? []).length === 0 ? (
                <tr>
                  <td colSpan={5} className="p-8 text-center text-muted-foreground">
                    لا توجد تعديلات مسجّلة
                  </td>
                </tr>
              ) : null}
            </tbody>
          </table>
        </div>
      ) : null}
    </AppShell>
  );
}
