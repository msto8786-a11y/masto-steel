import { useRef, useState } from "react";
import { createFileRoute } from "@tanstack/react-router";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useServerFn } from "@tanstack/react-start";
import { Camera, Loader2, ArchiveRestore, Send, Trash2 } from "lucide-react";
import { AppShell } from "@/components/AppShell";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { supabase } from "@/integrations/supabase/client";
import { useCurrentStaff } from "@/lib/session";
import { migrateArchive } from "@/lib/archive.functions";
import { toast } from "sonner";
import { DailyReport } from "@/components/DailyReport";
import { requireRoleHome } from "@/lib/role-guard";

export const Route = createFileRoute("/_authenticated/archive")({
  beforeLoad: () => requireRoleHome("keeper"),
  head: () => ({
    meta: [
      { title: "الأرشفة اليومية | ماستو ستيل" },
      { name: "description", content: "أرشفة صور اليوم بالكاميرا وترحيلها كملف PDF إلى بوت التليجرام." },
      { property: "og:title", content: "الأرشفة اليومية | ماستو ستيل" },
      { property: "og:description", content: "التقاط الصور وأرشفتها وترحيلها يومياً للتليجرام." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: ArchivePage,
});

function todayStartISO() {
  const d = new Date();
  d.setHours(0, 0, 0, 0);
  return d.toISOString();
}

async function processImage(file: File, name: string, notes: string): Promise<string> {
  const bitmap = await createImageBitmap(file);
  const maxW = 1400;
  const scale = Math.min(1, maxW / bitmap.width);
  const w = Math.round(bitmap.width * scale);
  const h = Math.round(bitmap.height * scale);
  const bandH = name || notes ? 90 : 0;
  const canvas = document.createElement("canvas");
  canvas.width = w;
  canvas.height = h + bandH;
  const ctx = canvas.getContext("2d")!;
  ctx.drawImage(bitmap, 0, 0, w, h);
  if (bandH) {
    ctx.fillStyle = "#111418";
    ctx.fillRect(0, h, w, bandH);
    ctx.fillStyle = "#f5f5f4";
    ctx.direction = "rtl";
    ctx.textAlign = "right";
    ctx.font = "bold 30px Cairo, sans-serif";
    if (name) ctx.fillText(name, w - 16, h + 38);
    ctx.font = "24px Cairo, sans-serif";
    ctx.fillStyle = "#d6d3d1";
    if (notes) ctx.fillText(notes, w - 16, h + (name ? 74 : 44));
  }
  const dataUrl = canvas.toDataURL("image/jpeg", 0.82);
  return dataUrl.split(",")[1]!;
}

function ArchivePage() {
  const { data: staff } = useCurrentStaff();
  const queryClient = useQueryClient();
  const migrate = useServerFn(migrateArchive);
  const fileRef = useRef<HTMLInputElement | null>(null);

  const [file, setFile] = useState<File | null>(null);
  const [preview, setPreview] = useState<string | null>(null);
  const [name, setName] = useState("");
  const [notes, setNotes] = useState("");
  const [error, setError] = useState<string | null>(null);

  const { data: rows = [] } = useQuery({
    queryKey: ["archives-today"],
    queryFn: async () => {
      const { data, error: err } = await supabase
        .from("archives")
        .select("id, name, notes, created_at, created_by_name")
        .gte("created_at", todayStartISO())
        .order("created_at", { ascending: false });
      if (err) throw err;
      return data;
    },
  });

  const save = useMutation({
    mutationFn: async () => {
      if (!staff) throw new Error("الجلسة غير صالحة");
      if (!file) throw new Error("التقط صورة أولاً");
      const base64 = await processImage(file, name.trim(), notes.trim());
      const { error: err } = await supabase.from("archives").insert({
        name: name.trim() || null,
        notes: notes.trim() || null,
        image_base64: base64,
        created_by: staff.id,
        created_by_name: staff.name,
      });
      if (err) throw err;
    },
    onSuccess: () => {
      setFile(null);
      setPreview(null);
      setName("");
      setNotes("");
      queryClient.invalidateQueries({ queryKey: ["archives-today"] });
      toast.success("تم حفظ الصورة في أرشيف اليوم");
    },
    onError: (e: Error) => setError(e.message),
  });

  const remove = useMutation({
    mutationFn: async (id: string) => {
      const { error: err } = await supabase.from("archives").delete().eq("id", id);
      if (err) throw err;
    },
    onSuccess: () => queryClient.invalidateQueries({ queryKey: ["archives-today"] }),
  });

  const [migrating, setMigrating] = useState(false);
  async function handleMigrate() {
    setMigrating(true);
    try {
      const r = await migrate();
      if (r.sent) {
        toast.success(`تم ترحيل ${r.count} صورة إلى التليجرام وحذفها من الأرشيف المؤقت`);
        queryClient.invalidateQueries({ queryKey: ["archives-today"] });
      } else if (r.reason === "empty") {
        toast.warning("لا توجد صور في أرشيف اليوم");
      } else if (r.reason === "not_linked") {
        toast.warning("بوت التليجرام غير مربوط بعد — اربطه من واجهة الإدارة");
      } else {
        toast.error(`تعذر الترحيل: ${r.reason}`);
      }
    } finally {
      setMigrating(false);
    }
  }

  return (
    <AppShell title="الأرشفة اليومية" subtitle="تصوير وأرشفة وترحيل للتليجرام" backTo="/dashboard">
      {staff?.role === "admin" || staff?.role === "manager" ? <DailyReport /> : null}
      <div className="grid gap-5 lg:grid-cols-2">
        <div className="panel space-y-4 p-5">
          <h2 className="flex items-center gap-2 font-bold">
            <Camera className="size-5 text-primary" />
            أرشفة جديدة
          </h2>

          <input
            ref={fileRef}
            type="file"
            accept="image/*"
            capture="environment"
            className="hidden"
            onChange={(e) => {
              const f = e.target.files?.[0] ?? null;
              setFile(f);
              setPreview(f ? URL.createObjectURL(f) : null);
            }}
          />
          <Button type="button" variant="secondary" className="w-full gap-2" onClick={() => fileRef.current?.click()}>
            <Camera className="size-4" />
            {file ? "إعادة التقاط الصورة" : "فتح الكاميرا والتقاط صورة"}
          </Button>
          {preview ? <img src={preview} alt="معاينة" className="w-full rounded-md border border-border" /> : null}

          <div className="space-y-1.5">
            <Label htmlFor="aname">اسم الصورة (اختياري)</Label>
            <Input id="aname" value={name} onChange={(e) => setName(e.target.value)} maxLength={120} />
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="anotes">ملاحظات (اختياري)</Label>
            <Textarea id="anotes" value={notes} onChange={(e) => setNotes(e.target.value)} maxLength={500} rows={2} />
          </div>

          {error ? (
            <p className="rounded-md border border-destructive/40 bg-destructive/10 px-3 py-2 text-sm">{error}</p>
          ) : null}

          <Button className="w-full gap-2" disabled={save.isPending || !file} onClick={() => { setError(null); save.mutate(); }}>
            {save.isPending ? <Loader2 className="size-4 animate-spin" /> : <ArchiveRestore className="size-4" />}
            حفظ في أرشيف اليوم
          </Button>
        </div>

        <div className="panel space-y-4 p-5">
          <div className="flex items-center justify-between">
            <h2 className="font-bold">الأرشيف القديم — صور اليوم ({rows.length})</h2>
            <Button variant="default" size="sm" className="gap-1.5" disabled={migrating || rows.length === 0} onClick={handleMigrate}>
              {migrating ? <Loader2 className="size-4 animate-spin" /> : <Send className="size-4" />}
              ترحيل الأرشيف
            </Button>
          </div>
          <p className="text-xs text-muted-foreground">
            عند الترحيل تُدمج صور اليوم في ملف PDF باسم تاريخ اليوم وتُرسل لبوت التليجرام ثم تُحذف تلقائياً. وإن لم
            تُرحّل يدوياً، يقوم النظام بذلك آلياً كل ليلة الساعة 12.
          </p>
          <div className="space-y-2">
            {rows.map((r) => (
              <div key={r.id} className="flex items-center justify-between gap-2 rounded-md border border-border bg-secondary/40 px-3 py-2 text-sm">
                <div>
                  <p className="font-semibold">{r.name ?? "بدون اسم"}</p>
                  <p className="text-xs text-muted-foreground">
                    {r.notes ?? "—"} · {new Date(r.created_at).toLocaleTimeString("ar-EG")} · {r.created_by_name}
                  </p>
                </div>
                <Button
                  type="button"
                  variant="ghost"
                  size="icon"
                  aria-label="حذف"
                  onClick={() => remove.mutate(r.id)}
                >
                  <Trash2 className="size-4 text-destructive" />
                </Button>
              </div>
            ))}
            {rows.length === 0 ? (
              <p className="py-6 text-center text-sm text-muted-foreground">لا توجد صور مؤرشفة اليوم بعد.</p>
            ) : null}
          </div>
        </div>
      </div>
    </AppShell>
  );
}
