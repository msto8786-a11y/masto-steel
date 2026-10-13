import { useQuery } from "@tanstack/react-query";
import { supabase } from "@/integrations/supabase/client";

export type Role = "admin" | "keeper" | "accountant" | "manager";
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
      const { data: roles } = await supabase
        .from("user_roles")
        .select("role, full_name, warehouse_id")
        .eq("user_id", user.id);
      const isAdmin = (roles ?? []).some((r) => r.role === "admin");
      const isAcc = (roles ?? []).some((r) => (r.role as string) === "accountant");
      const whId = (roles?.[0]?.warehouse_id as string | null) ?? null;
      let warehouse: { id: string; name: string; services: ServiceKey[] } | null = null;
      if (whId) {
        const { data: wh } = await supabase.from("warehouses").select("id, name, services").eq("id", whId).maybeSingle();
        if (wh) warehouse = { id: wh.id, name: wh.name, services: (wh.services ?? []) as ServiceKey[] };
      }
      const isMgr = (roles ?? []).some((r) => (r.role as string) === "manager");
      const role = (isAdmin ? "admin" : isMgr ? "manager" : isAcc ? "accountant" : "keeper") as Role;
      const services: ServiceKey[] = isAdmin ? ["rolling", "invoice", "qr", "archive"] : (warehouse?.services ?? []);
      return {
        id: user.id,
        name: (roles?.[0]?.full_name as string | null) ?? "مستخدم",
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
