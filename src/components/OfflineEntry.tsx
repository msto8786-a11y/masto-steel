import { useState } from "react";
import { Plus, Save, Trash2 } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { QrScanner } from "./QrScanner";
import { parseOperation, projectVault, sourceAvailable, type OfflineType, type Vault } from "@/lib/offline-model";

export function OfflineEntry({ vault, type, save }: { vault: Vault; type: OfflineType; save: (type: OfflineType, data: Record<string,unknown>) => Promise<void> }) {
  const [d, setD] = useState<Record<string,string>>({ material: "رول", weight: "", item_count: "0", thickness: "", width: "", length: "", scrap: "0", scrap_weight: "0" });
  const [rows, setRows] = useState([{ material: "لوح", length: "", weight: "", count: "", thickness: "", width: "" }]);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const s = projectVault(vault);
  const isMovement = type === "import" || type === "export";
  const isCoil = /رول|روله|لفة/.test(d["material"] ?? "");
  const source = s.movements.find(r => r.id === d["source"]);
  const order = s.customers.find(r => r.id === d["id"]);
  const canRows = ["rolling", "invoice", "customer_flatten"].includes(type);
  function field(key: string, label: string, numeric = false, required = true) {
    return <div className="min-w-0 space-y-1" key={key}><Label htmlFor={`offline-${key}`}>{label}</Label><Input id={`offline-${key}`} value={d[key] ?? ""} onChange={e => setD({ ...d, [key]: e.target.value })} type={numeric ? "number" : "text"} min={numeric ? 0 : undefined} step={numeric ? "any" : undefined} maxLength={2000} required={required} /></div>;
  }
  function choose(key: string, label: string, choices: {id:string;label:string}[]) {
    return <div className="space-y-1"><Label htmlFor={`offline-${key}`}>{label}</Label><select required id={`offline-${key}`} value={d[key] ?? ""} onChange={e => setD({...d,[key]:e.target.value})} className="h-10 w-full rounded-md border border-input bg-secondary px-3 text-sm"><option value="">اختر</option>{choices.map(c => <option value={c.id} key={c.id}>{c.label}</option>)}</select></div>;
  }
  async function submit(e: React.FormEvent) {
    e.preventDefault(); setError(""); setBusy(true);
    try {
      let data: Record<string,unknown> = d;
      if (isMovement) data = { material:d["material"], material_spec:[d["thickness"],d["width"],...(isCoil?[]:[d["length"]])].map(Number).join("×"), stock_class:/لوح|ألواح/.test(d["material"] ?? "")?"sheets":"standard", weight:d["weight"],item_count:isCoil?0:d["item_count"]||0,party_name:d["party_name"]||"",notes:d["notes"]||"" };
      if (type === "rolling") {
        if (!source) throw new Error("اختر الرول");
        const dims = (source.material_spec ?? "").split("×");
        data = { source:source.id, consumed:rows.reduce((a,r)=>a+Number(r.weight),0)+Number(d["scrap"]||0), scrap:d["scrap"]||0,scrap_notes:d["notes"]||"",rows:rows.map(r=>({sheet_count:r.count,length_cm:r.length,weight_kg:r.weight,thickness_mm:dims[0] ?? "",width_cm:dims[1] ?? ""})) };
      }
      if (type === "invoice") data = {customer_name:d["customer_name"],driver_name:d["driver_name"]||"",vehicle_number:d["vehicle_number"]||"",items:rows.map(r=>({material:r.material,material_spec:[r.thickness,r.width,r.length].filter(Boolean).map(Number).join("×"),weight:r.weight,quantity:r.count||0}))};
      if (type === "customer_receive") data = {...d,warehouse_id:vault.warehouse.id,notes:d["notes"]||""};
      if (type === "customer_flatten") data = {id:d["id"],sheets:rows.map(r=>({length:r.length,weight:r.weight,count:r.count||0})),scrap_weight:d["scrap_weight"]||0,scrap_notes:d["notes"]||""};
      if (type === "archive") data = { name:d["name"]||"",notes:d["notes"]||"",image_base64:d["image_base64"]||"" };
      await save(type, parseOperation(type,data));
      setD({material:"رول",weight:"",item_count:"0",scrap:"0",scrap_weight:"0"}); setRows([{material:"لوح",length:"",weight:"",count:"",thickness:"",width:""}]);
    } catch(e) { setError(e instanceof Error ? e.message : "تعذر الحفظ المحلي"); } finally {setBusy(false);}
  }
  return <form onSubmit={submit} className="space-y-4 border-b border-border pb-6">
    {isMovement?<div className="grid grid-cols-2 gap-3 sm:grid-cols-3">{field("material","المادة")}{field("thickness","السماكة",true)}{field("width","العرض",true)}{!isCoil?field("length","الطول",true):null}{field("weight","الوزن كغ",true)}{!isCoil?field("item_count","العدد · 0 غير معدود",true,false):null}{field("party_name",type==="import"?"المورد":"المستلم",false,false)}</div>:null}
    {type==="rolling"?<>{choose("source","الرول",s.movements.filter(r=>r.kind==="import"&&r.stock_class==="standard"&&/رول|روله|لفة/.test(r.material)&&sourceAvailable(s.movements,r)>.001).map(r=>({id:r.id,label:`${r.qr_code} · ${r.material_spec} · ${sourceAvailable(s.movements,r)} كغ`})))}<QrScanner onResult={code=>{const r=s.movements.find(r=>r.qr_code===code);if(r)setD({...d,source:r.id});else setError("الرمز غير موجود في النسخة المحلية");}}/>{source?<p className="text-sm text-muted-foreground">{source.material_spec} · المتاح {sourceAvailable(s.movements,source)} كغ</p>:null}{field("scrap","الهالك كغ",true,false)}</>:null}
    {type==="invoice"?<div className="grid gap-3 sm:grid-cols-3">{field("customer_name","العميل")}{field("driver_name","السائق",false,false)}{field("vehicle_number","المركبة",false,false)}</div>:null}
    {type==="customer_receive"?<div className="grid grid-cols-2 gap-3 sm:grid-cols-3">{field("owner_name","صاحب الأمانة")}{field("phone","الهاتف",false,false)}{field("material","المادة")}{field("weight","وزن الرول كغ",true)}{field("thickness","السماكة",true)}{field("width","العرض",true)}</div>:null}
    {["customer_flatten","customer_deliver","customer_verify"].includes(type)?choose("id","الأمانة",s.customers.filter(r=>type==="customer_flatten"?r.status==="received":type==="customer_deliver"?r.status==="ready":r.status!=="received"&&!r.verified_at).map(r=>({id:r.id,label:`${r.code} · ${r.owner_name} · ${r.weight} كغ`}))):null}
    {order?<p className="text-sm text-muted-foreground">{order.thickness}×{order.width} · {order.weight} كغ · {order.owner_name}</p>:null}
    {type==="customer_deliver"?field("recipient","اسم المستلم"):null}
    {type==="customer_flatten"?field("scrap_weight","هالك الأمانة كغ",true,false):null}
    {type==="verify"?choose("id","حركة غير مؤكدة",s.movements.filter(r=>!r.verified&&!r.rolling_job_id&&r.stock_class!=="scrap").map(r=>({id:r.id,label:`${r.qr_code} · ${r.kind==="import"?"وارد":"صادر"} · ${r.material}`}))):null}
    {type==="invoice_verify"?choose("id","فاتورة غير مؤكدة",s.invoices.filter(r=>!r.verified).map(r=>({id:r.id,label:`${r.invoice_number} · ${r.customer_name} · ${r.total} كغ`}))):null}
    {canRows?<div className="space-y-3">{rows.map((r,i)=><div className="grid grid-cols-2 items-end gap-2 border-b border-border py-3 sm:grid-cols-4" key={i}>{(type==="invoice"?["material","thickness","width","length","weight","count"]:["length","weight","count"]).map(key=><div className="min-w-0 space-y-1" key={key}><Label htmlFor={`row-${i}-${key}`}>{({material:"المادة",thickness:"السماكة",width:"العرض",length:"الطول",weight:"الوزن كغ",count:"العدد · اختياري"} as Record<string,string>)[key]}</Label><Input id={`row-${i}-${key}`} required={key!=="count"} type={key==="material"?"text":"number"} min="0" step={key==="count"?"1":"any"} value={r[key as keyof typeof r]} onChange={e=>setRows(rows.map((row,j)=>j===i?{...row,[key]:e.target.value}:row))}/></div>)}<Button type="button" variant="ghost" size="icon" aria-label="إزالة بند غير محفوظ" disabled={rows.length===1} onClick={()=>setRows(rows.filter((_,j)=>j!==i))}><Trash2 className="size-4"/></Button></div>)}<Button type="button" variant="secondary" onClick={()=>setRows([...rows,{material:"لوح",length:"",weight:"",count:"",thickness:"",width:""}])}><Plus className="size-4"/>إضافة بند</Button></div>:null}
    {type==="archive"?<><div className="space-y-1"><Label htmlFor="offline-photo">الصورة</Label><Input id="offline-photo" type="file" accept="image/jpeg,image/png" capture="environment" onChange={async e=>{const file=e.target.files?.[0];if(!file)return;if(file.size>8000000){setError("اختر صورة أصغر من 8 ميغابايت");return;}try{const image=await createImageBitmap(file);const scale=Math.min(1,1400/image.width);const canvas=document.createElement("canvas");canvas.width=Math.round(image.width*scale);canvas.height=Math.round(image.height*scale);const context=canvas.getContext("2d");if(!context)throw new Error("تعذر تجهيز الصورة");context.drawImage(image,0,0,canvas.width,canvas.height);image.close();setD(prev=>({...prev,image_base64:canvas.toDataURL("image/jpeg",.82).split(",")[1]??""}));}catch{setError("تعذر قراءة الصورة");}}}/></div>{field("name","اسم الصورة",false,false)}{d["image_base64"]?<p className="text-sm text-success">الصورة جاهزة للحفظ</p>:null}</>:null}
    {!["verify","invoice_verify","customer_verify","customer_deliver"].includes(type)?<div className="space-y-1"><Label htmlFor="offline-notes">ملاحظات</Label><Textarea id="offline-notes" rows={2} maxLength={2000} value={d["notes"]||""} onChange={e=>setD({...d,notes:e.target.value})}/></div>:null}
    {error?<p role="alert" className="text-sm text-destructive">{error}</p>:null}
    <Button disabled={busy} type="submit"><Save className="size-4"/>{busy?"جارٍ الحفظ":"حفظ على الجهاز"}</Button>
  </form>;
}