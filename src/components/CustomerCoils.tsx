import { useState } from "react";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { Plus, Save, Trash2, CheckCircle2, Truck } from "lucide-react";
import { supabase } from "@/integrations/supabase/client";
import { useCurrentStaff, useWarehouses } from "@/lib/session";
import { customerStatus, validateCustomerFlatten, type CustomerSheet } from "@/lib/customer-coils";
import type { Database } from "@/integrations/supabase/types";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { QrScanner } from "@/components/QrScanner";
import { QrTicket } from "@/components/QrTicket";

type Order = Database["public"]["Tables"]["customer_coil_orders"]["Row"];
const empty = { owner_name:"",phone:"",material:"رول",weight:"",thickness:"",width:"",notes:"" };
export function CustomerCoils() {
  const {data:staff}=useCurrentStaff();
  const {data:warehouses=[]}=useWarehouses();
  const qc=useQueryClient();
  const [draft,setDraft]=useState(empty);
  const [warehouse,setWarehouse]=useState("");
  const [term,setTerm]=useState("");
  const [status,setStatus]=useState("all");
  const [selected,setSelected]=useState<string|null>(null);
  const [sheets,setSheets]=useState([{length:"",weight:"",count:""}]);
  const [scrap,setScrap]=useState("0");
  const [scrapNotes,setScrapNotes]=useState("");
  const [recipient,setRecipient]=useState("");
  const [busy,setBusy]=useState(false);
  const [error,setError]=useState<string|null>(null);
  const canWrite=staff?.role==="keeper"||staff?.role==="admin";
  const canVerify=staff?.role==="accountant"||staff?.role==="admin";
  const {data:rows=[],isLoading,error:readError}=useQuery({queryKey:["customer-coils"],queryFn:async()=>{
    const rows:Order[]=[];
    for(let from=0;;from+=500) {
      const {data,error}=await supabase.from("customer_coil_orders").select("*").order("created_at",{ascending:false}).order("id").range(from,from+499);
      if(error)throw error; rows.push(...data); if(data.length<500)return rows;
    }
  }});
  const order=rows.find(r=>r.id===selected);
  const filtered=rows.filter(r=>(status==="all"||r.status===status)&&(!warehouse||r.warehouse_id===warehouse)&&[r.code,r.owner_name,r.material].some(v=>v.toLowerCase().includes(term.trim().toLowerCase())));
  async function action(kind:string,data:Record<string,unknown>) {
    setBusy(true);setError(null);
    try {
      const {data:id,error}=await supabase.rpc("customer_coil_action",{_action:kind,_data:data as Database["public"]["Tables"]["customer_coil_events"]["Row"]["details"]});
      if(error)throw error;
      await qc.invalidateQueries({queryKey:["customer-coils"]});setSelected(id);
      if(kind==="receive")setDraft(empty);
    }catch(e){setError(e instanceof Error?e.message:(e as {message?:string}).message||"تعذر الحفظ");}finally{setBusy(false);}
  }
  function open(id:string){setSelected(id);setSheets([{length:"",weight:"",count:""}]);setScrap("0");setScrapNotes("");setRecipient("");setError(null);}
  return <section className="space-y-5">
    <h2 className="text-lg font-bold">أمانات التفريد للغير · خارج مخزون الشركة</h2>
    {canWrite?<form className="space-y-3 border-b border-border pb-5" onSubmit={e=>{e.preventDefault();action("receive",{...draft,warehouse_id:staff?.role==="admin"?warehouse:staff?.warehouse?.id});}}>
      <h3 className="font-semibold">استلام رول أمانة</h3>
      {staff?.role==="admin"?<div className="space-y-1"><Label htmlFor="trust-warehouse">المستودع</Label><select required id="trust-warehouse" value={warehouse} onChange={e=>setWarehouse(e.target.value)} className="h-10 w-full rounded-md border border-input bg-secondary px-3 text-sm"><option value="">اختر المستودع</option>{warehouses.filter(w=>w.active).map(w=><option key={w.id} value={w.id}>{w.name}</option>)}</select></div>:null}
      <div className="grid grid-cols-2 gap-3 sm:grid-cols-3">
        {([["owner_name","صاحب الأمانة"],["phone","الهاتف (اختياري)"],["material","المادة"],["weight","وزن الرول (كغ)"],["thickness","السماكة"],["width","العرض"],["notes","ملاحظات (اختياري)"]] as const).map(([key,label])=><div key={key} className="min-w-0 space-y-1"><Label htmlFor={`trust-${key}`}>{label}</Label><Input id={`trust-${key}`} value={draft[key]} type={["weight","thickness","width"].includes(key)?"number":"text"} step="any" min="0.001" maxLength={key==="notes"?1000:120} required={!["phone","notes"].includes(key)} onChange={e=>setDraft({...draft,[key]:e.target.value})}/></div>)}
      </div><Button disabled={busy||(!staff?.warehouse?.id&&staff?.role!=="admin")} type="submit"><Save className="size-4"/>حفظ الاستلام وإصدار QR</Button>
    </form>:null}
    <div className="flex flex-wrap gap-2"><Input aria-label="بحث الأمانات" placeholder="رمز الأمانة أو صاحبها" className="min-w-40 flex-1" value={term} onChange={e=>setTerm(e.target.value)}/><QrScanner onResult={code=>{setTerm(code);const found=rows.find(r=>r.code===code);if(found)open(found.id);}}/><select aria-label="حالة الأمانة" value={status} onChange={e=>setStatus(e.target.value)} className="h-10 rounded-md border border-input bg-secondary px-3 text-sm"><option value="all">كل الحالات</option>{Object.entries(customerStatus).map(([v,l])=><option key={v} value={v}>{l}</option>)}</select>{!canWrite?<select aria-label="مستودع الأمانة" value={warehouse} onChange={e=>setWarehouse(e.target.value)} className="h-10 rounded-md border border-input bg-secondary px-3 text-sm"><option value="">كل المستودعات</option>{warehouses.map(w=><option key={w.id} value={w.id}>{w.name}</option>)}</select>:null}</div>
    {error||readError?<p role="alert" className="text-sm text-destructive">{error||readError?.message}</p>:null}
    <div className="divide-y divide-border">{isLoading?<p>جارٍ التحميل…</p>:!filtered.length?<p className="py-4 text-muted-foreground">لا توجد أمانات</p>:filtered.map(r=><div key={r.id} className="flex flex-wrap items-center justify-between gap-2 py-3"><div><strong dir="ltr" className="text-primary">{r.code}</strong> · {r.owner_name}<p className="text-sm text-muted-foreground">{r.weight} كغ · {customerStatus[r.status as keyof typeof customerStatus]} · {warehouses.find(w=>w.id===r.warehouse_id)?.name} · {new Date(r.created_at).toLocaleDateString("ar-EG")}</p></div><Button variant="secondary" onClick={()=>open(r.id)}>التفاصيل</Button></div>)}</div>
    {order?<div className="space-y-4 border-t border-border pt-5">
      <h3 className="font-bold">تفاصيل {order.code} · {order.owner_name}</h3>
      <p className="text-sm">{order.material} · <bdi>{order.thickness}×{order.width}</bdi> · {order.weight} كغ · {order.phone||"—"}</p>
      {order.notes?<p className="break-words text-sm text-muted-foreground">{order.notes}</p>:null}
      <p className="text-xs text-muted-foreground">استلمها: {order.created_by_name} · {new Date(order.created_at).toLocaleString("ar-EG")}</p>
      {order.status==="received"&&canWrite?<form className="space-y-3" onSubmit={e=>{e.preventDefault();const values=sheets.map(s=>({length:Number(s.length),weight:Number(s.weight),count:Number(s.count)}));const err=validateCustomerFlatten(Number(order.weight),values,Number(scrap));if(err){setError(err);return;}action("flatten",{id:order.id,sheets:values,scrap_weight:Number(scrap),scrap_notes:scrapNotes});}}>
        <h4 className="font-semibold">تفريد الأمانة</h4>
        <p className="text-sm">السماكة {order.thickness} · العرض {order.width}</p>
        {sheets.map((s,i)=><div key={i} className="flex items-end gap-2"><div className="grid min-w-0 flex-1 grid-cols-3 gap-2">{([["length","الطول"],["weight","الوزن كغ"],["count","العدد"]] as const).map(([k,l])=><div key={k} className="min-w-0 space-y-1"><Label htmlFor={`sheet-${i}-${k}`}>{l}</Label><Input id={`sheet-${i}-${k}`} type="number" min={k==="count"?0:0.001} step={k==="count"?1:"any"} required={k!=="count"} placeholder={k==="count"?"—":""} value={s[k]} onChange={e=>setSheets(sheets.map((x,j)=>i===j?{...x,[k]:e.target.value}:x))}/></div>)}</div><Button type="button" variant="ghost" size="icon" aria-label="إزالة سطر لوح" disabled={sheets.length===1} onClick={()=>setSheets(sheets.filter((_,j)=>j!==i))}><Trash2 className="size-4"/></Button></div>)}
        <Button type="button" variant="secondary" onClick={()=>setSheets([...sheets,{length:"",weight:"",count:""}])}><Plus className="size-4"/>إضافة طول</Button>
        <div className="grid grid-cols-2 gap-3"><div className="space-y-1"><Label htmlFor="trust-scrap">هالك الأمانة (كغ)</Label><Input id="trust-scrap" type="number" min="0" step="any" value={scrap} onChange={e=>setScrap(e.target.value)}/></div><div className="space-y-1"><Label htmlFor="trust-scrap-notes">ملاحظة الهالك</Label><Input id="trust-scrap-notes" value={scrapNotes} maxLength={1000} onChange={e=>setScrapNotes(e.target.value)}/></div></div>
        <p className="text-sm text-muted-foreground">الألواح: {sheets.reduce((a,s)=>a+Number(s.weight),0)} كغ · الفرق: {Number(order.weight)-sheets.reduce((a,s)=>a+Number(s.weight),0)-Number(scrap)} كغ</p>
        <Button type="submit" disabled={busy} className="h-auto min-h-10 max-w-full whitespace-normal"><Save className="size-4 shrink-0"/>حفظ التفريد وإرسال التفاصيل للمحاسبة</Button>
      </form>:null}
      {order.status!=="received"?<><div className="divide-y divide-border">{(order.sheets as unknown as CustomerSheet[]).map((s,i)=><p key={i} className="py-2 text-sm"><bdi>{order.thickness}×{order.width}×{s.length}</bdi> · {s.weight} كغ · العدد {s.count||"—"}</p>)}</div><p className="text-sm">هالك الأمانة: {order.scrap_weight} كغ · {order.scrap_notes||"—"}</p><p className="text-xs text-muted-foreground">التفريد: {order.flattened_at?new Date(order.flattened_at).toLocaleString("ar-EG"):"—"}</p>
      {order.status==="ready"&&canWrite?<form className="flex flex-wrap gap-2" onSubmit={e=>{e.preventDefault();action("deliver",{id:order.id,recipient});}}><Input required aria-label="اسم مستلم الأمانة" placeholder="اسم المستلم" maxLength={120} value={recipient} onChange={e=>setRecipient(e.target.value)} className="min-w-40 flex-1"/><Button disabled={busy} className="h-auto min-h-10 max-w-full whitespace-normal"><Truck className="size-4 shrink-0"/>تسليم الألواح والهالك لصاحب الأمانة</Button></form>:null}
      {order.delivered_at?<p className="text-sm">المستلم: {order.recipient} · {new Date(order.delivered_at).toLocaleString("ar-EG")}</p>:null}
      {order.verified_at?<p className="text-sm text-primary">أكدها {order.verified_by_name} · {new Date(order.verified_at).toLocaleString("ar-EG")}</p>:canVerify?<Button disabled={busy} onClick={()=>action("verify",{id:order.id})}><CheckCircle2 className="size-4"/>تأكيد نسخة المحاسبة</Button>:null}</>:null}
      <div className="max-w-sm"><QrTicket code={order.code} title={order.status==="delivered"?"إيصال تسليم أمانة تفريد للغير":"أمانة تفريد للغير — خارج المخزون"} lines={[{label:"صاحب الأمانة",value:order.owner_name},{label:"المادة",value:order.material},{label:"المواصفة",value:`${order.thickness}×${order.width}`},{label:"وزن الرول",value:`${order.weight} كغ`},...(order.status!=="received"?(order.sheets as unknown as CustomerSheet[]).map((s,i)=>({label:`لوح ${i+1}`,value:`${order.thickness}×${order.width}×${s.length} · ${s.weight} كغ · ${s.count||"—"}`})):[]),...(order.status!=="received"?[{label:"هالك الأمانة",value:`${order.scrap_weight} كغ`}]:[]),...(order.recipient?[{label:"المستلم",value:order.recipient}]:[])]}/></div>
    </div>:null}
  </section>;
}