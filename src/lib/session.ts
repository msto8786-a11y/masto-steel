import { useQuery } from "@tanstack/react-query";
import { supabase } from "@/integrations/supabase/client";

export type Role = "admin" | "keeper";

export function useCurrentStaff() {
  return useQuery({
    queryKey: ["current-staff"],
    queryFn: async () => {
      const { data: userData } = await supabase.auth.getUser();
      const user = userData.user;
      if (!user) return null;
      const { data: roles } = await supabase
        .from("user_roles")
        .select("role, full_name")
        .eq("user_id", user.id);
      const isAdmin = (roles ?? []).some((r) => r.role === "admin");
      return {
        id: user.id,
        name: (roles?.[0]?.full_name as string | null) ?? "مستخدم",
        role: (isAdmin ? "admin" : "keeper") as Role,
      };
    },
  });
}

export async function signOutClean() {
  await supabase.auth.signOut();
}
