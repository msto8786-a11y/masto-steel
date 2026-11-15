import { useState } from "react";
import { useMutation } from "@tanstack/react-query";
import { useServerFn } from "@tanstack/react-start";
import { Bot, Loader2 } from "lucide-react";
import { Button } from "@/components/ui/button";
import { getManagerBotLink } from "@/lib/telegram.functions";
import { useWarehouses } from "@/lib/session";

export function ManagerBotLink() {
  const { data: warehouses = [] } = useWarehouses();
  const [wh, setWh] = useState("");
  const fn = useServerFn(getManagerBotLink);
  const m = useMutation({ mutationFn: () => fn({ data: { warehouseId: wh || warehouses[0]!.id } }) });
  return (
    <div className="panel space-y-4 p-5">
      <div className="flex items-center gap-2">
        <Bot className="size-6 text-primary" />
        <h2 className="text-lg font-bold">بوت المدير على تيليجرام</h2>
      </div>
      <p className="text-sm leading-7 text-muted-foreground">
        اكتب للبوت ما حصل بكلامك العادي، مثل «بعنا لورشة أبو خالد بـ 20 مليون بالدين» أو «دفعنا مازوت 500 ألف كاش»، وسيعرض عليك
        القيد لتأكيده قبل التسجيل. ويمكنك سؤاله عن الصندوق والديون.
      </p>
      <label className="block text-sm">
        المستودع الذي تُسجَّل عليه العمليات
        <select className="mt-1 w-full rounded-md border border-border bg-background p-2" value={wh} onChange={(e) => setWh(e.target.value)}>
          {warehouses.map((w: { id: string; name: string }) => (
            <option key={w.id} value={w.id}>{w.name}</option>
          ))}
        </select>
      </label>
      <Button disabled={m.isPending || !warehouses.length} onClick={() => m.mutate()}>
        {m.isPending ? <Loader2 className="size-4 animate-spin" /> : null}
        إنشاء رابط الربط
      </Button>
      {m.error ? <p className="text-sm text-destructive">تعذر إنشاء الرابط: {m.error.message}</p> : null}
      {m.data && !m.data.configured ? <p className="text-sm text-destructive">البوت غير مهيأ.</p> : null}
      {m.data?.configured ? (
        <div className="space-y-2 rounded-md border border-border p-3 text-sm">
          <p>افتح الرابط من حساب تيليجرام الخاص بك واضغط Start:</p>
          <a className="break-all font-bold text-primary underline" href={m.data.link} target="_blank" rel="noreferrer">{m.data.link}</a>
          <p className="text-muted-foreground">الرابط يعمل مرة واحدة ويستبدل أي ربط سابق.</p>
        </div>
      ) : null}
    </div>
  );
}
