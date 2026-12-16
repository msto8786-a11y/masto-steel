import { useEffect, useState } from "react";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { useServerFn } from "@tanstack/react-start";
import { Bot, Save, Send, Trash2 } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { useWarehouses } from "@/lib/session";
import { BOT_KINDS, BOT_LABELS, type BotKind } from "@/lib/warehouse-bots";
import { deleteWarehouseBot, listWarehouseBots, saveWarehouseBot, testWarehouseBot } from "@/lib/warehouse-bots.functions";

const sel = "h-10 w-full rounded-md border border-input bg-secondary px-3 text-sm";
const HINT: Record<BotKind, string> = {
  invoice: "تصل إليه فواتير هذا المستودع فقط، ويرد المدير عليها بسعر الطن.",
  archive: "يصل إليه ملف الأرشيف اليومي لهذا المستودع فقط، الساعة 12:07 ليلاً.",
};
type Saved = { id: string; kind: BotKind; username: string; chatId: string; receivesReplies: boolean };

/** بوت فواتير وبوت أرشيف لكل مستودع — من واجهة واحدة للإدارة فقط. */
export function WarehouseBotsManager() {
  const { data: warehouses = [] } = useWarehouses();
  const [wh, setWh] = useState("");
  useEffect(() => { if (!wh && warehouses[0]) setWh(warehouses[0].id); }, [warehouses, wh]);
  const list = useServerFn(listWarehouseBots);
  const { data: bots = [], isLoading, error } = useQuery({ queryKey: ["warehouse-bots", wh], enabled: !!wh, queryFn: () => list({ data: { warehouseId: wh } }) });

  if (!warehouses.length) return <p className="panel p-4 text-sm text-muted-foreground">أضف مستودعاً أولاً من تبويب المستودعات، ثم اضبط بوتاته هنا.</p>;
  return (
    <div className="space-y-4">
      <div className="panel space-y-2 p-4">
        <Label htmlFor="bot-wh">المستودع</Label>
        <select id="bot-wh" className={sel} value={wh} onChange={(e) => setWh(e.target.value)}>
          {warehouses.map((w) => <option key={w.id} value={w.id}>{w.name}</option>)}
        </select>
        <p className="text-xs text-muted-foreground">أنشئ البوت من @BotFather في تيليجرام وانسخ رمزه هنا. لمعرفة معرّف المحادثة: افتح البوت واضغط Start بعد الحفظ، أو استخدم @userinfobot.</p>
      </div>
      {error ? <p className="panel p-4 text-sm text-destructive">تعذر قراءة إعدادات البوتات.</p> : isLoading ? <p className="text-muted-foreground">جارٍ التحميل…</p> : (
        <div className="grid gap-4 md:grid-cols-2">
          {BOT_KINDS.map((kind) => <BotCard key={`${wh}-${kind}`} warehouseId={wh} kind={kind} saved={bots.find((b) => b.kind === kind)} />)}
        </div>
      )}
    </div>
  );
}

function BotCard({ warehouseId, kind, saved }: { warehouseId: string; kind: BotKind; saved: Saved | undefined }) {
  const qc = useQueryClient();
  const save = useServerFn(saveWarehouseBot);
  const test = useServerFn(testWarehouseBot);
  const remove = useServerFn(deleteWarehouseBot);
  const [token, setToken] = useState("");
  const [chatId, setChatId] = useState(saved?.chatId ?? "");
  const [busy, setBusy] = useState(false);
  useEffect(() => { setChatId(saved?.chatId ?? ""); }, [saved?.chatId]);
  const refresh = () => qc.invalidateQueries({ queryKey: ["warehouse-bots", warehouseId] });

  async function run(action: () => Promise<{ ok: boolean; error?: string }>, done: string) {
    setBusy(true);
    try {
      const result = await action();
      if (result.ok) { toast.success(done); setToken(""); await refresh(); }
      else toast.error(result.error ?? "تعذر تنفيذ الطلب");
    } catch { toast.error("تعذر الاتصال، حاول مرة أخرى"); }
    finally { setBusy(false); }
  }

  return (
    <section className="panel space-y-3 p-4">
      <h3 className="flex items-center gap-2 text-lg font-bold"><Bot className="size-5 text-primary" /> {BOT_LABELS[kind]}</h3>
      <p className="text-xs text-muted-foreground">{HINT[kind]}</p>
      <p className="text-sm">
        الحالة: {saved ? (saved.chatId ? <strong className="text-primary">مضبوط ✅</strong> : <strong className="text-accent">ينقصه معرّف المحادثة</strong>) : <strong className="text-accent">غير مضاف — يُستخدم البوت العام</strong>}
        {saved?.username ? <span dir="ltr" className="ms-2 font-mono text-xs">@{saved.username}</span> : null}
      </p>
      {saved && kind === "invoice" && !saved.receivesReplies ? <p className="rounded-md border border-accent/50 bg-accent/10 p-2 text-xs">الفواتير تُرسل، لكن ردود التسعير لا تصل لأن عنوان الموقع ليس آمناً (https). احفظ من جديد بعد تشغيل الموقع على عنوان https.</p> : null}
      <div className="space-y-1.5">
        <Label htmlFor={`${kind}-token`}>رمز البوت (Token)</Label>
        <Input id={`${kind}-token`} dir="ltr" type="password" autoComplete="off" value={token} maxLength={200} onChange={(e) => setToken(e.target.value)} placeholder={saved ? "محفوظ — اتركه فارغاً للإبقاء عليه" : "123456789:AA..."} />
      </div>
      <div className="space-y-1.5">
        <Label htmlFor={`${kind}-chat`}>معرّف المحادثة (Chat ID)</Label>
        <Input id={`${kind}-chat`} dir="ltr" inputMode="numeric" value={chatId} maxLength={40} onChange={(e) => setChatId(e.target.value)} placeholder="-1001234567890" />
      </div>
      <div className="grid grid-cols-2 gap-2 sm:flex">
        <Button className="gap-1.5 sm:flex-1" disabled={busy} onClick={() => run(() => save({ data: { warehouseId, kind, token, chatId } }), "حُفظ البوت")}><Save className="size-4" /> حفظ</Button>
        <Button variant="secondary" className="gap-1.5" disabled={busy || !saved} onClick={() => run(() => test({ data: { warehouseId, kind } }), "وصلت رسالة الاختبار")}><Send className="size-4" /> اختبار</Button>
        {saved ? <Button variant="ghost" className="col-span-2 gap-1.5 text-destructive" disabled={busy} onClick={() => { if (confirm("حذف هذا البوت من المستودع؟ سيعود المستودع إلى البوت العام.")) void run(() => remove({ data: { warehouseId, kind } }), "حُذف البوت"); }}><Trash2 className="size-4" /> حذف</Button> : null}
      </div>
    </section>
  );
}
