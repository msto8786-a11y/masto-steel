import { expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { runInNewContext } from "node:vm";

async function activate({ fail = false } = {}) {
  let handler;
  const deleted = [];
  let unregistered = false;
  const scope = "https://masto.example/";
  const self = { registration: { scope, unregister: async () => { unregistered = true; } }, clients: { claim: async () => {}, matchAll: async () => [] }, skipWaiting() {}, addEventListener(name, callback) { if (name === "activate") handler = callback; } };
  const caches = { keys: async () => { if (fail) throw new Error("storage unavailable"); return ["masto-local-pages-v1", `workbox-precache-v2-${scope}`, "firebase-messaging", "unrelated-cache"]; }, delete: async (name) => { deleted.push(name); } };
  runInNewContext(readFileSync(new URL("../../public/sw.js", import.meta.url), "utf8"), { self, caches });
  let completion;
  handler({ waitUntil(promise) { completion = promise; } });
  await completion.catch(() => {});
  return { deleted, unregistered };
}
test("retired offline worker deletes only app caches and unregisters", async () => {
  expect(await activate()).toEqual({ deleted: ["masto-local-pages-v1", "workbox-precache-v2-https://masto.example/"], unregistered: true });
});
test("retired offline worker still unregisters if cache cleanup fails", async () => {
  expect(await activate({ fail: true })).toEqual({ deleted: [], unregistered: true });
});
