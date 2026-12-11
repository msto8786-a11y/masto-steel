/** Retire app-shell caching without touching local vaults or messaging workers. */
export function setupServiceWorker() {
  if (typeof window === "undefined" || !("serviceWorker" in navigator)) return;
  void navigator.serviceWorker.getRegistrations().then(async (registrations) => {
    for (const registration of registrations) {
      const appWorker = [registration.active, registration.waiting, registration.installing]
        .some((worker) => worker && new URL(worker.scriptURL).pathname === "/sw.js");
      if (appWorker) {
        // The replacement worker evicts caches before unregistering itself.
        try { await registration.update(); } catch { /* Retry on the next online visit. */ }
      }
    }
  }).catch(() => {});
}
