import { createServerFn } from "@tanstack/react-start";
import { z } from "zod";
import { requiresWarehouse } from "./role-navigation";

const schema = z.object({
  pin: z.string().trim().min(3).max(20),
  token: z.string().trim().min(3).max(64),
});

export const pinLogin = createServerFn({ method: "POST" })
  .inputValidator((input: unknown) => schema.parse(input))
  .handler(async ({ data }) => {
    const { supabaseAdmin } = await import("@/integrations/supabase/client.server");

    const { data: staff } = await supabaseAdmin
      .from("staff")
      .select("id, full_name, pin_code, security_token, role, active, warehouse_id")
      .eq("pin_code", data.pin)
      .eq("active", true)
      .maybeSingle();

    if (!staff || staff.security_token !== data.token) {
      return { ok: false as const, error: "رمز الدخول أو رمز الأمان غير صحيح" };
    }

    if (requiresWarehouse(staff.role) && !staff.warehouse_id) return { ok: false as const, error: "يجب أن تربط الإدارة حسابك بمستودع الفرع أولاً" };

    const email = `pin-${staff.pin_code}@masto.local`;
    const password = `${staff.pin_code}::${staff.security_token}`;

    const { data: list } = await supabaseAdmin.auth.admin.listUsers({ page: 1, perPage: 1000 });
    let userId = list?.users.find((u) => u.email === email)?.id;

    if (!userId) {
      const { data: created, error } = await supabaseAdmin.auth.admin.createUser({
        email,
        password,
        email_confirm: true,
        user_metadata: { full_name: staff.full_name, role: staff.role },
      });
      if (error || !created.user) {
        return { ok: false as const, error: "تعذر تهيئة الحساب، حاول مرة أخرى" };
      }
      userId = created.user.id;
    } else {
      await supabaseAdmin.auth.admin.updateUserById(userId, {
        password,
        user_metadata: { full_name: staff.full_name, role: staff.role },
      });
    }

    await supabaseAdmin.from("user_roles").delete().eq("user_id", userId).neq("role", staff.role);
    await supabaseAdmin
      .from("user_roles")
      .upsert(
        { user_id: userId, role: staff.role, full_name: staff.full_name, warehouse_id: staff.warehouse_id },
        { onConflict: "user_id,role" },
      );

    return {
      ok: true as const,
      email,
      password,
      role: staff.role,
      name: staff.full_name,
    };
  });
