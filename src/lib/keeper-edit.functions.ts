import { createServerFn } from "@tanstack/react-start";
import { z } from "zod";
import { requireSupabaseAuth } from "@/integrations/supabase/auth-middleware";

const KEEPER_EDIT_WINDOW_MS = 30 * 60 * 1000;

const schema = z.object({
  id: z.string().uuid(),
  weight: z.number().positive("الوزن يجب أن يكون موجباً"),
  material: z.string().trim().min(1).max(120),
  material_spec: z.string().trim().max(240).nullable().optional(),
  party_name: z.string().trim().max(120).nullable().optional(),
  driver_name: z.string().trim().max(120).nullable().optional(),
  vehicle_number: z.string().trim().max(120).nullable().optional(),
  notes: z.string().trim().max(1000).nullable().optional(),
});

/** Web server function enforcing the 30-minute keeper edit window + audit log. */
export const keeperEditMovement = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .inputValidator((input: unknown) => schema.parse(input))
  .handler(async ({ data, context }) => {
    const { supabaseAdmin } = await import("@/integrations/supabase/client.server");
    const { data: roles } = await supabaseAdmin
      .from("user_roles")
      .select("role, full_name, warehouse_id")
      .eq("user_id", context.userId);

    const roleRow = (roles ?? []).find((r) => r.role === "admin") ?? (roles ?? []).find((r) => r.role === "keeper");
    if (!roleRow) return { ok: false as const, error: "غير مصرح بالتعديل" };

    const isAdmin = roleRow.role === "admin";
    const { data: existing, error: readErr } = await supabaseAdmin
      .from("movements")
      .select("id, created_at, created_by, warehouse_id, verified, invoice_number, rolling_job_id, stock_class, weight, material, material_spec, party_name, driver_name, vehicle_number, notes")
      .eq("id", data.id)
      .single();

    if (readErr || !existing) return { ok: false as const, error: "الحركة غير موجودة" };
    if (existing.rolling_job_id || existing.stock_class === "scrap") {
      return { ok: false as const, error: "لا يمكن تعديل حركات الدرفلة أو الهالك" };
    }

    if (!isAdmin) {
      if (existing.created_by !== context.userId) return { ok: false as const, error: "يمكنك تعديل إدخالاتك فقط" };
      if (existing.warehouse_id !== roleRow.warehouse_id) return { ok: false as const, error: "الحركة لا تتبع مستودعك" };
      if (existing.verified) return { ok: false as const, error: "الحركة مؤكدة من المحاسب ولا يمكن تعديلها" };
      if (existing.invoice_number) return { ok: false as const, error: "الحركة مرتبطة بفاتورة ولا يمكن تعديلها" };
      if (Date.now() - new Date(existing.created_at).getTime() > KEEPER_EDIT_WINDOW_MS) {
        return { ok: false as const, error: "انتهت مهلة التعديل (30 دقيقة من وقت الإدخال)" };
      }
    }

    const patch = {
      weight: data.weight,
      material: data.material,
      material_spec: data.material_spec || null,
      party_name: data.party_name || null,
      driver_name: data.driver_name || null,
      vehicle_number: data.vehicle_number || null,
      notes: data.notes || null,
    };

    const { error: updErr } = await supabaseAdmin.from("movements").update(patch).eq("id", existing.id);
    if (updErr) return { ok: false as const, error: updErr.message };

    await supabaseAdmin.from("audit_logs").insert({
      actor_id: context.userId,
      actor_name: roleRow.full_name || "أمين المستودع",
      action: isAdmin ? "admin_edit_movement" : "keeper_30m_edit",
      table_name: "movements",
      record_id: existing.id,
      old_data: existing as never,
      new_data: patch as never,
    });

    return { ok: true as const };
  });
