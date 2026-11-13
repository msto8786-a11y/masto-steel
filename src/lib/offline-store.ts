import type { Vault } from "./offline-model";

export type LockedVault = { version: 1; id: string; label: string; salt: string; iv: string; encrypted: string };
const encode = (b: Uint8Array) => btoa(Array.from(b, c => String.fromCharCode(c)).join(""));
const decode = (s: string) => Uint8Array.from(atob(s), c => c.charCodeAt(0));
async function db() {
  return new Promise<IDBDatabase>((resolve, reject) => {
    const r = indexedDB.open("masto-offline-v1", 1);
    r.onupgradeneeded = () => r.result.createObjectStore("vaults", { keyPath: "id" });
    r.onsuccess = () => resolve(r.result); r.onerror = () => reject(r.error);
  });
}
async function request<T>(write: boolean, fn: (s: IDBObjectStore) => IDBRequest): Promise<T> {
  const database = await db();
  return new Promise((resolve, reject) => {
    const tx = database.transaction("vaults", write ? "readwrite" : "readonly");
    const r = fn(tx.objectStore("vaults"));
    tx.oncomplete = () => { database.close(); resolve(r.result as T); };
    tx.onerror = () => { database.close(); reject(tx.error); };
    tx.onabort = () => { database.close(); reject(tx.error ?? new Error("لم يتم الحفظ المحلي")); };
  });
}
export const listVaults = () => request<LockedVault[]>(false, s => s.getAll());
export const readLocked = (id: string) => request<LockedVault | undefined>(false, s => s.get(id));
export const storeLocked = (v: LockedVault) => request<IDBValidKey>(true, s => s.put(v));
async function derive(pin: string, salt: Uint8Array) {
  const material = await crypto.subtle.importKey("raw", new TextEncoder().encode(pin), "PBKDF2", false, ["deriveKey"]);
  return crypto.subtle.deriveKey({ name: "PBKDF2", salt: salt as BufferSource, iterations: 310000, hash: "SHA-256" }, material, { name: "AES-GCM", length: 256 }, false, ["encrypt", "decrypt"]);
}
export async function newKey(pin: string) {
  if (pin.length < 8) throw new Error("رمز الحماية المحلي لا يقل عن 8 أحرف أو أرقام");
  const salt = crypto.getRandomValues(new Uint8Array(16));
  return { key: await derive(pin, salt), salt: encode(salt) };
}
export async function seal(v: Vault, key: CryptoKey, salt: string): Promise<LockedVault> {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const id = `${v.account.id}:${v.warehouse.id}`;
  const encrypted = await crypto.subtle.encrypt({ name: "AES-GCM", iv, additionalData: new TextEncoder().encode(id) }, key, new TextEncoder().encode(JSON.stringify(v)));
  return { version: 1, id, label: `${v.account.name} · ${v.warehouse.name}`, salt, iv: encode(iv), encrypted: encode(new Uint8Array(encrypted)) };
}
export async function unlock(v: LockedVault, pin: string) {
  try {
    const key = await derive(pin, decode(v.salt));
    const vault = await unlockWithKey(v,key);
    return { vault, key };
  } catch { throw new Error("رمز الحماية غير صحيح أو النسخة تالفة"); }
}
export async function unlockWithKey(v: LockedVault,key: CryptoKey) {
  const plain = await crypto.subtle.decrypt({ name: "AES-GCM", iv: decode(v.iv) as BufferSource, additionalData: new TextEncoder().encode(v.id) }, key, decode(v.encrypted) as BufferSource);
  const vault = JSON.parse(new TextDecoder().decode(plain)) as Vault;
  if (vault.version !== 1 || `${vault.account.id}:${vault.warehouse.id}` !== v.id || !Array.isArray(vault.operations)) throw new Error("نسخة غير صالحة");
  return vault;
}
export async function persistentStorage() {
  if (!navigator.storage?.persist) return false;
  return navigator.storage.persist();
}