import { useState } from "react";
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { Loader2, Search, Send } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { QrScanner } from "@/components/QrScanner";
import { supabase } from "@/integrations/supabase/client";

type Info = { qr_code: string; material: string; material_spec: string | null; party_name: string | null; item_count: number; remaining: number };

/** تسليم ألواح درفلة الأمانة برمزها (D..) بدل إدخال المواصفات */
export function RolledTrustExport() {
  const qc = useQueryClient();
  const [code, setCode] = useState("");
  const [info, setInfo] = useState<Info | null>(null);
  const [msg, setMsg] = useState<{ ok: boolean; text: string } | null>(null);
  const find = useMutation({
    mutationFn: async (c: string) => {
      const { data, error } = await supabase.rpc("get_rolled_trust", { p_code: c });
      if (error) throw error;
      if (!data) throw new Error("لا يوجد درفلة أمانة بهذا الرمز");
      return data as unknown as Info;
    },
    onSuccess: (d) => { setInfo(d); setMsg(null); },
    onError: (e: Error) => { setInfo(null); setMsg({ ok: false, text: e.message }); },
  });
  const send = useMutation({
    mutationFn: async () => {
      const { error } = await supabase.rpc("export_rolled_trust", { p_code: info!.qr_code, p_notes: "" });
      if (error) throw error;
    },
    onSuccess: () => {
      setMsg({ ok: true, text: `تم تصدير ${info!.qr_code}` }); setInfo(null); setCode("");
      qc.invalidateQueries({ queryKey: ["movements"] });
    },
    onError: (e: Error) => setMsg({ ok: false, text: e.message }),
  });
  const lookup = (c: string) => { const v = c.trim().toUpperCase(); setCode(v); if (v) find.mutate(v); };
  return (
    <section className="panel space-y-3 p-5">
      <Label htmlFor="dcode">تصدير درفلة أمانة بالرمز</Label>
      <div className="flex flex-wrap gap-2">
        <Input id="dcode" value={code} onChange={(e) => setCode(e.target.value.toUpperCase())} placeholder="D12" className="min-w-32 flex-1" />
        <Button type="button" variant="secondary" className="gap-2" disabled={!code.trim() || find.isPending} onClick={() => lookup(code)}>
          {find.isPending ? <Loader2 className="size-4 animate-spin" /> : <Search className="size-4" />}بحث
        </Button>
        <QrScanner onResult={lookup} />
      </div>
      {info ? (
        <div className="space-y-3 rounded-md bg-secondary/40 p-3 text-sm">
          <p className="font-bold">{info.material} — {info.material_spec ?? "—"}</p>
          <p>صاحب الأمانة: {info.party_name ?? "—"} · العدد: {info.item_count > 0 ? info.item_count : "---"} · الوزن: {Number(info.remaining).toLocaleString("ar-EG")} كغ</p>
          <Button type="button" className="w-full gap-2" disabled={send.isPending || info.remaining <= 0} onClick={() => send.mutate()}>
            {send.isPending ? <Loader2 className="size-4 animate-spin" /> : <Send className="size-4" />}تصدير كامل الرمز
          </Button>
        </div>
      ) : null}
      {msg ? <p role="status" className={`text-sm ${msg.ok ? "text-success" : "text-destructive"}`}>{msg.text}</p> : null}
    </section>
  );
}
