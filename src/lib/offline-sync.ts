import { supabase } from "@/integrations/supabase/client";
import type { Database } from "@/integrations/supabase/types";
import { resolveRole } from "./role-navigation";
import { resolveReferences, type OfflineSnapshot, type Vault } from "./offline-model";

export async function downloadSnapshot(warehouse: string): Promise<OfflineSnapshot> {
  const read = async <K extends keyof Database["public"]["Tables"]>(name: K) => {
    const rows: Database["public"]["Tables"][K]["Row"][] = [];
    for (let from = 0; ; from += 500) {
      const { data, error } = await supabase.from(name).select("*").order("id").range(from, from + 499);
      if (error) throw error;
      rows.push(...data as unknown as Database["public"]["Tables"][K]["Row"][]);
      if (data.length < 500) return rows;
    }
  };
  const [movements, invoices, items, rolling, sheets, customers, events, archives, audits, materials] = await Promise.all([
    read("movements"), read("invoices"), read("invoice_items"), read("rolling_jobs"), read("rolling_sheets"), read("customer_coil_orders"), read("customer_coil_events"), read("archives"), read("audit_logs"), read("materials"),
  ]);
  const jobs = rolling.filter(r => r.warehouse_id === warehouse);
  return { movements: movements.filter(r => r.warehouse_id === warehouse), invoices: invoices.filter(r => r.warehouse_id === warehouse).map(r => ({ ...r, invoice_items: items.filter(i => i.invoice_id === r.id) })), rolling: jobs, sheets: sheets.filter(r => jobs.some(j => j.id === r.job_id)), customers: customers.filter(r => r.warehouse_id === warehouse), events: events.filter(r => r.warehouse_id === warehouse), archives: archives.filter(r => r.warehouse_id === warehouse), audits: audits.filter(a => [...movements.filter(r=>r.warehouse_id===warehouse),...invoices.filter(r=>r.warehouse_id===warehouse),...jobs].some(r=>r.id===a.record_id)), materials };
}
export async function onlineIdentity() {
  const { data, error } = await supabase.auth.getUser();
  if (error || !data.user) throw new Error("سجّل الدخول أثناء الاتصال أولاً");
  const { data: roles, error: re } = await supabase.from("user_roles").select("role,full_name,warehouse_id").eq("user_id", data.user.id);
  if (re) throw re;
  const role = resolveRole(roles ?? []);
  if (!role) throw new Error("لم تحدد صلاحية الحساب");
  const row = roles?.find(r => r.role === role);
  const { data: warehouses, error: we } = await supabase.from("warehouses").select("id,name,services,active").eq("active", true);
  if (we) throw we;
  return { account: { id: data.user.id, name: row?.full_name ?? "مستخدم", role }, warehouses: (warehouses ?? []).filter(w => role === "admin" || role === "modifier" || w.id === row?.warehouse_id) };
}

/** Persist resolved request bytes before sending: retries must replay exactly the same operation. */
export async function synchronizeVault(v: Vault, persist: (v: Vault) => Promise<void>, changed: (v: Vault) => void) {
  const identity = await onlineIdentity();
  if (identity.account.id !== v.account.id) throw new Error("سجّل الدخول بالحساب صاحب النسخة المحلية قبل المزامنة");
  if (!identity.warehouses.some(w => w.id === v.warehouse.id)) throw new Error("لم يعد هذا المستودع متاحاً للحساب");
  let next = structuredClone(v);
  for (const op of next.operations) {
    if (op.state === "synced" || op.supersededBy) continue;
    if (!navigator.onLine) break;
    if (next.operations.some(o => o.state === "conflict" && !o.supersededBy && o.id !== op.id && next.operations.indexOf(o) < next.operations.indexOf(op))) {
      op.state = "blocked"; op.error = "تنتظر معالجة التعارض السابق"; continue;
    }
    try {
      if (!op.syncData) op.syncData = resolveReferences(op, next.operations);
    } catch (e) { op.state = "blocked"; op.error = (e as Error).message; continue; }
    await persist(next);
    const { data, error } = await supabase.rpc("sync_offline_operation", { p_id: op.id, p_warehouse: next.warehouse.id, p_type: op.type, p_occurred: op.at, p_data: op.syncData as Database["public"]["Tables"]["offline_receipts"]["Row"]["payload"] });
    if (error) {
      if (!navigator.onLine || /fetch|network|timeout|JWT|expired|PGRST301/i.test(`${error.message} ${error.code}`)) { op.error = "تعذر الاتصال أو انتهت الجلسة؛ العملية محفوظة لإعادة المحاولة"; break; }
      op.state = "conflict"; op.error = error.message;
    } else { op.result = data as Record<string,unknown>; op.state = "synced"; delete op.error; }
    await persist(next); changed(structuredClone(next));
  }
  // A failed refresh must not cause acknowledged operations to be applied twice locally.
  // Keep confirmed results in the journal and replace snapshot only after every read completes.
  if (navigator.onLine) {
    try { next.snapshot = await downloadSnapshot(next.warehouse.id); next.downloadedAt = new Date().toISOString(); for(const op of next.operations) if(op.state === "synced") op.included = true; }
    catch { await persist(next); changed(structuredClone(next)); throw new Error("حُفظت نتائج المزامنة؛ تعذر تحديث نسخة العرض، أعد المزامنة"); }
  }
  await persist(next); changed(structuredClone(next));
  return next;
}