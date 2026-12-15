import { createFileRoute, Outlet, redirect } from "@tanstack/react-router";
import { signedInUser } from "@/lib/role-guard";

export const Route = createFileRoute("/_authenticated")({
  ssr: false,
  beforeLoad: async () => {
    const user = await signedInUser();
    if (!user) throw redirect({ to: "/" });
    return { user };
  },
  component: () => <Outlet />,
});
