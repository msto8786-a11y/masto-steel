// @lovable.dev/vite-tanstack-config already includes tanstackStart, react, tailwind, etc. — do NOT add them again.
import { defineConfig } from "@lovable.dev/vite-tanstack-config";
import { VitePWA } from "vite-plugin-pwa";

export default defineConfig({
  tanstackStart: {
    server: { entry: "server" },
  },
  vite: {
    plugins: [
      VitePWA({
        strategies: "generateSW",
        registerType: "autoUpdate",
        injectRegister: null,
        filename: "sw.js",
        outDir: "dist/client",
        devOptions: { enabled: false },
        manifest: false,
        workbox: {
          globPatterns: ["**/*.{js,css,woff2,png,svg,ico}"],
          navigateFallback: null,
          cleanupOutdatedCaches: true,
          runtimeCaching: [
            {
              urlPattern: ({ request, url }) =>
                request.mode === "navigate" && !url.pathname.startsWith("/~oauth"),
              handler: "NetworkFirst",
              options: { cacheName: "pages", networkTimeoutSeconds: 4, expiration: { maxEntries: 50 } },
            },
            {
              urlPattern: ({ url, request }) =>
                request.method === "GET" && url.pathname.startsWith("/rest/v1/"),
              handler: "NetworkFirst",
              options: { cacheName: "data", networkTimeoutSeconds: 5, expiration: { maxEntries: 300, maxAgeSeconds: 60 * 60 * 24 * 14 } },
            },
            {
              urlPattern: ({ url }) => url.origin.includes("fonts.g"),
              handler: "CacheFirst",
              options: { cacheName: "fonts", expiration: { maxEntries: 20 } },
            },
          ],
        },
      }),
    ],
  },
});
