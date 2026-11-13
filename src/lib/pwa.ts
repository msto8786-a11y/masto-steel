const SW_URL = "/sw.js";

function isRefusedContext(): boolean {
  if (!import.meta.env.PROD) return true;
  try { if (window.self !== window.top) return true; } catch { return true; }
  const h = window.location.hostname.toLowerCase();
  const label = h.split(".")[0] ?? "";
  const lovHosts = [".lovable.app", ".gpt-eng.com", ".gptengineer.run"];
  if (lovHosts.some((d) => h.endsWith(d))) {
    if (/^(?:id-preview|preview)(?:-[a-z0-9]+)?--.+$/.test(label)) return true;
    if (/^project--.+-dev$/.test(label)) return true;
  }
  if (h === "lovableproject.com" || h.endsWith(".lovableproject.com")) return true;
  if (h === "lovableproject-dev.com" || h.endsWith(".lovableproject-dev.com")) return true;
  if (h === "beta.lovable.dev" || h.endsWith(".beta.lovable.dev")) return true;
  if (new URLSearchParams(window.location.search).get("sw") === "off") return true;
  return false;
}

async function unregisterAppSw() {
  const regs = await navigator.serviceWorker.getRegistrations();
  await Promise.all(
    regs
      .filter((r) => [r.active, r.waiting, r.installing].some((w) => w?.scriptURL.endsWith(SW_URL)))
      .map((r) => r.unregister()),
  );
}

export function setupServiceWorker() {
  if (typeof window === "undefined" || !("serviceWorker" in navigator)) return;
  if (isRefusedContext()) {
    void unregisterAppSw().catch(() => {});
    return;
  }
  // Old app-only REST buckets were not account scoped. Remove those exact legacy buckets,
  // never unrelated messaging worker caches.
  void caches.keys().then(names => Promise.all(names.filter(n => ["data", "pages", "fonts"].includes(n)).map(n => caches.delete(n)))).catch(() => {});
  void navigator.serviceWorker.register(SW_URL, { scope: "/" }).then(reg => {
    if(reg.waiting) reg.waiting.postMessage({ type: "SKIP_WAITING" });
    reg.addEventListener("updatefound", () => {
      const worker = reg.installing;
      worker?.addEventListener("statechange", () => {
        if(worker.state === "installed" && reg.waiting) reg.waiting.postMessage({ type: "SKIP_WAITING" });
      });
    });
  }).catch(() => {});
}
