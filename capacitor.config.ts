// Capacitor config for wrapping the published Masto Steel web app into a fast Android APK.
// Set CAPACITOR_SERVER_URL in GitHub Actions secrets/vars to your published HTTPS URL.
const serverUrl = process.env["CAPACITOR_SERVER_URL"] || "https://YOUR-PUBLISHED-SITE.lovable.app";

const config = {
  appId: "com.mastosteel.warehouse",
  appName: "مسطو ستيل",
  webDir: "dist/client",
  server: {
    url: serverUrl,
    cleartext: false,
    allowNavigation: ["*"],
  },
  android: {
    allowMixedContent: true,
    backgroundColor: "#0D2537",
  },
};

export default config;
