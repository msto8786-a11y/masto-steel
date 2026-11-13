import { useEffect, useState } from "react";

export function OfflineBanner() {
  const [offline, setOffline] = useState(false);
  useEffect(() => {
    const update = () => setOffline(!navigator.onLine);
    update();
    window.addEventListener("online", update);
    window.addEventListener("offline", update);
    return () => {
      window.removeEventListener("online", update);
      window.removeEventListener("offline", update);
    };
  }, []);
  if (!offline) return null;
  return (
    <div className="fixed inset-x-0 top-0 z-[100] bg-primary px-3 py-1.5 text-center text-xs font-semibold text-primary-foreground">
        لا يوجد اتصال بالإنترنت — <a href="/offline" className="underline">فتح مساحة العمل المحلية</a>
    </div>
  );
}
