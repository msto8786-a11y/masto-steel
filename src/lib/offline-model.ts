import { z } from "zod";
import type { Database } from "@/integrations/supabase/types";
import { groupInventory, type InvRow } from "./inventory";
import { validateCustomerFlatten } from "./customer-coils";
import { rollingTotals, validateRolling, type RollingRow } from "./rolling";
import type { Role } from "./role-navigation";

type T = Database["public"]["Tables"];
export type OfflineType = "import" | "export" | "rolling" | "invoice" | "verify" | "invoice_verify" | "archive" | "customer_receive" | "customer_flatten" | "customer_deliver" | "customer_verify";
const positive = z.coerce.number().finite().positive().max(999999999);
const count = z.coerce.number().int().min(0).max(999999999);
const text = z.string().trim().min(1).max(120);
const note = z.string().max(2000).default("");
const sheet = z.object({ length: positive, weight: positive, count });
const schemas = {
  import: z.object({ material: text, material_spec: text, weight: positive, item_count: count, stock_class: z.enum(["standard", "sheets"]), party_name: z.string().max(120).default(""), notes: note }),
  export: z.object({ material: text, material_spec: text, weight: positive, item_count: count, stock_class: z.enum(["standard", "sheets"]), party_name: z.string().max(120).default(""), notes: note }),
  rolling: z.object({ source: z.string().min(1), consumed: positive, scrap: z.coerce.number().finite().min(0), scrap_notes: note, rows: z.array(z.object({ sheet_count: z.string(), length_cm: z.string(), width_cm: z.string(), thickness_mm: z.string(), weight_kg: z.string() })).min(1).max(100) }),
  invoice: z.object({ customer_name: text, driver_name: z.string().max(120).default(""), vehicle_number: z.string().max(40).default(""), items: z.array(z.object({ material: text, material_spec: text, weight: positive, quantity: count })).min(1).max(100) }),
  verify: z.object({ id: z.string().min(1) }),
  invoice_verify: z.object({ id: z.string().min(1) }),
  archive: z.object({ name: z.string().max(120), notes: note, image_base64: z.string().min(1).max(11000000) }),
  customer_receive: z.object({ warehouse_id: z.string().uuid(), owner_name: text, phone: z.string().max(60).default(""), material: text, weight: positive, thickness: positive, width: positive, notes: note }),
  customer_flatten: z.object({ id: z.string().min(1), sheets: z.array(sheet).min(1).max(100), scrap_weight: z.coerce.number().finite().min(0), scrap_notes: note }),
  customer_deliver: z.object({ id: z.string().min(1), recipient: text }),
  customer_verify: z.object({ id: z.string().min(1) }),
};
export type Operation = { id: string; type: OfflineType; at: string; data: Record<string, unknown>; state: "pending" | "synced" | "conflict" | "blocked"; error?: string; result?: Record<string, unknown>; syncData?: Record<string, unknown>; included?: boolean; supersededBy?: string; notification?: "sent" | "pending"; notificationError?: string };
export type OfflineSnapshot = { movements: T["movements"]["Row"][]; invoices: (T["invoices"]["Row"] & { invoice_items: T["invoice_items"]["Row"][] })[]; rolling: T["rolling_jobs"]["Row"][]; sheets: T["rolling_sheets"]["Row"][]; customers: T["customer_coil_orders"]["Row"][]; events: T["customer_coil_events"]["Row"][]; archives: T["archives"]["Row"][]; audits: T["audit_logs"]["Row"][]; materials: T["materials"]["Row"][] };
export type Vault = { version: 1; account: { id: string; name: string; role: Role; services: string[] }; warehouse: { id: string; name: string }; downloadedAt: string; snapshot: OfflineSnapshot; operations: Operation[] };
export const localCode = (id: string) => `O${id.replaceAll("-", "")}`;
export function canRecord(role: Role, type: OfflineType, services: string[]) {
  if (role === "manager") return false;
  if (type === "verify" || type === "invoice_verify" || type === "customer_verify") return role === "admin" || role === "accountant";
  if (role !== "admin" && role !== "keeper") return false;
  const service = type === "rolling" ? "rolling" : type === "invoice" ? "invoice" : type === "archive" ? "archive" : null;
  return role === "admin" || !service || services.includes(service);
}
export function parseOperation(type: OfflineType, data: Record<string, unknown>): Record<string, unknown> {
  const parsed = schemas[type].parse(data) as Record<string,unknown>;
  if(type === "import" || type === "export") {
    const parts = String(parsed["material_spec"]).split("×").map(Number);
    const coil = /رول|روله|لفة/.test(String(parsed["material"]));
    if(parts.length !== (coil ? 2 : 3) || parts.some(p=>!Number.isFinite(p)||p<=0)) throw new Error("أدخل أبعاداً موجبة ومكتملة");
    if(coil) parsed["item_count"] = 0;
  }
  return parsed;
}
export function sourceAvailable(rows: InvRow[], source: InvRow) {
  const own = source.weight - rows.filter(r => r.kind === "export" && r.source_movement_id === source.id).reduce((a, r) => a + r.weight, 0);
  const grouped = rows.filter(r => r.material === source.material && r.material_spec === source.material_spec && r.stock_class === source.stock_class && r.warehouse_id === source.warehouse_id).reduce((a,r) => a + (r.kind === "import" ? r.weight : -r.weight), 0);
  return Math.max(0, Math.min(own, grouped));
}
export function projectVault(v: Vault): OfflineSnapshot {
  const s = structuredClone(v.snapshot);
  const base = (op: Operation) => ({ id: op.id, created_at: op.at, warehouse_id: v.warehouse.id, created_by: v.account.id, created_by_name: v.account.name });
  for (const op of v.operations.filter(o => !o.supersededBy && (o.state !== "synced" || !o.included))) {
    const d = op.data;
    if (op.type === "import" || op.type === "export") {
      s.movements.push({ ...base(op), ...d, kind: op.type, ownership: "owned", qr_code: localCode(op.id), rolling_job_id: null, source_movement_id: null, verified: false, verified_at: null, verified_by_name: null, invoice_number: null } as T["movements"]["Row"]);
    } else if (op.type === "rolling") {
      const source = s.movements.find(r => r.id === d["source"] || r.id === op.syncData?.["source"]);
      if (!source) continue;
      const rows = d["rows"] as RollingRow[];
      const used = Number(d["consumed"]), scrap = Number(d["scrap"]);
      s.rolling.push({ ...base(op), movement_id: source.id, qr_code: source.qr_code, mode: "partial", consumed_weight: used, output_weight: used - scrap, scrap_weight: scrap, scrap_notes: String(d["scrap_notes"]), remaining_weight: sourceAvailable(s.movements, source) - used, request_id: op.id, notes: null } as T["rolling_jobs"]["Row"]);
      s.movements.push({ ...source, ...base(op), id: `${op.id}:used`, kind: "export", weight: used, item_count: 0, qr_code: localCode(op.id), rolling_job_id: op.id, source_movement_id: source.id });
      rows.forEach((r, i) => {
        const id = `${op.id}:sheet:${i}`;
        s.movements.push({ ...source, ...base(op), id, kind: "import", material: "لوح مدرفل", material_spec: `${Number(r.thickness_mm)}×${Number(r.width_cm)}×${Number(r.length_cm)}`, stock_class: "sheets", weight: Number(r.weight_kg), item_count: Number(r.sheet_count || 0), rolling_job_id: op.id, source_movement_id: null, qr_code: `${localCode(op.id)}L${i + 1}` });
        s.sheets.push({ id, job_id: op.id, output_movement_id: id, created_at: op.at, sheet_count: Number(r.sheet_count || 0), length_cm: Number(r.length_cm), width_cm: Number(r.width_cm), thickness_mm: Number(r.thickness_mm), weight_kg: Number(r.weight_kg) } as T["rolling_sheets"]["Row"]);
      });
    } else if (op.type === "invoice") {
      s.invoices.push({ ...base(op), ...d, invoice_number: localCode(op.id), total: (d["items"] as { weight: number }[]).reduce((a,r) => a + r.weight, 0), invoice_items: (d["items"] as Record<string, unknown>[]).map((r,i) => ({ ...r, id: `${op.id}:${i}`, invoice_id: op.id, created_at: op.at, unit_price: null, line_total: null })), verified: false, priced: false } as OfflineSnapshot["invoices"][number]);
    } else if (op.type === "archive") {
      s.archives.push({ ...base(op), ...d } as T["archives"]["Row"]);
    } else if (op.type === "verify") {
      const r = s.movements.find(r => r.id === d["id"] || r.id === op.syncData?.["id"]);
      if (r) { r.verified = true; r.verified_at = op.at; r.verified_by_name = v.account.name; }
    } else if (op.type === "invoice_verify") {
      const r = s.invoices.find(r => r.id === d["id"] || r.id === op.syncData?.["id"]);
      if(r) {r.verified=true;r.verified_at=op.at;r.verified_by_name=v.account.name;}
    } else if (op.type.startsWith("customer_")) {
      let order = s.customers.find(r => r.id === d["id"] || r.id === op.syncData?.["id"]);
      if (op.type === "customer_receive") {
        order = { ...base(op), ...d, code: localCode(op.id), status: "received", sheets: [], scrap_weight: 0, scrap_notes: "", recipient: "", flattened_at: null, delivered_at: null, verified_at: null, verified_by_name: null } as unknown as T["customer_coil_orders"]["Row"];
        s.customers.push(order);
      } else if (order && op.type === "customer_flatten") {
        order.sheets = d["sheets"] as T["customer_coil_orders"]["Row"]["sheets"]; order.scrap_weight = Number(d["scrap_weight"]); order.scrap_notes = String(d["scrap_notes"]); order.status = "ready"; order.flattened_at = op.at;
      } else if (order && op.type === "customer_deliver") {
        order.status = "delivered"; order.recipient = String(d["recipient"]); order.delivered_at = op.at;
      } else if (order && op.type === "customer_verify") {
        order.verified_at = op.at; order.verified_by_name = v.account.name;
      }
      if (order) s.events.push({ id: op.id, order_id: order.id, warehouse_id: v.warehouse.id, created_at: op.at, actor_id: v.account.id, actor_name: v.account.name, action: ({ customer_receive: "received", customer_flatten: "flattened", customer_deliver: "delivered", customer_verify: "verified" } as Record<string,string>)[op.type], details: structuredClone(order) } as unknown as T["customer_coil_events"]["Row"]);
    }
  }
  return s;
}
export function validateLocal(v: Vault, type: OfflineType, d: Record<string, unknown>) {
  if (!canRecord(v.account.role, type, v.account.services)) throw new Error("هذه العملية غير متاحة لهذا الحساب");
  const s = projectVault(v);
  if (type === "export") {
    const rows = s.movements.filter(r => r.stock_class !== "scrap");
    const g = groupInventory(rows).find(g => g.material === d["material"] && g.spec === d["material_spec"] && g.items.some(r => r.stock_class === d["stock_class"]));
    if (!g || Number(d["weight"]) > g.balW + .001) throw new Error("الوزن أكبر من الرصيد المحلي");
    if (Number(d["item_count"]) > Math.max(0, g.balInC - g.balOutC)) throw new Error("العدد أكبر من الرصيد المحلي");
  }
  if (type === "rolling") {
    const source = s.movements.find(r => r.id === d["source"] && r.kind === "import" && r.stock_class === "standard" && /رول|روله|لفة/.test(r.material));
    if (!source) throw new Error("اختر رولاً صالحاً");
    const rows = d["rows"] as RollingRow[], dims = (source.material_spec ?? "").split("×").map(Number);
    if (rows.some(r => Number(r.thickness_mm) !== dims[0] || Number(r.width_cm) !== dims[1])) throw new Error("السماكة والعرض يجب أن يطابقا الرول");
    const err = validateRolling(sourceAvailable(s.movements, source), rollingTotals(sourceAvailable(s.movements, source), "partial", String(d["consumed"]), String(d["scrap"]), rows), rows);
    if (err) throw new Error(err);
  }
  if (["customer_flatten", "customer_deliver", "customer_verify"].includes(type)) {
    const order = s.customers.find(o => o.id === d["id"]);
    if (!order) throw new Error("الأمانة غير موجودة محلياً");
    if (type === "customer_flatten") {
      if (order.status !== "received") throw new Error("هذه الأمانة مفردة سابقاً");
      const err = validateCustomerFlatten(order.weight, d["sheets"] as { length:number;weight:number;count:number }[], Number(d["scrap_weight"]));
      if (err) throw new Error(err);
    }
    if (type === "customer_deliver" && order.status !== "ready") throw new Error("التسليم بعد التفريد فقط");
    if (type === "customer_verify" && order.status === "received") throw new Error("التأكيد بعد التفريد فقط");
  }
}
export function resolveReferences(op: Operation, operations: Operation[]) {
  const d = structuredClone(op.data);
  for (const key of ["id", "source"]) {
    if (typeof d[key] !== "string") continue;
    const value = d[key] as string;
    const exact = operations.find(o => o.id === value);
    let parent = exact ?? operations.find(o => value.startsWith(`${o.id}:sheet:`));
    if(parent?.supersededBy) parent = operations.find(o=>o.id===parent?.supersededBy);
    if (!parent) continue;
    if (parent.state !== "synced" || !parent.result) throw new Error("تنتظر مزامنة العملية الأصلية");
    if (exact) d[key] = parent.result["id"];
    else {
      const i = Number(value.split(":sheet:")[1]);
      const labels = (parent.result["labels"] as { id: string; stock_class: string }[]).filter(r => r.stock_class === "sheets");
      d[key] = labels[i]?.id;
    }
    if (!d[key]) throw new Error("لم يصل الربط الرسمي بعد");
  }
  return d;
}