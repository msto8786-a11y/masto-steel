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
          additionalManifestEntries: [{ url: "/offline", revision: new Date().toISOString() }],
          navigateFallback: null,
          cleanupOutdatedCaches: true,
          runtimeCaching: [
            {
              urlPattern: ({ request, url }) =>
                request.mode === "navigate" && !url.pathname.startsWith("/api/") && !url.pathname.startsWith("/~oauth"),
              handler: "NetworkFirst",
              options: { cacheName: "masto-local-pages-v1", networkTimeoutSeconds: 4, expiration: { maxEntries: 30 }, precacheFallback: { fallbackURL: "/offline" } },
            },
          ],
        },
      }),
    ],
  },
});
