import { createServerFn } from "@tanstack/react-start";
import { z } from "zod";
import { requiresWarehouse } from "./role-navigation";
import { requireSupabaseAuth } from "@/integrations/supabase/auth-middleware";

async function assertAdmin(ctx: { supabase: any; userId: string }) {
  const { data } = await ctx.supabase.rpc("has_role", { _user_id: ctx.userId, _role: "admin" });
  if (!data) throw new Error("Forbidden");
}

export const listStaff = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .handler(async ({ context }) => {
    await assertAdmin(context);
    const { supabaseAdmin } = await import("@/integrations/supabase/client.server");
    const { data, error } = await supabaseAdmin
      .from("staff")
      .select("id, full_name, pin_code, role, active, warehouse_id, created_at")
      .order("created_at");
    if (error) throw new Error(error.message);
    return data;
  });

const saveSchema = z.object({
  id: z.string().uuid().optional(),
  full_name: z.string().trim().min(2).max(80),
  pin_code: z.string().trim().regex(/^\d{3,12}$/),
  security_token: z.string().trim().min(4).max(64).optional(),
  role: z.enum(["keeper", "accountant", "admin", "manager", "modifier"]),
  warehouse_id: z.string().uuid().nullable(),
  active: z.boolean(),
});

export const saveStaff = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .inputValidator((d) => saveSchema.parse(d))
  .handler(async ({ data, context }) => {
    await assertAdmin(context);
    if (requiresWarehouse(data.role) && !data.warehouse_id) return { ok: false as const, error: "اختر المستودع" };
    const { supabaseAdmin } = await import("@/integrations/supabase/client.server");
    const { data: dup } = await supabaseAdmin.from("staff").select("id").eq("pin_code", data.pin_code).maybeSingle();
    if (dup && dup.id !== data.id) return { ok: false as const, error: "رمز الدخول مستخدم لحساب آخر" };
    const row: Record<string, unknown> = {
      full_name: data.full_name,
      pin_code: data.pin_code,
      role: data.role,
      warehouse_id: data.warehouse_id,
      active: data.active,
    };
    if (data.security_token) row["security_token"] = data.security_token;
    if (data.id) {
      const { data: old } = await supabaseAdmin.from("staff").select("pin_code").eq("id", data.id).single();
      const { error } = await supabaseAdmin.from("staff").update(row as never).eq("id", data.id);
      if (error) return { ok: false as const, error: error.message };
      // keep linked login roles in sync immediately
      const email = `pin-${old?.pin_code}@masto.local`;
      const { data: list } = await supabaseAdmin.auth.admin.listUsers({ page: 1, perPage: 1000 });
      const u = list?.users.find((x) => x.email === email);
      if (u) {
        if (!data.active || old?.pin_code !== data.pin_code) {
          await supabaseAdmin.from("user_roles").delete().eq("user_id", u.id);
          await supabaseAdmin.auth.admin.deleteUser(u.id);
        } else {
          await supabaseAdmin.from("user_roles").delete().eq("user_id", u.id).neq("role", data.role);
          await supabaseAdmin.from("user_roles").upsert(
            { user_id: u.id, role: data.role, full_name: data.full_name, warehouse_id: data.warehouse_id },
            { onConflict: "user_id,role" },
          );
        }
      }
    } else {
      if (!data.security_token) return { ok: false as const, error: "أدخل رمز الأمان" };
      const { error } = await supabaseAdmin.from("staff").insert(row as never);
      if (error) return { ok: false as const, error: error.message };
    }
    return { ok: true as const };
  });
