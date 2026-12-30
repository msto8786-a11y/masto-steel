import { createFileRoute } from "@tanstack/react-router";
import { z } from "zod";
import { authenticateMobileRequest } from "@/lib/mobile-auth.server";

const KEEPER_EDIT_WINDOW_MS = 30 * 60 * 1000;

const schema = z.object({
  id: z.string().uuid(),
  weight: z.number().positive("الوزن يجب أن يكون موجباً"),
  material: z.string().trim().min(1, "نوع المادة مطلوب").max(120),
  material_spec: z.string().trim().max(240).nullable().optional(),
  party_name: z.string().trim().max(120).nullable().optional(),
  driver_name: z.string().trim().max(120).nullable().optional(),
  vehicle_number: z.string().trim().max(120).nullable().optional(),
  notes: z.string().trim().max(1000).nullable().optional(),
});

/**
 * Server-enforced 30-minute edit window for warehouse keepers (and unrestricted for admin):
 * - Validates JWT and protected user_roles row.
 * - Keeper may only edit their own movement within 30 minutes of created_at,
 *   and never if verified, invoiced, rolling-linked, or scrap.
 * - Records every edit in audit_logs.
 */
export const Route = createFileRoute("/api/mobile/keeper-edit-movement")({
  server: {
    handlers: {
      POST: async ({ request }) => {
        const auth = await authenticateMobileRequest(request);
        if (!auth.ok) return Response.json({ ok: false, error: auth.error }, { status: auth.status });

        const parsed = schema.safeParse(await request.json().catch(() => null));
        if (!parsed.success) {
          return Response.json(
            { ok: false, error: parsed.error.issues[0]?.message ?? "بيانات التعديل غير صالحة" },
            { status: 400 },
          );
        }

        const { supabaseAdmin } = await import("@/integrations/supabase/client.server");
        const { data: roles } = await supabaseAdmin
          .from("user_roles")
          .select("role, full_name, warehouse_id")
          .eq("user_id", auth.userId);

        const roleRow = (roles ?? []).find((r) => r.role === "admin") ?? (roles ?? []).find((r) => r.role === "keeper");
        if (!roleRow) {
          return Response.json({ ok: false, error: "التعديل متاح لأمين المستودع (خلال 30 دقيقة) أو الإدارة فقط" }, { status: 403 });
        }

        const isAdmin = roleRow.role === "admin";
        const { data: existing, error: readErr } = await supabaseAdmin
          .from("movements")
          .select("id, created_at, created_by, warehouse_id, verified, invoice_number, rolling_job_id, stock_class, weight, material, material_spec, party_name, driver_name, vehicle_number, notes")
          .eq("id", parsed.data.id)
          .single();

        if (readErr || !existing) {
          return Response.json({ ok: false, error: "الحركة غير موجودة" }, { status: 404 });
        }

        if (existing.rolling_job_id || existing.stock_class === "scrap") {
          return Response.json({ ok: false, error: "لا يمكن تعديل حركات الدرفلة أو الهالك" }, { status: 400 });
        }

        if (!isAdmin) {
          if (existing.created_by !== auth.userId) {
            return Response.json({ ok: false, error: "يمكنك تعديل الحركات التي أدخلتها بنفسك فقط" }, { status: 403 });
          }
          if (existing.warehouse_id !== roleRow.warehouse_id) {
            return Response.json({ ok: false, error: "هذه الحركة لا تتبع مستودعك" }, { status: 403 });
          }
          if (existing.verified) {
            return Response.json({ ok: false, error: "لا يمكن تعديل حركة تم تأكيدها من المحاسب" }, { status: 403 });
          }
          if (existing.invoice_number) {
            return Response.json({ ok: false, error: "لا يمكن تعديل حركة مرتبطة بفاتورة" }, { status: 403 });
          }
          const ageMs = Date.now() - new Date(existing.created_at).getTime();
          if (ageMs > KEEPER_EDIT_WINDOW_MS) {
            return Response.json({ ok: false, error: "انتهت مهلة التعديل المسموحة لأمين المستودع (30 دقيقة من وقت الإدخال)" }, { status: 403 });
          }
        }

        const patch = {
          weight: parsed.data.weight,
          material: parsed.data.material,
          material_spec: parsed.data.material_spec || null,
          party_name: parsed.data.party_name || null,
          driver_name: parsed.data.driver_name || null,
          vehicle_number: parsed.data.vehicle_number || null,
          notes: parsed.data.notes || null,
        };

        const { error: updErr } = await supabaseAdmin.from("movements").update(patch).eq("id", existing.id);
        if (updErr) {
          return Response.json({ ok: false, error: updErr.message }, { status: 500 });
        }

        await supabaseAdmin.from("audit_logs").insert({
          actor_id: auth.userId,
          actor_name: roleRow.full_name || "أمين المستودع",
          action: isAdmin ? "admin_edit_movement" : "keeper_30m_edit",
          table_name: "movements",
          record_id: existing.id,
          old_data: existing as never,
          new_data: patch as never,
        });

        return Response.json({ ok: true, movement: { ...existing, ...patch } });
      },
    },
  },
});
