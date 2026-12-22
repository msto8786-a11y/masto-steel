import { createFileRoute } from "@tanstack/react-router";
import { z } from "zod";
import { requiresWarehouse } from "@/lib/role-navigation";

const schema = z.object({
  pin: z.string().trim().min(3).max(20),
  token: z.string().trim().min(3).max(64),
});

/**
 * Mobile PIN login endpoint: mirrors pinLogin server function so newly created
 * staff accounts have their auth.users and user_roles provisioned before JWT sign-in.
 */
export const Route = createFileRoute("/api/mobile/pin-login")({
  server: {
    handlers: {
      POST: async ({ request }) => {
        const parsed = schema.safeParse(await request.json().catch(() => null));
        if (!parsed.success) {
          return Response.json({ ok: false, error: "أدخل رمز الدخول ورمز الأمان بشكل صحيح" }, { status: 400 });
        }

        const { pin, token } = parsed.data;
        const { supabaseAdmin } = await import("@/integrations/supabase/client.server");

        const { data: staff } = await supabaseAdmin
          .from("staff")
          .select("id, full_name, pin_code, security_token, role, active, warehouse_id")
          .eq("pin_code", pin)
          .eq("active", true)
          .maybeSingle();

        if (!staff || staff.security_token !== token) {
          return Response.json({ ok: false, error: "رمز الدخول أو رمز الأمان غير صحيح" }, { status: 401 });
        }

        if (requiresWarehouse(staff.role) && !staff.warehouse_id) {
          return Response.json({ ok: false, error: "يجب أن تربط الإدارة حسابك بمستودع الفرع أولاً" }, { status: 403 });
        }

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
            return Response.json({ ok: false, error: "تعذر تهيئة الحساب، حاول مرة أخرى" }, { status: 500 });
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

        return Response.json({
          ok: true,
          email,
          password,
          role: staff.role,
          name: staff.full_name,
          warehouse_id: staff.warehouse_id,
        });
      },
    },
  },
});
