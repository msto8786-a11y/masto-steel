import { redirect } from "@tanstack/react-router";
import { isAuthRetryableFetchError, type User } from "@supabase/supabase-js";
import { supabase } from "@/integrations/supabase/client";
import { canOpenRoleHome, resolveRole, roleHome, type Role } from "./role-navigation";

/** The signed-in user. A dropped connection keeps the saved sign-in instead of sending the user back to the login form. */
export async function signedInUser(): Promise<User | null> {
  const { data, error } = await supabase.auth.getUser();
  if (data.user) return data.user;
  if (!error || !isAuthRetryableFetchError(error)) return null;
  const { data: saved } = await supabase.auth.getSession();
  return saved.session?.user ?? null;
}

/** UI authorization only; existing server authentication and RLS remain authoritative. */
export async function requireRoleHome(page: Role) {
  const user = await signedInUser();
  if (!user) throw redirect({ to: "/", replace: true });
  const { data: rows, error: rolesError } = await supabase.from("user_roles")
    .select("role").eq("user_id", user.id);
  if (rolesError) throw rolesError;
  const role = resolveRole(rows ?? []);
  if (!role) throw redirect({ to: "/", replace: true });
  if (!canOpenRoleHome(role, page)) throw redirect({ to: roleHome(role), replace: true });
}