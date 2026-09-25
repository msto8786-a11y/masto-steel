import { createServerFn } from "@tanstack/react-start";
import { requireSupabaseAuth } from "@/integrations/supabase/auth-middleware";

export const migrateArchive = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .handler(async ({ context }) => {
    const { data: staff } = await context.supabase.rpc("is_staff", { _user_id: context.userId });
    if (!staff) throw new Error("Forbidden");
    const { migrateDailyArchive } = await import("./archive.server");
    try {
      return await migrateDailyArchive();
    } catch (e) {
      return { sent: false, count: 0, reason: (e as Error).message };
    }
  });
