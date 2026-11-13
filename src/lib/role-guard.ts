import { redirect } from "@tanstack/react-router";
import { supabase } from "@/integrations/supabase/client";
import { canOpenRoleHome, resolveRole, roleHome, type Role } from "./role-navigation";

/** UI authorization only; existing server authentication and RLS remain authoritative. */
export async function requireRoleHome(page: Role) {
  const { data, error } = await supabase.auth.getUser();
  if (error || !data.user) throw redirect({ to: "/", replace: true });
  const { data: rows, error: rolesError } = await supabase.from("user_roles")
    .select("role").eq("user_id", data.user.id);
  if (rolesError) throw rolesError;
  const role = resolveRole(rows ?? []);
  if (!role) throw redirect({ to: "/", replace: true });
  if (!canOpenRoleHome(role, page)) throw redirect({ to: roleHome(role), replace: true });
}