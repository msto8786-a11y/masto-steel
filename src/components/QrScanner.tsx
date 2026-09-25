import { useEffect, useRef, useState } from "react";
import QrScannerLib from "qr-scanner";
import { Camera, X } from "lucide-react";
import { Button } from "@/components/ui/button";

export function QrScanner({ onResult, label = "مسح بالكاميرا" }: { onResult: (code: string) => void; label?: string }) {
  const [open, setOpen] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const scannerRef = useRef<QrScannerLib | null>(null);

  useEffect(() => {
    if (!open || !videoRef.current) return;
    const scanner = new QrScannerLib(
      videoRef.current,
      (result) => {
        onResult(result.data.trim().toUpperCase());
        setOpen(false);
      },
      { returnDetailedScanResult: true, highlightScanRegion: true, preferredCamera: "environment" },
    );
    scannerRef.current = scanner;
    scanner.start().catch(() => setError("تعذر فتح الكاميرا — تحقق من السماح بالوصول إليها"));
    return () => {
      scanner.destroy();
      scannerRef.current = null;
    };
  }, [open, onResult]);

  return (
    <>
      <Button type="button" variant="secondary" className="gap-1.5" onClick={() => { setError(null); setOpen(true); }}>
        <Camera className="size-4" />
        {label}
      </Button>
      {open ? (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-background/90 p-4 backdrop-blur-sm">
          <div className="panel w-full max-w-md space-y-3 p-4">
            <div className="flex items-center justify-between">
              <p className="font-bold">وجّه الكاميرا نحو رمز QR</p>
              <Button type="button" variant="ghost" size="icon" aria-label="إغلاق" onClick={() => setOpen(false)}>
                <X className="size-5" />
              </Button>
            </div>
            <video ref={videoRef} className="w-full rounded-md border border-border" muted playsInline />
            {error ? <p className="text-sm text-destructive">{error}</p> : null}
          </div>
        </div>
      ) : null}
    </>
  );
}
