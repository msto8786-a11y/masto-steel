import { createFileRoute } from "@tanstack/react-router";
import { z } from "zod";
import { authenticateMobileRequest } from "@/lib/mobile-auth.server";
import { hasGlobalWarehouseAccess, requiresWarehouse } from "@/lib/role-navigation";

const saveSchema = z.object({
  id: z.string().uuid().optional(),
  full_name: z.string().trim().min(2, "الاسم قصير جداً").max(80),
  pin_code: z.string().trim().regex(/^\d{3,12}$/, "رمز الدخول يجب أن يكون أرقاماً فقط (3 إلى 12 رقماً)"),
  security_token: z.string().trim().min(4, "رمز الأمان 4 أحرف على الأقل").max(64).optional(),
  role: z.enum(["keeper", "accountant", "admin", "manager", "modifier"]),
  warehouse_id: z.string().uuid().nullable().optional(),
  active: z.boolean().default(true),
});

async function assertAdmin(supabase: any, userId: string) {
  const { data } = await supabase.rpc("has_role", { _user_id: userId, _role: "admin" });
  return Boolean(data);
}

/**
 * Admin-only mobile endpoint for listing, creating, and updating staff accounts
 * while provisioning/syncing Supabase Auth users and protected user_roles rows.
 */
export const Route = createFileRoute("/api/mobile/staff")({
  server: {
    handlers: {
      GET: async ({ request }) => {
        const auth = await authenticateMobileRequest(request);
        if (!auth.ok) return Response.json({ ok: false, error: auth.error }, { status: auth.status });
        if (!(await assertAdmin(auth.supabase, auth.userId))) {
          return Response.json({ ok: false, error: "صلاحية الإدارة المركزية مطلوبة" }, { status: 403 });
        }
        const { supabaseAdmin } = await import("@/integrations/supabase/client.server");
        const { data, error } = await supabaseAdmin
          .from("staff")
          .select("id, full_name, pin_code, role, active, warehouse_id, created_at")
          .order("created_at");
        if (error) return Response.json({ ok: false, error: error.message }, { status: 500 });
        return Response.json({ ok: true, staff: data ?? [] });
      },

      POST: async ({ request }) => {
        const auth = await authenticateMobileRequest(request);
        if (!auth.ok) return Response.json({ ok: false, error: auth.error }, { status: auth.status });
        if (!(await assertAdmin(auth.supabase, auth.userId))) {
          return Response.json({ ok: false, error: "صلاحية الإدارة المركزية مطلوبة" }, { status: 403 });
        }

        const parsed = saveSchema.safeParse(await request.json().catch(() => null));
        if (!parsed.success) {
          const msg = parsed.error.issues[0]?.message ?? "تحقق من البيانات المدخلة";
          return Response.json({ ok: false, error: msg }, { status: 400 });
        }

        const data = parsed.data;
        const warehouseId = hasGlobalWarehouseAccess(data.role) ? null : (data.warehouse_id ?? null);
        if (requiresWarehouse(data.role) && !warehouseId) {
          return Response.json({ ok: false, error: "اختر المستودع لهذا الدور" }, { status: 400 });
        }

        const { supabaseAdmin } = await import("@/integrations/supabase/client.server");
        const { data: dup } = await supabaseAdmin.from("staff").select("id").eq("pin_code", data.pin_code).maybeSingle();
        if (dup && dup.id !== data.id) {
          return Response.json({ ok: false, error: "رمز الدخول (PIN) مستخدم لحساب آخر" }, { status: 409 });
        }

        const row: Record<string, unknown> = {
          full_name: data.full_name,
          pin_code: data.pin_code,
          role: data.role,
          warehouse_id: warehouseId,
          active: data.active,
        };
        if (data.security_token) row["security_token"] = data.security_token;

        const { data: list } = await supabaseAdmin.auth.admin.listUsers({ page: 1, perPage: 1000 });

        if (data.id) {
          const { data: old } = await supabaseAdmin
            .from("staff")
            .select("pin_code, security_token")
            .eq("id", data.id)
            .single();
          const { error } = await supabaseAdmin.from("staff").update(row as never).eq("id", data.id);
          if (error) return Response.json({ ok: false, error: error.message }, { status: 500 });

          const oldEmail = `pin-${old?.pin_code}@masto.local`;
          const u = list?.users.find((x) => x.email === oldEmail);
          if (u) {
            if (!data.active || old?.pin_code !== data.pin_code) {
              await supabaseAdmin.from("user_roles").delete().eq("user_id", u.id);
              await supabaseAdmin.auth.admin.deleteUser(u.id);
            } else {
              const tokenToUse = data.security_token || old?.security_token;
              if (tokenToUse) {
                await supabaseAdmin.auth.admin.updateUserById(u.id, {
                  password: `${data.pin_code}::${tokenToUse}`,
                  user_metadata: { full_name: data.full_name, role: data.role },
                });
              }
              await supabaseAdmin.from("user_roles").delete().eq("user_id", u.id).neq("role", data.role);
              await supabaseAdmin.from("user_roles").upsert(
                { user_id: u.id, role: data.role, full_name: data.full_name, warehouse_id: warehouseId },
                { onConflict: "user_id,role" },
              );
            }
          }
          // If active and PIN changed, provision the new auth user immediately
          if (data.active && old?.pin_code !== data.pin_code) {
            const tokenToUse = data.security_token || old?.security_token;
            if (tokenToUse) {
              const newEmail = `pin-${data.pin_code}@masto.local`;
              const { data: created } = await supabaseAdmin.auth.admin.createUser({
                email: newEmail,
                password: `${data.pin_code}::${tokenToUse}`,
                email_confirm: true,
                user_metadata: { full_name: data.full_name, role: data.role },
              });
              if (created?.user) {
                await supabaseAdmin.from("user_roles").upsert(
                  { user_id: created.user.id, role: data.role, full_name: data.full_name, warehouse_id: warehouseId },
                  { onConflict: "user_id,role" },
                );
              }
            }
          }
        } else {
          if (!data.security_token) {
            return Response.json({ ok: false, error: "أدخل رمز الأمان للحساب الجديد" }, { status: 400 });
          }
          const { error } = await supabaseAdmin.from("staff").insert(row as never);
          if (error) return Response.json({ ok: false, error: error.message }, { status: 500 });

          // Provision Supabase Auth user + user_roles immediately so the employee can sign in right away
          if (data.active) {
            const email = `pin-${data.pin_code}@masto.local`;
            const password = `${data.pin_code}::${data.security_token}`;
            let userId = list?.users.find((x) => x.email === email)?.id;
            if (!userId) {
              const { data: created } = await supabaseAdmin.auth.admin.createUser({
                email,
                password,
                email_confirm: true,
                user_metadata: { full_name: data.full_name, role: data.role },
              });
              userId = created?.user?.id;
            } else {
              await supabaseAdmin.auth.admin.updateUserById(userId, {
                password,
                user_metadata: { full_name: data.full_name, role: data.role },
              });
            }
            if (userId) {
              await supabaseAdmin.from("user_roles").delete().eq("user_id", userId).neq("role", data.role);
              await supabaseAdmin.from("user_roles").upsert(
                { user_id: userId, role: data.role, full_name: data.full_name, warehouse_id: warehouseId },
                { onConflict: "user_id,role" },
              );
            }
          }
        }

        return Response.json({ ok: true });
      },
    },
  },
});
