import { useEffect, useRef, useState } from "react";
import { createFileRoute, Link } from "@tanstack/react-router";
import { useServerFn } from "@tanstack/react-start";
import { CloudOff, LockKeyhole, RefreshCw, Download, Upload, Printer } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { OfflineConflict } from "@/components/OfflineConflict";
import { OfflineEntry } from "@/components/OfflineEntry";
import { QrTicket } from "@/components/QrTicket";
import { canRecord, localCode, parseOperation, projectVault, validateLocal, type OfflineType, type Vault } from "@/lib/offline-model";
import { listVaults, newKey, persistentStorage, readLocked, seal, storeLocked, unlock, unlockWithKey, type LockedVault } from "@/lib/offline-store";
import { downloadSnapshot, onlineIdentity, synchronizeVault } from "@/lib/offline-sync";
import { groupInventory } from "@/lib/inventory";
import { damascusDay, dayBounds, type DailySnapshot } from "@/lib/daily-report";
import { deliverOfflineBatch } from "@/lib/offline-delivery.functions";

export const Route = createFileRoute("/offline")({
  head: () => ({ meta: [{ title:"العمل دون اتصال | ماستو ستيل" },{name:"description",content:"مساحة عمل محلية محمية للمستودع مع حفظ العمليات والمزامنة عند عودة الاتصال."},{property:"og:title",content:"العمل دون اتصال | ماستو ستيل"},{property:"og:description",content:"حفظ الوارد والصادر والدرفلة والفواتير والأمانات على الجهاز ومزامنتها بأمان."},{property:"og:type",content:"website"},{name:"twitter:card",content:"summary_large_image"}] }),
  component: OfflinePage,
});
const names: Record<OfflineType,string> = {import:"وارد",export:"صادر",rolling:"درفلة",invoice:"فاتورة",verify:"تأكيد حركة",invoice_verify:"تأكيد فاتورة",archive:"أرشيف",customer_receive:"استلام أمانة",customer_flatten:"تفريد أمانة",customer_deliver:"تسليم أمانة",customer_verify:"تأكيد أمانة"};
const stateNames = {pending:"بانتظار المزامنة",synced:"تمت المزامنة",conflict:"تحتاج مراجعة",blocked:"معلقة على عملية سابقة"};
function OfflinePage() {
  const deliver=useServerFn(deliverOfflineBatch);
  const [locked, setLocked] = useState<LockedVault[]>([]);
  const [vault, setVault] = useState<Vault|null>(null);
  const [identity, setIdentity] = useState<Awaited<ReturnType<typeof onlineIdentity>>|null>(null);
  const [id, setId] = useState("");
  const [warehouse, setWarehouse] = useState("");
  const [pin, setPin] = useState("");
  const [confirm, setConfirm] = useState("");
  const [busy, setBusy] = useState(false);
  const [online, setOnline] = useState(true);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const [tab, setTab] = useState<"inventory"|"journal"|"customers"|"invoices"|"scrap"|"entry">("inventory");
  const [type, setType] = useState<OfflineType>("import");
  const [selected, setSelected] = useState("");
  const [day, setDay] = useState("");
  const [showEnroll, setShowEnroll] = useState(false);
  const [editing, setEditing] = useState<string|null>(null);
  const key = useRef<CryptoKey|null>(null), salt = useRef("");
  const current = useRef<Vault|null>(null), syncing = useRef(false), saving = useRef(false);
  useEffect(()=>{current.current=vault;},[vault]);
  useEffect(()=>{ setDay(damascusDay()); void listVaults().then(setLocked).catch(()=>setError("التخزين المحلي غير متاح في هذا المتصفح")); const update=()=>setOnline(navigator.onLine); update();window.addEventListener("online",update);window.addEventListener("offline",update);return()=>{window.removeEventListener("online",update);window.removeEventListener("offline",update);};},[]);
  async function persist(v: Vault) {
    if(!key.current)throw new Error("النسخة مقفلة");
    const activeKey=key.current;
    await navigator.locks.request(`masto-write-${v.account.id}:${v.warehouse.id}`,async()=>{
      const latest=await readLocked(`${v.account.id}:${v.warehouse.id}`);
      if(latest){const existing=await unlockWithKey(latest,activeKey);const have=new Map(v.operations.map(o=>[o.id,o]));if(existing.operations.some(o=>!have.has(o.id)||(o.state==="synced"&&have.get(o.id)?.state!=="synced")||(o.supersededBy&&have.get(o.id)?.supersededBy!==o.supersededBy)))throw new Error("توجد عمليات أحدث في نافذة أخرى؛ اقفل النسخة وافتحها مجدداً");}
      await storeLocked(await seal(v,activeKey,salt.current));
    });
  }
  async function run(action:()=>Promise<void>){setBusy(true);setError("");setNotice("");try{await action();}catch(e){setError(e instanceof Error?e.message:(e as {message?:string}).message||"تعذر إكمال العملية");}finally{setBusy(false);}}
  async function sync() {
    if(syncing.current||saving.current||!current.current)return;
    syncing.current=true;setBusy(true);setError("");
    try { await navigator.locks.request(`masto-sync-${current.current.account.id}`,{ifAvailable:true},async lock=>{if(!lock)throw new Error("المزامنة تعمل في نافذة أخرى"); const v=current.current;if(!v)return;const next=await synchronizeVault(v,persist,v=>{current.current=v;setVault(v);});
      if(next.operations.every(o=>o.state==="synced"||o.supersededBy)){
        const due=next.operations.filter(o=>o.state==="synced"&&o.notification!=="sent").slice(0,100);
        if(due.length){try{const delivery=await deliver({data:{warehouse:next.warehouse.id,operations:due.map(o=>o.id)}});for(const o of due){const day=damascusDay(new Date(o.at));const ok=delivery.reports.some(r=>r.day===day&&r.sent)&& (o.type!=="invoice"||delivery.invoices.some(i=>i.operation===o.id&&i.sent));o.notification=ok?"sent":"pending";o.notificationError=ok?"":"لم يكتمل إرسال البوت؛ سيُعاد عند المزامنة";}}catch{for(const o of due){o.notification="pending";o.notificationError="تعذر إرسال البوت؛ سيُعاد عند المزامنة";}}await persist(next);current.current=next;setVault(next);}
      }
    });setNotice("اكتملت محاولة المزامنة؛ راجع حالات العمليات"); }
    catch(e){setError(e instanceof Error?e.message:"تعذرت المزامنة");}finally{syncing.current=false;setBusy(false);}
  }
  useEffect(()=>{if(vault&&online&&vault.operations.some(o=>o.state==="pending"&&!o.supersededBy))void sync();},[online,!!vault,vault?.operations.length]);
  async function save(type: OfflineType, raw: Record<string,unknown>) {
    if(syncing.current||saving.current)throw new Error("انتظر اكتمال العملية الحالية");
    const v=current.current;if(!v)throw new Error("افتح النسخة المحلية");
    const data=parseOperation(type,raw);validateLocal(v,type,data);
    if((type==="import"||type==="export")&&/رول|روله|لفة/.test(String(data["material"])))data["item_count"]=0;
    const op={id:crypto.randomUUID(),type,data,at:new Date().toISOString(),state:"pending" as const};
    const next={...v,operations:[...v.operations,op]};
    saving.current=true;
    try{await persist(next);current.current=next;setVault(next);setSelected(op.id);setNotice("حُفظت العملية على الجهاز");}finally{saving.current=false;}
  }
  async function correctConflict(raw: Record<string,unknown>) {
    const v=current.current;if(!v||!editing)throw new Error("اختر العملية");
    const old=v.operations.find(o=>o.id===editing);
    if(!old||old.state!=="conflict"||old.supersededBy)throw new Error("التصحيح للعمليات المتعارضة فقط");
    const data=parseOperation(old.type,raw);
    const replacement={id:crypto.randomUUID(),type:old.type,data,at:old.at,state:"pending" as const};
    const next=structuredClone(v);const previous=next.operations.find(o=>o.id===old.id);if(!previous)return;previous.supersededBy=replacement.id;
    next.operations.splice(next.operations.indexOf(previous)+1,0,replacement);
    validateLocal({...next,operations:next.operations.filter(o=>o.id!==replacement.id&&o.at<=old.at)},old.type,data);
    await persist(next);current.current=next;setVault(next);setEditing(null);setNotice("حُفظ تصحيح مستقل؛ بقيت العملية الأصلية في السجل");
  }
  async function enroll() {
    if(!identity)throw new Error("تحقق من الحساب أولاً");
    if(pin!==confirm)throw new Error("رمزا الحماية غير متطابقين");
    const wh=identity.warehouses.find(w=>w.id===warehouse);if(!wh)throw new Error("اختر المستودع");
    const existing=await readLocked(`${identity.account.id}:${wh.id}`);if(existing)throw new Error("يوجد تجهيز محفوظ لهذا الحساب والمستودع؛ افتحه بدلاً من استبداله");
    const material=await newKey(pin);
    const snapshot=await downloadSnapshot(wh.id);
    // Ensure font and route are available before declaring enrollment complete.
    const font=await fetch("/offline-report-font.ttf");if(!font.ok)throw new Error("تعذر تجهيز خط التقرير");await font.arrayBuffer();
    const v:Vault={version:1,account:{...identity.account,services:wh.services??[]},warehouse:{id:wh.id,name:wh.name},downloadedAt:new Date().toISOString(),snapshot,operations:[]};
    key.current=material.key;salt.current=material.salt;await persist(v);
    const durable=await persistentStorage();setVault(v);current.current=v;setPin("");setConfirm("");setLocked(await listVaults());setShowEnroll(false);
    setNotice(durable?"تم تجهيز الجهاز وحفظ البيانات":"تم تجهيز الجهاز؛ المتصفح لم يضمن الاحتفاظ الدائم، احفظ نسخة احتياطية");
  }
  async function open(){const l=locked.find(v=>v.id===id);if(!l)throw new Error("اختر نسخة محفوظة");const r=await unlock(l,pin);key.current=r.key;salt.current=l.salt;current.current=r.vault;setVault(r.vault);setPin("");}
  async function backup(){if(!vault)return;await persist(vault);const l=await readLocked(`${vault.account.id}:${vault.warehouse.id}`);if(!l)return;download(new Blob([JSON.stringify(l)],{type:"application/json"}),`masto-backup-${day}.json`);}
  function download(blob: Blob,name: string){const url=URL.createObjectURL(blob);const a=document.createElement("a");a.href=url;a.download=name;a.click();setTimeout(()=>URL.revokeObjectURL(url),10000);}
  async function importBackup(file:File){if(file.size>200000000)throw new Error("النسخة كبيرة جداً");const l=JSON.parse(await file.text()) as LockedVault;const r=await unlock(l,pin);const existing=await readLocked(l.id);if(existing){const old=await unlock(existing,pin);const merged=new Map(old.vault.operations.map(o=>[o.id,o]));for(const o of r.vault.operations){const prev=merged.get(o.id);if(prev&&(prev.type!==o.type||JSON.stringify(prev.data)!==JSON.stringify(o.data)))throw new Error("تعارض بيانات النسخة الاحتياطية");if(!prev)merged.set(o.id,o);}old.vault.operations=[...merged.values()].sort((a,b)=>a.at.localeCompare(b.at));await storeLocked(await seal(old.vault,old.key,existing.salt));}else await storeLocked(l);setLocked(await listVaults());setNotice("استُعيدت النسخة دون تكرار العمليات");}
  async function report(){if(!vault)return;const s=projectVault(vault);const {end}=dayBounds(day);const bytes=await fetch("/offline-report-font.ttf").then(r=>r.arrayBuffer());const {generateOfflinePdf}=await import("@/lib/offline-pdf");const snapshot:DailySnapshot={day,cutoff:end,generatedAt:new Date().toISOString(),warehouses:[vault.warehouse],movements:s.movements,invoices:s.invoices,rolling:s.rolling.map(j=>({...j,sheets:s.sheets.filter(r=>r.job_id===j.id).map(r=>({...r,output:{qr_code:s.movements.find(m=>m.id===r.output_movement_id)?.qr_code??""}})),movement:s.movements.find(m=>m.id===j.movement_id)??null})),audits:s.audits,archives:s.archives.filter(r=>damascusDay(new Date(r.created_at))===day),customerCoilEvents:s.events};const pdf=await generateOfflinePdf(snapshot,new Uint8Array(bytes));download(new Blob([pdf.bytes as BlobPart],{type:"application/pdf"}),`masto-local-${day}.pdf`);}
  const s=vault?projectVault(vault):null;
  const groups=s?groupInventory(s.movements.filter(r=>r.stock_class!=="scrap")).filter(g=>g.balW>.001):[];
  const operation=vault?.operations.find(o=>o.id===selected);
  const editOperation=vault?.operations.find(o=>o.id===editing);
  const pending=vault?.operations.filter(o=>o.state!=="synced"&&!o.supersededBy).length??0;
  return <div className="min-h-screen"><div className="hazard-bar h-1.5 no-print"/><header className="border-b border-border px-4 py-4 no-print"><div className="mx-auto flex max-w-7xl flex-wrap items-center justify-between gap-3"><div><h1 className="flex items-center gap-2 text-xl font-bold"><CloudOff className="size-6 text-primary"/>ماستو ستيل · العمل المحلي</h1><p className="mt-1 text-xs text-muted-foreground">{vault?`${vault.account.name} · ${vault.warehouse.name}`:"مساحة الجهاز المحمية"}</p></div><div className="flex items-center gap-2"><span className={online?"text-success text-sm":"text-warning text-sm"}>{online?"متصل":"دون إنترنت"}</span>{vault?<Button variant="outline" onClick={()=>{key.current=null;current.current=null;setVault(null);setSelected("");}}><LockKeyhole className="size-4"/>قفل</Button>:null}<Button variant="ghost" asChild><Link to="/">الدخول للنظام</Link></Button></div></div></header>
    <main className="mx-auto max-w-7xl space-y-5 px-4 py-5 sm:px-6">
      {error?<p role="alert" className="rounded-md border border-destructive p-3 text-sm text-destructive">{error}</p>:null}{notice?<p role="status" className="text-sm text-success">{notice}</p>:null}
      {!vault?<div className="mx-auto max-w-lg space-y-5"><h2 className="text-lg font-bold">فتح النسخة المحلية</h2><div className="space-y-2"><Label htmlFor="local-vault">الحساب والمستودع</Label><select id="local-vault" value={id} onChange={e=>setId(e.target.value)} className="h-10 w-full rounded-md border border-input bg-secondary px-3"><option value="">اختر النسخة</option>{locked.map(v=><option key={v.id} value={v.id}>{v.label}</option>)}</select><Label htmlFor="local-pin">رمز حماية الجهاز</Label><Input id="local-pin" type="password" autoComplete="off" value={pin} onChange={e=>setPin(e.target.value)}/><Button disabled={busy||!id||!pin} onClick={()=>run(open)}><LockKeyhole className="size-4"/>فتح</Button></div>
      <div className="flex flex-wrap gap-2 border-t border-border pt-4"><Button variant="secondary" disabled={!online||busy} onClick={()=>run(async()=>{const i=await onlineIdentity();setIdentity(i);setWarehouse(i.warehouses[0]?.id??"");setShowEnroll(true);})}>تجهيز هذا الجهاز</Button><Label className="inline-flex cursor-pointer items-center gap-2 text-sm" htmlFor="restore-local"><Upload className="size-4"/>استعادة نسخة محمية</Label><Input id="restore-local" type="file" accept="application/json" className="hidden" onChange={e=>{const f=e.target.files?.[0];if(f)void run(()=>importBackup(f));}}/></div>
      {showEnroll&&identity?<div className="space-y-3 border-t border-border pt-4"><h3 className="font-semibold">{identity.account.name}</h3><Label htmlFor="enroll-warehouse">المستودع</Label><select id="enroll-warehouse" value={warehouse} onChange={e=>setWarehouse(e.target.value)} className="h-10 w-full rounded-md border border-input bg-secondary px-3">{identity.warehouses.map(w=><option value={w.id} key={w.id}>{w.name}</option>)}</select><Label htmlFor="enroll-pin">رمز حماية محلي جديد · 8 أحرف أو أرقام على الأقل</Label><Input id="enroll-pin" type="password" value={pin} onChange={e=>setPin(e.target.value)}/><Label htmlFor="enroll-confirm">تأكيد الرمز</Label><Input id="enroll-confirm" type="password" value={confirm} onChange={e=>setConfirm(e.target.value)}/><Button disabled={busy} onClick={()=>run(enroll)}>{busy?"جارٍ تنزيل البيانات":"تنزيل وتجهيز"}</Button></div>:null}</div>:<>
        <div className="flex flex-wrap items-end justify-between gap-3 border-b border-border pb-4 no-print"><div><p className="font-semibold">{pending} عملية غير متزامنة</p><p className="text-xs text-muted-foreground">آخر تنزيل: {new Date(vault.downloadedAt).toLocaleString("ar-SY")}</p></div><div className="flex flex-wrap gap-2"><Button disabled={!online||busy} onClick={sync}><RefreshCw className={busy?"size-4 animate-spin":"size-4"}/>مزامنة</Button><Button variant="outline" disabled={busy} onClick={()=>run(backup)}><Download className="size-4"/>نسخة محمية</Button><Input aria-label="تاريخ التقرير المحلي" type="date" className="w-40" value={day} onChange={e=>setDay(e.target.value)}/><Button variant="secondary" disabled={busy} onClick={()=>run(report)}><Printer className="size-4"/>PDF محلي</Button></div></div>
        <nav aria-label="أقسام العمل المحلي" className="flex flex-wrap gap-2 no-print">{([['inventory','المخزون'],['journal','السجلات'],['customers','الأمانات'],['invoices','الفواتير'],['scrap','الهالك'],['entry','عملية جديدة']] as const).filter(([t])=>t!=="entry"||Object.keys(names).some(t=>canRecord(vault.account.role,t as OfflineType,vault.account.services))).map(([t,label])=><Button key={t} variant={tab===t?"default":"outline"} onClick={()=>setTab(t)}>{label}</Button>)}</nav>
        {tab==="entry"?<section className="space-y-4"><div className="flex flex-wrap gap-2">{(Object.keys(names) as OfflineType[]).filter(t=>canRecord(vault.account.role,t,vault.account.services)).map(t=><Button variant={type===t?"default":"secondary"} key={t} onClick={()=>setType(t)}>{names[t]}</Button>)}</div><OfflineEntry key={type} vault={vault} type={type} save={save}/></section>:null}
        {tab==="inventory"?<div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">{groups.map(g=><article key={g.key} className="rounded-md border border-border p-4"><h3 className="font-bold">{g.material}</h3><p className="text-sm text-muted-foreground" dir="ltr">{g.spec}</p><p className="mt-2 text-xl font-bold text-primary">{g.balW.toLocaleString("ar-SY")} كغ</p><p className="text-sm">العدد: {g.balInC-g.balOutC>0?g.balInC-g.balOutC:"—"}</p><p className="mt-2 break-all text-xs text-muted-foreground">{g.items.filter(r=>r.kind==="import").map(r=>r.qr_code).join(" · ")}</p></article>)}{!groups.length?<p className="text-muted-foreground">لا يوجد رصيد محلي</p>:null}</div>:null}
        {tab==="journal"?<section className="space-y-3"><h2 className="font-bold">العمليات المحفوظة على الجهاز</h2>{vault.operations.map(o=><article key={o.id} className="rounded-md border border-border p-3"><div className="flex flex-wrap items-center justify-between gap-2"><Button variant="ghost" className="h-auto min-h-9 max-w-full whitespace-normal break-all text-start" onClick={()=>setSelected(o.id)}>{names[o.type]} · {String(o.result?.["qr_code"]??o.result?.["invoice_number"]??o.result?.["code"]??localCode(o.id))}</Button><span className={o.state==="synced"?"text-success text-xs":"text-warning text-xs"}>{o.supersededBy?"صُححت بعملية مستقلة":stateNames[o.state]}</span></div><p className="text-xs text-muted-foreground">{new Date(o.at).toLocaleString("ar-SY")}</p>{o.error?<p className="text-sm text-destructive">{o.error}</p>:null}{o.notificationError?<p className="text-xs text-warning">{o.notificationError}</p>:null}{o.state==="conflict"&&!o.supersededBy?<Button variant="outline" onClick={()=>{setEditing(o.id);}}>مراجعة وتصحيح</Button>:null}</article>)}{editOperation?<OfflineConflict operation={editOperation} save={correctConflict} cancel={()=>setEditing(null)}/>:null}<h2 className="pt-4 font-bold">الوارد والصادر السابق</h2>{s?.movements.filter(r=>!r.rolling_job_id&&r.stock_class!=="scrap").map(r=><article key={r.id} className="border-b border-border py-2 text-sm"><strong>{r.qr_code} · {r.kind==="import"?"وارد":"صادر"}</strong> · {r.material} · {r.material_spec} · {r.weight} كغ · {r.item_count||"—"}</article>)}</section>:null}
        {tab==="customers"?<section className="space-y-3">{s?.customers.map(o=><article key={o.id} className="rounded-md border border-border p-4"><h3 className="font-bold">{o.code} · {o.owner_name}</h3><p>{o.weight} كغ · {o.thickness}×{o.width}</p><p className="text-sm text-muted-foreground">{o.status==="received"?"رول مستلم":o.status==="ready"?"جاهز للتسليم":"تم التسليم"} · {o.recipient} · هالك {o.scrap_weight} كغ</p><div className="mt-2 space-y-1 text-sm">{(o.sheets as {length:number;weight:number;count:number}[]).map((r,i)=><p key={i}>{o.thickness}×{o.width}×{r.length} · {r.weight} كغ · العدد {r.count||"—"}</p>)}</div></article>)}</section>:null}
        {tab==="invoices"?<section className="space-y-3">{s?.invoices.map(i=><article key={i.id} className="rounded-md border border-border p-4"><h3 className="font-bold">{i.invoice_number} · {i.customer_name}</h3><p className="text-sm">{i.total} كغ · {i.driver_name} · {i.vehicle_number}</p>{i.invoice_items.map(r=><p key={r.id} className="border-t border-border py-2 text-sm">{r.material} · {r.material_spec} · {r.weight} كغ · {r.quantity||"—"}</p>)}</article>)}</section>:null}
        {tab==="scrap"?<section>{s?.rolling.map(j=><article key={j.id} className="border-b border-border py-3"><strong>{j.qr_code}</strong> · هالك {j.scrap_weight} كغ · {j.scrap_notes} · مستهلك {j.consumed_weight} كغ · متبقٍ {j.remaining_weight} كغ</article>)}</section>:null}
        {operation?<section className="space-y-3 border-t border-border pt-4"><h2 className="font-bold">تفاصيل العملية · {names[operation.type]}</h2><QrTicket code={String(operation.result?.["qr_code"]??operation.result?.["invoice_number"]??operation.result?.["code"]??localCode(operation.id))} title={names[operation.type]} lines={Object.entries(operation.data).filter(([k])=>!["image_base64","rows","items","sheets","stock_class","source","warehouse_id","id"].includes(k)).map(([label,value])=>({label:({material:"المادة",material_spec:"المواصفة",weight:"الوزن كغ",item_count:"العدد",party_name:"الطرف",notes:"الملاحظات",owner_name:"صاحب الأمانة",consumed:"المستهلك",scrap:"الهالك",customer_name:"العميل"} as Record<string,string>)[label]??label,value:String(value)}))}/>{["rows","items","sheets"].map(k=>Array.isArray(operation.data[k])?<div key={k} className="space-y-2">{(operation.data[k] as Record<string,unknown>[]).map((r,i)=><p className="text-sm" key={i}>{String(r["material"]??"لوح")} · {String(r["material_spec"]??r["length_cm"]??r["length"]??"—")} · {String(r["weight"]??r["weight_kg"]??0)} كغ · العدد {String(r["count"]??r["quantity"]??r["sheet_count"]??"—")}</p>)}</div>:null)}<Button variant="ghost" onClick={()=>setSelected("")}>إغلاق التفاصيل</Button></section>:null}
      </>}
    </main></div>;
}