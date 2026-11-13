import { useQuery } from "@tanstack/react-query";
import { supabase } from "@/integrations/supabase/client";
import { resolveRole } from "./role-navigation";
export type { Role } from "./role-navigation";
export type ServiceKey = "rolling" | "invoice" | "qr" | "archive";

export const SERVICE_LABELS: Record<ServiceKey, string> = {
  rolling: "الدرفلة",
  invoice: "الفوترة",
  qr: "إدارة QR",
  archive: "الأرشفة",
};

export function useCurrentStaff() {
  return useQuery({
    queryKey: ["current-staff"],
    queryFn: async () => {
      const { data: userData } = await supabase.auth.getUser();
      const user = userData.user;
      if (!user) return null;
      const { data: roles, error: rolesError } = await supabase
        .from("user_roles")
        .select("role, full_name, warehouse_id")
        .eq("user_id", user.id);
      if (rolesError) throw rolesError;
      const role = resolveRole(roles ?? []);
      if (!role) return null;
      const roleRow = roles?.find((row) => row.role === role);
      const isAdmin = role === "admin";
      const whId = roleRow?.warehouse_id ?? null;
      let warehouse: { id: string; name: string; services: ServiceKey[] } | null = null;
      if (whId) {
        const { data: wh } = await supabase.from("warehouses").select("id, name, services").eq("id", whId).maybeSingle();
        if (wh) warehouse = { id: wh.id, name: wh.name, services: (wh.services ?? []) as ServiceKey[] };
      }
      const services: ServiceKey[] = isAdmin ? ["rolling", "invoice", "qr", "archive"] : (warehouse?.services ?? []);
      return {
        id: user.id,
        name: roleRow?.full_name ?? "مستخدم",
        role,
        warehouse,
        services,
      };
    },
  });
}

export function useWarehouses() {
  return useQuery({
    queryKey: ["warehouses"],
    queryFn: async () => {
      const { data, error } = await supabase.from("warehouses").select("id, name, services, active").order("created_at");
      if (error) throw error;
      return data;
    },
  });
}

export async function signOutClean() {
  await supabase.auth.signOut();
}
