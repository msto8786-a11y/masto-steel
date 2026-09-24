import { useState } from "react";
import { createFileRoute, useNavigate } from "@tanstack/react-router";
import { useServerFn } from "@tanstack/react-start";
import { Loader2, ShieldCheck, KeyRound, Factory } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { supabase } from "@/integrations/supabase/client";
import { pinLogin } from "@/lib/auth.functions";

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
  const login = useServerFn(pinLogin);
  const [pin, setPin] = useState("");
  const [token, setToken] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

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
      const { error: signInError } = await supabase.auth.signInWithPassword({
        email: result.email,
        password: result.password,
      });
      if (signInError) {
        setError("تعذر تسجيل الدخول، حاول مرة أخرى");
        return;
      }
      navigate({ to: result.role === "admin" ? "/admin" : (result.role as string) === "accountant" ? "/accountant" : "/dashboard", replace: true });
    } catch {
      setError("حدث خطأ غير متوقع، حاول مرة أخرى");
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="flex min-h-screen flex-col">
      <div className="hazard-bar h-2 w-full" />
      <div className="flex flex-1 items-center justify-center px-4 py-10">
        <div className="w-full max-w-md">
          <div className="mb-6 text-center">
            <span className="mx-auto mb-3 inline-flex size-14 items-center justify-center rounded-lg bg-primary text-primary-foreground shadow-glow">
              <Factory className="size-7" />
            </span>
            <h1 className="text-2xl font-extrabold tracking-tight">ماستو ستيل</h1>
            <p className="text-sm text-muted-foreground">MASTO STEEL — نظام إدارة المستودعات</p>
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

            <div className="rounded-md border border-border bg-secondary/50 p-3 text-xs text-muted-foreground">
              <p className="font-semibold text-foreground">بيانات الدخول الافتراضية</p>
              <p>أمين المستودع: 1234 / MASTO-2024</p>
              <p>الإدارة: 9999 / ADMIN-2024</p>
              <p>المحاسب: 5555 / ACC-2024</p>
            </div>
          </form>
        </div>
      </div>
    </div>
  );
}
