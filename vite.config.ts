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
          globPatterns: ["**/*.{js,css,woff2,ttf,png,svg,ico}"],
          maximumFileSizeToCacheInBytes: 5 * 1024 * 1024,
          additionalManifestEntries: [{ url: "/offline", revision: "offline-v1" }],
          navigateFallback: "/offline",
          navigateFallbackDenylist: [/^\/api\//, /^\/~oauth/],
          cleanupOutdatedCaches: true,
          runtimeCaching: [
            {
              urlPattern: ({ request, url }) =>
                request.mode === "navigate" && url.pathname === "/offline",
              handler: "NetworkFirst",
              options: { cacheName: "pages", networkTimeoutSeconds: 4, expiration: { maxEntries: 50 } },
            },
          ],
        },
      }),
    ],
  },
});
