import { DateRangeFields } from "@/components/DateRangeFields";
import { inDateRange } from "@/lib/date-range";
import { useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { supabase } from "@/integrations/supabase/client";
import { useWarehouses } from "@/lib/session";
import { Input } from "@/components/ui/input";
import type { Database } from "@/integrations/supabase/types";
import { customerEventLabel } from "@/lib/customer-coils";
type Event = Database["public"]["Tables"]["customer_coil_events"]["Row"];
type Order = Database["public"]["Tables"]["customer_coil_orders"]["Row"];
export function CustomerCoilLog() {
  const [from, setFrom] = useState("");
  const [to, setTo] = useState("");
  const { data: warehouses = [] } = useWarehouses();
  const { data: rows = [], isLoading, error } = useQuery({ queryKey: ["customer-coil-events"], queryFn: async () => {
    const rows: Event[] = [];
    for (let from = 0; ; from += 500) {
      const { data, error } = await supabase.from("customer_coil_events").select("*").order("created_at", { ascending: false }).order("id").range(from, from + 499);
      if (error) throw error;
      rows.push(...data);
      if (data.length < 500) return rows;
    }
  } });
  return <section className="space-y-3"><h2 className="text-lg font-bold">سجل درفلة الأمانات</h2><p className="text-sm text-muted-foreground">تاريخ الأمانة وناتجها ومتابعة المحاسب، خارج مخزون الشركة.</p><DateRangeFields id="coil-log" from={from} to={to} onFrom={setFrom} onTo={setTo} />{error ? <p role="alert" className="text-destructive">{error.message}</p> : null}{isLoading ? <p>جارٍ التحميل…</p> : <div className="divide-y divide-border">{rows.filter(e => inDateRange(e.created_at, from, to)).map(e => {
    const o = e.details as unknown as Order;
    return <article key={e.id} className="space-y-1 py-3 text-sm"><strong>{o.code} · {o.owner_name} · {customerEventLabel(e.action)}</strong><p>{o.material} · سماكة {o.thickness} مم · عرض {o.width} م · {o.weight} كغ</p>{o.output_notes ? <p className="whitespace-pre-wrap break-words">الناتج: {o.output_notes}</p> : null}<p className="text-xs text-muted-foreground">{new Date(e.created_at).toLocaleString("en-GB")} · {e.actor_name} · {warehouses.find(w => w.id === e.warehouse_id)?.name}</p></article>;
  })}{!rows.length ? <p className="py-4">لا توجد أحداث أمانات</p> : null}</div>}</section>;
}
