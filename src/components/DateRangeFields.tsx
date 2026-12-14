import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";

export function DateRangeFields({ id, from, to, onFrom, onTo }: { id: string; from: string; to: string; onFrom: (v: string) => void; onTo: (v: string) => void }) {
  return (
    <div className="grid min-w-0 flex-1 grid-cols-2 gap-2 sm:min-w-[320px]">
      <div className="min-w-0 space-y-1.5"><Label htmlFor={`${id}-from`}>من تاريخ</Label><Input id={`${id}-from`} type="date" dir="ltr" value={from} max={to || undefined} onChange={(e) => onFrom(e.target.value)} /></div>
      <div className="min-w-0 space-y-1.5"><Label htmlFor={`${id}-to`}>إلى تاريخ</Label><Input id={`${id}-to`} type="date" dir="ltr" value={to} min={from || undefined} onChange={(e) => onTo(e.target.value)} /></div>
    </div>
  );
}
