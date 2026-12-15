import { useEffect, useState } from "react";
import { createFileRoute, useNavigate } from "@tanstack/react-router";
import { useServerFn } from "@tanstack/react-start";
import { Loader2, ShieldCheck, KeyRound } from "lucide-react";
import { BrandMark } from "@/components/AppShell";
import { ThemeToggle } from "@/components/ThemeToggle";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { supabase } from "@/integrations/supabase/client";
import { pinLogin } from "@/lib/auth.functions";
import { useQueryClient } from "@tanstack/react-query";
import { resolveRole, roleHome } from "@/lib/role-navigation";

export const Route = createFileRoute("/")({
  head: () => ({
    meta: [
      { title: "ماستو ستيل | نظام إدارة المستودعات" },
      {
        name: "description",
        content:
          "نظام إدارة مستودعات ماستو ستيل: واردات وصادرات الحديد والمعادن، الدرفلة، الفوترة، وسجل الحركات.",
      },
      { property: "og:title", content: "ماستو ستيل | نظام إدارة المستودعات" },
      {
        property: "og:description",
        content: "تسجيل الواردات والصادرات، توليد رموز QR، الفوترة، وتقارير الحركات.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: LoginPage,
});

function LoginPage() {
  const navigate = useNavigate();
  const queryClient = useQueryClient();
  const login = useServerFn(pinLogin);
  const [pin, setPin] = useState("");
  const [token, setToken] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

  // A saved sign-in goes straight to the account's home instead of asking for the codes again.
  useEffect(() => {
    let alive = true;
    void (async () => {
      const { data } = await supabase.auth.getSession();
      const user = data.session?.user;
      if (!user) return;
      const { data: rows } = await supabase.from("user_roles").select("role").eq("user_id", user.id);
      const role = resolveRole(rows ?? []);
      if (role && alive) navigate({ to: roleHome(role), replace: true });
    })();
    return () => { alive = false; };
  }, [navigate]);

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    setError(null);
    setLoading(true);
    try {
      const result = await login({ data: { pin: pin.trim(), token: token.trim() } });
      if (!result.ok) {
        setError(result.error);
        return;
      }
      await queryClient.cancelQueries();
      queryClient.clear();
      const { error: signInError } = await supabase.auth.signInWithPassword({
        email: result.email,
        password: result.password,
      });
      if (signInError) {
        setError("تعذر تسجيل الدخول، حاول مرة أخرى");
        return;
      }
      const role = resolveRole([{ role: result.role }]);
      if (!role) {
        setError("لم تُحدد صلاحية هذا الحساب، تواصل مع الإدارة");
        return;
      }
      navigate({ to: roleHome(role), replace: true });
    } catch {
      setError("حدث خطأ غير متوقع، حاول مرة أخرى");
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="flex min-h-screen flex-col">
      <div className="hazard-bar h-2 w-full" />
      <div className="flex justify-end px-4 pt-4">
        <ThemeToggle />
      </div>
      <div className="flex flex-1 items-center justify-center px-4 py-10">
        <div className="w-full max-w-md md:max-w-lg">
          <div className="mb-6 text-center">
            <BrandMark className="mx-auto mb-3 size-16 text-2xl" />
            <h1 className="text-3xl font-black tracking-tight">ماستو ستيل</h1>
            <p className="text-xs font-semibold tracking-[0.3em] text-primary">MASTO STEEL</p>
            <p className="text-sm text-muted-foreground">نظام إدارة المستودعات</p>
          </div>

          <form onSubmit={handleSubmit} className="panel space-y-4 p-6">
            <div className="space-y-1.5">
              <Label htmlFor="pin">
                <KeyRound className="me-1 inline size-4 text-primary" />
                رمز الدخول (PIN)
              </Label>
              <Input
                id="pin"
                inputMode="numeric"
                autoComplete="off"
                value={pin}
                onChange={(e) => setPin(e.target.value)}
                placeholder="••••"
                className="text-center text-lg tracking-[0.5em]"
                maxLength={20}
                required
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="token">
                <ShieldCheck className="me-1 inline size-4 text-primary" />
                رمز الأمان
              </Label>
              <Input
                id="token"
                type="password"
                autoComplete="off"
                value={token}
                onChange={(e) => setToken(e.target.value)}
                placeholder="رمز الأمان الخاص بك"
                maxLength={64}
                required
              />
            </div>

            {error ? (
              <p className="rounded-md border border-destructive/40 bg-destructive/10 px-3 py-2 text-sm text-destructive-foreground">
                {error}
              </p>
            ) : null}

            <Button type="submit" className="w-full" disabled={loading}>
              {loading ? <Loader2 className="size-4 animate-spin" /> : "دخول"}
            </Button>
          </form>
        </div>
      </div>
    </div>
  );
}
