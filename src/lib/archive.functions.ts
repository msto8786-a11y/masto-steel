import { createServerFn } from "@tanstack/react-start";
import { requireSupabaseAuth } from "@/integrations/supabase/auth-middleware";

export const migrateArchive = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .handler(async ({ context }) => {
    const { data: staff } = await context.supabase.rpc("is_staff", { _user_id: context.userId });
    if (!staff) throw new Error("Forbidden");
    const { data: isAdmin } = await context.supabase.rpc("has_role", { _user_id: context.userId, _role: "admin" });
    const { data: wh } = await context.supabase.rpc("current_warehouse");
    const { migrateDailyArchive } = await import("./archive.server");
    try {
      return await migrateDailyArchive(isAdmin ? null : ((wh as string | null) ?? "none"));
    } catch (e) {
      return { sent: false, count: 0, reason: (e as Error).message };
    }
  });
