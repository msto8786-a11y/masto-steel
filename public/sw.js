// One release-cycle replacement for the retired offline app-shell worker.
self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", (event) => event.waitUntil((async () => {
  try {
    const names = await caches.keys();
    const ownCache = (name) => ["masto-local-pages-v1", "data", "pages", "fonts"].includes(name)
      || (/(^|-)precache-v\d+-|(^|-)runtime-|(^|-)googleAnalytics-/.test(name) && name.endsWith(self.registration.scope));
    await Promise.allSettled(names.filter(ownCache).map((name) => caches.delete(name)));
    await self.clients.claim();
    const clients = await self.clients.matchAll({ type: "window" });
    await Promise.allSettled(clients.map((client) => client.navigate(client.url)));
  } finally { await self.registration.unregister(); }
})()));
