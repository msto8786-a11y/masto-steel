import { useEffect, useRef, useState } from "react";
import { createFileRoute } from "@tanstack/react-router";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useServerFn } from "@tanstack/react-start";
import {
  Archive,
  Camera,
  ChevronLeft,
  ChevronRight,
  Download,
  FileDown,
  FolderOpen,
  Image as ImageIcon,
  Loader2,
  Plus,
  Printer,
  RotateCcw,
  Search,
  Trash2,
  X,
} from "lucide-react";
import { AppShell } from "@/components/AppShell";
import { DailyReport } from "@/components/DailyReport";
import { DateRangeFields } from "@/components/DateRangeFields";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { supabase } from "@/integrations/supabase/client";
import { useCurrentStaff, useWarehouses } from "@/lib/session";
import {
  ARCHIVE_CATEGORIES,
  buildArchiveStoragePath,
  encodeArchiveNotes,
  toArchiveStorageRef,
  type ArchiveCategory,
} from "@/lib/archive-meta";
import {
  deleteInternalArchive,
  getArchiveLegacyImage,
  listInternalArchives,
  type InternalArchiveItem,
} from "@/lib/archive.functions";
import { hasGlobalWarehouseAccess } from "@/lib/role-navigation";
import { todayInput } from "@/lib/date-range";
import { toast } from "sonner";

export const Route = createFileRoute("/_authenticated/archive")({
  head: () => ({
    meta: [
      { title: "الأرشيف الداخلي | مسطو ستيل" },
      { name: "description", content: "أرشيف داخلي سريع للمستندات والصور بصيغة WebP مع بحث فوري وتصنيف وتصدير PDF عند الطلب." },
      { property: "og:title", content: "الأرشيف الداخلي | مسطو ستيل" },
      { property: "og:description", content: "حفظ وأرشفة وبحث مستندات المستودعات داخلياً بدون استهلاك الذاكرة." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: ArchivePage,
});

interface CompressedPhoto {
  blob: Blob;
  ext: "webp" | "jpg";
  contentType: string;
  sizeKb: number;
  originalKb: number;
  previewUrl: string;
}

async function compressImageToWebp(file: File): Promise<CompressedPhoto> {
  const bitmap = await createImageBitmap(file);
  try {
    const maxW = 1400;
    const maxH = 1800;
    const scale = Math.min(1, maxW / bitmap.width, maxH / bitmap.height);
    const w = Math.max(1, Math.round(bitmap.width * scale));
    const h = Math.max(1, Math.round(bitmap.height * scale));
    const canvas = document.createElement("canvas");
    canvas.width = w;
    canvas.height = h;
    const ctx = canvas.getContext("2d");
    if (!ctx) throw new Error("تعذر معالجة الصورة على هذا المتصفح");
    ctx.drawImage(bitmap, 0, 0, w, h);

    const toBlob = (type: string, quality: number) =>
      new Promise<Blob | null>((resolve) => canvas.toBlob((b) => resolve(b), type, quality));

    let blob = await toBlob("image/webp", 0.78);
    let ext: "webp" | "jpg" = "webp";
    let contentType = "image/webp";

    if (!blob || blob.type !== "image/webp") {
      blob = await toBlob("image/jpeg", 0.8);
      ext = "jpg";
      contentType = "image/jpeg";
    }
    if (!blob) throw new Error("تعذر ضغط الصورة");

    return {
      blob,
      ext,
      contentType,
      sizeKb: Math.max(1, Math.round(blob.size / 1024)),
      originalKb: Math.max(1, Math.round(file.size / 1024)),
      previewUrl: URL.createObjectURL(blob),
    };
  } finally {
    bitmap.close();
  }
}

async function renderItemToJpegBytes(srcUrl: string, item: InternalArchiveItem): Promise<Uint8Array | null> {
  try {
    const res = await fetch(srcUrl);
    if (!res.ok) return null;
    const blob = await res.blob();
    const bitmap = await createImageBitmap(blob);
    try {
      const maxW = 1240;
      const scale = Math.min(1, maxW / bitmap.width);
      const w = Math.max(1, Math.round(bitmap.width * scale));
      const h = Math.max(1, Math.round(bitmap.height * scale));
      const bandH = 84;
      const canvas = document.createElement("canvas");
      canvas.width = w;
      canvas.height = h + bandH;
      const ctx = canvas.getContext("2d");
      if (!ctx) return null;
      ctx.fillStyle = "#ffffff";
      ctx.fillRect(0, 0, w, h + bandH);
      ctx.drawImage(bitmap, 0, 0, w, h);
      ctx.fillStyle = "#111418";
      ctx.fillRect(0, h, w, bandH);
      ctx.fillStyle = "#f5f5f4";
      ctx.direction = "rtl";
      ctx.textAlign = "right";
      ctx.font = "bold 24px Cairo, sans-serif";
      const headerLine = [item.name, item.category].filter(Boolean).join(" — ");
      ctx.fillText(headerLine, w - 16, h + 34, w - 32);
      ctx.font = "18px Cairo, sans-serif";
      ctx.fillStyle = "#d6d3d1";
      const detailLine = [
        item.party ? `الطرف: ${item.party}` : "",
        item.refCode ? `مرجع: ${item.refCode}` : "",
        item.docDate,
        item.notes,
      ]
        .filter(Boolean)
        .join(" · ");
      ctx.fillText(detailLine || "—", w - 16, h + 66, w - 32);

      const jpegBlob = await new Promise<Blob | null>((resolve) =>
        canvas.toBlob((b) => resolve(b), "image/jpeg", 0.84),
      );
      if (!jpegBlob) return null;
      return new Uint8Array(await jpegBlob.arrayBuffer());
    } finally {
      bitmap.close();
    }
  } catch {
    return null;
  }
}

const PAGE_SIZE = 20;

function ArchivePage() {
  const { data: staff } = useCurrentStaff();
  const isGlobal = hasGlobalWarehouseAccess(staff?.role);
  const { data: warehouses = [] } = useWarehouses();
  const queryClient = useQueryClient();

  const fetchArchives = useServerFn(listInternalArchives);
  const fetchLegacyImage = useServerFn(getArchiveLegacyImage);
  const deleteArchiveFn = useServerFn(deleteInternalArchive);

  const cameraRef = useRef<HTMLInputElement | null>(null);
  const galleryRef = useRef<HTMLInputElement | null>(null);

  // Add-document form state
  const [showAddForm, setShowAddForm] = useState(false);
  const [compressing, setCompressing] = useState(false);
  const [photo, setPhoto] = useState<CompressedPhoto | null>(null);
  const [title, setTitle] = useState("");
  const [category, setCategory] = useState<ArchiveCategory>("فواتير");
  const [party, setParty] = useState("");
  const [refCode, setRefCode] = useState("");
  const [docDate, setDocDate] = useState(todayInput());
  const [notes, setNotes] = useState("");
  const [uploadWarehouseId, setUploadWarehouseId] = useState("");
  const [formError, setFormError] = useState<string | null>(null);

  // Search & filter state
  const [searchInput, setSearchInput] = useState("");
  const [debouncedQuery, setDebouncedQuery] = useState("");
  const [filterCategory, setFilterCategory] = useState<string>("all");
  const [fromDate, setFromDate] = useState("");
  const [toDate, setToDate] = useState("");
  const [filterWarehouseId, setFilterWarehouseId] = useState("all");
  const [page, setPage] = useState(1);

  // Lightbox & on-demand PDF export state
  const [activeItem, setActiveItem] = useState<InternalArchiveItem | null>(null);
  const [legacyUrl, setLegacyUrl] = useState<string | null>(null);
  const [loadingLegacy, setLoadingLegacy] = useState(false);
  const [confirmDeleteId, setConfirmDeleteId] = useState<string | null>(null);
  const [exportingPdf, setExportingPdf] = useState(false);

  useEffect(() => {
    const t = setTimeout(() => {
      setDebouncedQuery(searchInput.trim());
      setPage(1);
    }, 250);
    return () => clearTimeout(t);
  }, [searchInput]);

  useEffect(() => {
    return () => {
      if (photo?.previewUrl) URL.revokeObjectURL(photo.previewUrl);
    };
  }, [photo]);

  useEffect(() => {
    if (!activeItem) {
      setLegacyUrl(null);
      setConfirmDeleteId(null);
      return;
    }
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") setActiveItem(null);
    };
    window.addEventListener("keydown", onKey);
    if (activeItem.isLegacyBase64 && !activeItem.signedUrl) {
      setLoadingLegacy(true);
      setLegacyUrl(null);
      fetchLegacyImage({ data: { id: activeItem.id } })
        .then((r) => setLegacyUrl(r.dataUrl))
        .catch((err) => toast.error(err instanceof Error ? err.message : "تعذر تحميل الصورة"))
        .finally(() => setLoadingLegacy(false));
    }
    return () => window.removeEventListener("keydown", onKey);
  }, [activeItem, fetchLegacyImage]);

  async function handleSelectFile(file: File | null) {
    if (!file) return;
    setFormError(null);
    setCompressing(true);
    try {
      const next = await compressImageToWebp(file);
      setPhoto((prev) => {
        if (prev?.previewUrl) URL.revokeObjectURL(prev.previewUrl);
        return next;
      });
    } catch (e) {
      setFormError(e instanceof Error ? e.message : "تعذر قراءة الصورة");
    } finally {
      setCompressing(false);
    }
  }

  const { data: listResult, isLoading, error: listError } = useQuery({
    queryKey: ["internal-archives", debouncedQuery, filterCategory, fromDate, toDate, filterWarehouseId, page],
    queryFn: () =>
      fetchArchives({
        data: {
          query: debouncedQuery,
          category: filterCategory,
          from: fromDate,
          to: toDate,
          warehouseId: filterWarehouseId,
          page,
          pageSize: PAGE_SIZE,
        },
      }),
  });

  const items = listResult?.items ?? [];
  const total = listResult?.total ?? 0;
  const totalPages = listResult?.totalPages ?? 1;

  const saveMutation = useMutation({
    mutationFn: async () => {
      if (!staff) throw new Error("الجلسة غير صالحة");
      if (!photo) throw new Error("التقط أو اختر صورة المستند أولاً");
      const trimmedTitle = title.trim();
      if (!trimmedTitle) throw new Error("أدخل عنوان المستند لسهولة البحث لاحقاً");

      const targetWarehouseId = isGlobal ? (uploadWarehouseId || null) : (staff.warehouse?.id ?? null);
      if (!isGlobal && !targetWarehouseId) throw new Error("الحساب غير مرتبط بمستودع");

      const fileId = crypto.randomUUID();
      const storagePath = buildArchiveStoragePath(targetWarehouseId, docDate || todayInput(), fileId, photo.ext);

      const { error: uploadErr } = await supabase.storage
        .from("warehouse")
        .upload(storagePath, photo.blob, {
          contentType: photo.contentType,
          cacheControl: "31536000",
          upsert: false,
        });
      if (uploadErr) throw new Error(`تعذر رفع الصورة: ${uploadErr.message}`);

      const encodedNotes = encodeArchiveNotes({
        category,
        party,
        refCode,
        docDate: docDate || todayInput(),
        sizeKb: photo.sizeKb,
        notes,
      });

      const { error: insertErr } = await supabase.from("archives").insert({
        name: trimmedTitle,
        notes: encodedNotes,
        image_base64: toArchiveStorageRef(storagePath),
        warehouse_id: targetWarehouseId,
        created_by: staff.id,
        created_by_name: staff.name,
      });
      if (insertErr) throw new Error(`تعذر حفظ بيانات المستند: ${insertErr.message}`);
    },
    onSuccess: () => {
      setPhoto((prev) => {
        if (prev?.previewUrl) URL.revokeObjectURL(prev.previewUrl);
        return null;
      });
      setTitle("");
      setParty("");
      setRefCode("");
      setNotes("");
      setDocDate(todayInput());
      setFormError(null);
      setShowAddForm(false);
      setPage(1);
      queryClient.invalidateQueries({ queryKey: ["internal-archives"] });
      toast.success("تم حفظ المستند في الأرشيف الداخلي بنجاح (WebP)");
    },
    onError: (e: Error) => setFormError(e.message),
  });

  const deleteMutation = useMutation({
    mutationFn: (id: string) => deleteArchiveFn({ data: { id } }),
    onSuccess: () => {
      setActiveItem(null);
      setConfirmDeleteId(null);
      queryClient.invalidateQueries({ queryKey: ["internal-archives"] });
      toast.success("تم حذف المستند وملفه من الأرشيف");
    },
    onError: (e: Error) => toast.error(e.message || "تعذر حذف المستند"),
  });

  async function handleExportPagePdf() {
    if (items.length === 0 || exportingPdf) return;
    setExportingPdf(true);
    try {
      const { PDFDocument } = await import("pdf-lib");
      const pdf = await PDFDocument.create();
      let added = 0;

      for (const item of items) {
        let src = item.signedUrl;
        if (!src && item.isLegacyBase64) {
          const legacy = await fetchLegacyImage({ data: { id: item.id } });
          src = legacy.dataUrl;
        }
        if (!src) continue;
        const jpegBytes = await renderItemToJpegBytes(src, item);
        if (!jpegBytes) continue;
        const embedded = await pdf.embedJpg(jpegBytes);
        const pageWidth = 595;
        const scale = pageWidth / embedded.width;
        const pdfPage = pdf.addPage([pageWidth, Math.max(200, embedded.height * scale)]);
        pdfPage.drawImage(embedded, {
          x: 0,
          y: 0,
          width: pageWidth,
          height: embedded.height * scale,
        });
        added += 1;
      }

      if (added === 0) {
        toast.warning("تعذر تجهيز صور هذه الصفحة للتصدير");
        return;
      }

      const bytes = await pdf.save();
      const url = URL.createObjectURL(new Blob([bytes as unknown as BlobPart], { type: "application/pdf" }));
      const a = document.createElement("a");
      a.href = url;
      a.download = `Masto_Archive_${todayInput()}.pdf`;
      a.click();
      setTimeout(() => URL.revokeObjectURL(url), 30000);
      toast.success(`تم تصدير ${added} مستند بصيغة PDF`);
    } catch (e) {
      toast.error(e instanceof Error ? e.message : "تعذر تصدير ملف PDF");
    } finally {
      setExportingPdf(false);
    }
  }

  function handleDownloadActive() {
    const src = activeItem?.signedUrl ?? legacyUrl;
    if (!activeItem || !src) return;
    const ext = activeItem.storagePath?.endsWith(".jpg") ? "jpg" : activeItem.isLegacyBase64 ? "jpg" : "webp";
    const a = document.createElement("a");
    a.href = src;
    a.target = "_blank";
    a.rel = "noopener noreferrer";
    a.download = `${activeItem.name.replace(/[\\/:*?"<>|]+/g, "_")}_${activeItem.docDate}.${ext}`;
    a.click();
  }

  function handlePrintActive() {
    const src = activeItem?.signedUrl ?? legacyUrl;
    if (!activeItem || !src) return;
    const w = window.open("", "_blank", "noopener,noreferrer");
    if (!w) return;
    const esc = (s: string) => s.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c] ?? c));
    w.document.write(`<!doctype html><html dir="rtl" lang="ar"><head><meta charset="utf-8"><title>${esc(activeItem.name)}</title><style>body{font-family:Cairo,sans-serif;margin:20px;color:#111}img{max-width:100%;max-height:82vh;display:block;margin:12px auto;border:1px solid #ddd}h2{margin:0 0 6px}p{margin:2px 0;font-size:13px;color:#444}</style></head><body><h2>${esc(activeItem.name)}</h2><p>${esc([activeItem.category, activeItem.party ? `الطرف: ${activeItem.party}` : "", activeItem.refCode ? `مرجع: ${activeItem.refCode}` : "", activeItem.docDate].filter(Boolean).join(" · "))}</p>${activeItem.notes ? `<p>${esc(activeItem.notes)}</p>` : ""}<img src="${esc(src)}" onload="window.print()" /></body></html>`);
    w.document.close();
  }

  const hasActiveFilters = Boolean(searchInput || filterCategory !== "all" || fromDate || toDate || filterWarehouseId !== "all");
  const activeImageSrc = activeItem?.signedUrl ?? legacyUrl;
  const savingsPct =
    photo && photo.originalKb > photo.sizeKb
      ? Math.round(((photo.originalKb - photo.sizeKb) / photo.originalKb) * 100)
      : 0;

  return (
    <AppShell
      title="الأرشيف الداخلي"
      subtitle="أرشفة ذكية بصيغة WebP · بحث فوري وتصفية بدون استهلاك الذاكرة"
      backTo={staff?.role === "admin" ? "/admin" : "/dashboard"}
    >
      {staff?.role === "admin" || staff?.role === "manager" ? <DailyReport /> : null}

      {/* Top Action Bar */}
      <div className="mb-5 flex flex-wrap items-center justify-between gap-3">
        <div className="flex items-center gap-2.5">
          <span className="inline-flex size-10 items-center justify-center rounded-xl bg-primary/15 text-primary">
            <Archive className="size-5" />
          </span>
          <div>
            <h2 className="text-base font-bold">مستندات الأرشيف الداخلي ({total})</h2>
            <p className="text-xs text-muted-foreground">
              الصور تُضغط تلقائياً إلى WebP وتُحفظ في التخزين السحابي وتُحمّل عند الطلب فقط.
            </p>
          </div>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <Button
            type="button"
            variant="secondary"
            size="sm"
            className="gap-1.5"
            disabled={exportingPdf || items.length === 0}
            onClick={handleExportPagePdf}
          >
            {exportingPdf ? <Loader2 className="size-4 animate-spin" /> : <FileDown className="size-4" />}
            تصدير PDF للصفحة
          </Button>
          <Button
            type="button"
            size="sm"
            className="gap-1.5"
            onClick={() => setShowAddForm((v) => !v)}
          >
            {showAddForm ? <X className="size-4" /> : <Plus className="size-4" />}
            {showAddForm ? "إغلاق النموذج" : "أرشفة مستند جديد"}
          </Button>
        </div>
      </div>

      {/* Add New Document Form (Collapsible) */}
      {showAddForm ? (
        <section className="panel mb-6 space-y-4 border-primary/40 p-5">
          <div className="flex items-center justify-between gap-2">
            <h3 className="flex items-center gap-2 font-bold">
              <Camera className="size-5 text-primary" />
              إضافة مستند جديد للأرشيف الداخلي
            </h3>
            <span className="rounded-full bg-emerald-500/15 px-2.5 py-0.5 text-xs font-semibold text-emerald-700 dark:text-emerald-300">
              ضغط WebP تلقائي
            </span>
          </div>

          <input
            ref={cameraRef}
            type="file"
            accept="image/*"
            capture="environment"
            className="hidden"
            onChange={(e) => {
              handleSelectFile(e.target.files?.[0] ?? null);
              e.target.value = "";
            }}
          />
          <input
            ref={galleryRef}
            type="file"
            accept="image/*"
            className="hidden"
            onChange={(e) => {
              handleSelectFile(e.target.files?.[0] ?? null);
              e.target.value = "";
            }}
          />

          <div className="grid gap-4 lg:grid-cols-[320px_minmax(0,1fr)]">
            <div className="space-y-3">
              <div className="grid grid-cols-2 gap-2">
                <Button type="button" variant="secondary" className="gap-1.5" disabled={compressing} onClick={() => cameraRef.current?.click()}>
                  <Camera className="size-4" />
                  الكاميرا
                </Button>
                <Button type="button" variant="outline" className="gap-1.5" disabled={compressing} onClick={() => galleryRef.current?.click()}>
                  <FolderOpen className="size-4" />
                  من الجهاز
                </Button>
              </div>

              {compressing ? (
                <div className="flex h-48 items-center justify-center rounded-lg border border-dashed border-border bg-secondary/40 text-sm text-muted-foreground">
                  <Loader2 className="me-2 size-4 animate-spin" />
                  جارٍ ضغط الصورة بصيغة WebP…
                </div>
              ) : photo ? (
                <div className="space-y-2">
                  <div className="relative overflow-hidden rounded-lg border border-border bg-secondary/30">
                    <img src={photo.previewUrl} alt="معاينة المستند" className="max-h-64 w-full object-contain" />
                  </div>
                  <div className="flex flex-wrap items-center justify-between gap-2 text-xs text-muted-foreground">
                    <span className="font-semibold text-emerald-700 dark:text-emerald-300">
                      {photo.ext.toUpperCase()} · {photo.sizeKb} KB
                      {savingsPct > 0 ? ` (توفير ${savingsPct}%)` : ""}
                    </span>
                    <button
                      type="button"
                      className="text-destructive hover:underline"
                      onClick={() => {
                        URL.revokeObjectURL(photo.previewUrl);
                        setPhoto(null);
                      }}
                    >
                      إزالة الصورة
                    </button>
                  </div>
                </div>
              ) : (
                <div className="flex h-48 flex-col items-center justify-center gap-2 rounded-lg border border-dashed border-border bg-secondary/30 p-4 text-center text-xs text-muted-foreground">
                  <ImageIcon className="size-8 opacity-50" />
                  <span>التقط صورة للمستند أو اختر صورة من جهازك ليتم ضغطها وحفظها بجودة عالية وحجم صغير.</span>
                </div>
              )}
            </div>

            <div className="space-y-3">
              <div className="space-y-1.5">
                <Label htmlFor="arc-title">عنوان المستند *</Label>
                <Input
                  id="arc-title"
                  placeholder="مثال: وصل قبان سيارة 5512 أو فاتورة استلام"
                  value={title}
                  onChange={(e) => setTitle(e.target.value)}
                  maxLength={120}
                />
              </div>

              <div className="space-y-1.5">
                <Label>التصنيف</Label>
                <div className="flex flex-wrap gap-1.5">
                  {ARCHIVE_CATEGORIES.map((cat) => (
                    <button
                      key={cat}
                      type="button"
                      onClick={() => setCategory(cat)}
                      className={`rounded-full border px-3 py-1 text-xs font-semibold transition-colors ${
                        category === cat
                          ? "border-primary bg-primary text-primary-foreground"
                          : "border-border bg-secondary/50 text-muted-foreground hover:text-foreground"
                      }`}
                    >
                      {cat}
                    </button>
                  ))}
                </div>
              </div>

              <div className="grid gap-3 sm:grid-cols-3">
                <div className="space-y-1.5">
                  <Label htmlFor="arc-party">العميل / المورّد (اختياري)</Label>
                  <Input
                    id="arc-party"
                    placeholder="اسم العميل أو المورّد"
                    value={party}
                    onChange={(e) => setParty(e.target.value)}
                    maxLength={80}
                  />
                </div>
                <div className="space-y-1.5">
                  <Label htmlFor="arc-ref">رقم المرجع / الفاتورة (اختياري)</Label>
                  <Input
                    id="arc-ref"
                    placeholder="مثال: INV-1024"
                    dir="ltr"
                    value={refCode}
                    onChange={(e) => setRefCode(e.target.value)}
                    maxLength={60}
                  />
                </div>
                <div className="space-y-1.5">
                  <Label htmlFor="arc-date">تاريخ المستند</Label>
                  <Input
                    id="arc-date"
                    type="date"
                    dir="ltr"
                    value={docDate}
                    onChange={(e) => setDocDate(e.target.value)}
                  />
                </div>
              </div>

              {isGlobal ? (
                <div className="space-y-1.5">
                  <Label htmlFor="arc-wh">المستودع (اختياري للإدارة)</Label>
                  <select
                    id="arc-wh"
                    value={uploadWarehouseId}
                    onChange={(e) => setUploadWarehouseId(e.target.value)}
                    className="flex h-10 w-full rounded-md border border-input bg-background px-3 py-2 text-sm"
                  >
                    <option value="">عام (كل الفروع)</option>
                    {warehouses.map((w) => (
                      <option key={w.id} value={w.id}>
                        {w.name}
                      </option>
                    ))}
                  </select>
                </div>
              ) : null}

              <div className="space-y-1.5">
                <Label htmlFor="arc-notes">ملاحظات إضافية (اختياري)</Label>
                <Textarea
                  id="arc-notes"
                  placeholder="تفاصيل إضافية لتسهيل البحث…"
                  value={notes}
                  onChange={(e) => setNotes(e.target.value)}
                  maxLength={400}
                  rows={2}
                />
              </div>

              {formError ? (
                <p role="alert" className="rounded-md border border-destructive/40 bg-destructive/10 px-3 py-2 text-sm text-destructive">
                  {formError}
                </p>
              ) : null}

              <div className="flex flex-wrap justify-end gap-2 pt-1">
                <Button type="button" variant="ghost" onClick={() => setShowAddForm(false)}>
                  إلغاء
                </Button>
                <Button
                  type="button"
                  className="gap-2"
                  disabled={saveMutation.isPending || compressing || !photo || !title.trim()}
                  onClick={() => {
                    setFormError(null);
                    saveMutation.mutate();
                  }}
                >
                  {saveMutation.isPending ? <Loader2 className="size-4 animate-spin" /> : <Archive className="size-4" />}
                  حفظ في الأرشيف الداخلي
                </Button>
              </div>
            </div>
          </div>
        </section>
      ) : null}

      {/* Search & Filter Panel */}
      <section className="panel mb-5 space-y-4 p-4">
        <div className="flex flex-wrap items-end gap-3">
          <div className="min-w-[220px] flex-[2] space-y-1.5">
            <Label htmlFor="arc-search">بحث سريع</Label>
            <div className="relative">
              <Search className="pointer-events-none absolute start-3 top-1/2 size-4 -translate-y-1/2 text-muted-foreground" />
              <Input
                id="arc-search"
                className="ps-9"
                placeholder="ابحث بالعنوان، اسم العميل، رقم المرجع، الملاحظات، أو الموظف…"
                value={searchInput}
                onChange={(e) => setSearchInput(e.target.value)}
              />
            </div>
          </div>

          <DateRangeFields
            id="arc-range"
            from={fromDate}
            to={toDate}
            onFrom={(v) => {
              setFromDate(v);
              setPage(1);
            }}
            onTo={(v) => {
              setToDate(v);
              setPage(1);
            }}
          />

          {isGlobal ? (
            <div className="min-w-[160px] space-y-1.5">
              <Label htmlFor="arc-filter-wh">المستودع</Label>
              <select
                id="arc-filter-wh"
                value={filterWarehouseId}
                onChange={(e) => {
                  setFilterWarehouseId(e.target.value);
                  setPage(1);
                }}
                className="flex h-10 w-full rounded-md border border-input bg-background px-3 py-2 text-sm"
              >
                <option value="all">كل المستودعات</option>
                {warehouses.map((w) => (
                  <option key={w.id} value={w.id}>
                    {w.name}
                  </option>
                ))}
              </select>
            </div>
          ) : null}
        </div>

        <div className="flex flex-wrap items-center justify-between gap-2">
          <div className="flex flex-wrap gap-1.5">
            <button
              type="button"
              onClick={() => {
                setFilterCategory("all");
                setPage(1);
              }}
              className={`rounded-full border px-3 py-1 text-xs font-semibold transition-colors ${
                filterCategory === "all"
                  ? "border-primary bg-primary text-primary-foreground"
                  : "border-border bg-secondary/50 text-muted-foreground hover:text-foreground"
              }`}
            >
              الكل
            </button>
            {ARCHIVE_CATEGORIES.map((cat) => (
              <button
                key={cat}
                type="button"
                onClick={() => {
                  setFilterCategory(cat);
                  setPage(1);
                }}
                className={`rounded-full border px-3 py-1 text-xs font-semibold transition-colors ${
                  filterCategory === cat
                    ? "border-primary bg-primary text-primary-foreground"
                    : "border-border bg-secondary/50 text-muted-foreground hover:text-foreground"
                }`}
              >
                {cat}
              </button>
            ))}
          </div>

          {hasActiveFilters ? (
            <Button
              type="button"
              variant="ghost"
              size="sm"
              className="gap-1 text-xs"
              onClick={() => {
                setSearchInput("");
                setDebouncedQuery("");
                setFilterCategory("all");
                setFromDate("");
                setToDate("");
                setFilterWarehouseId("all");
                setPage(1);
              }}
            >
              <RotateCcw className="size-3.5" />
              إعادة ضبط الفلاتر
            </Button>
          ) : null}
        </div>
      </section>

      {/* Gallery Grid */}
      {listError ? (
        <div role="alert" className="panel border-destructive/40 bg-destructive/10 p-6 text-center text-sm text-destructive">
          تعذر تحميل الأرشيف: {listError instanceof Error ? listError.message : "خطأ غير متوقع"}
        </div>
      ) : isLoading ? (
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {Array.from({ length: 6 }).map((_, i) => (
            <div key={i} className="panel h-64 animate-pulse bg-secondary/40" />
          ))}
        </div>
      ) : items.length === 0 ? (
        <div className="panel flex flex-col items-center justify-center gap-3 p-12 text-center">
          <Archive className="size-10 text-muted-foreground/50" />
          <p className="font-semibold">لا توجد مستندات مطابقة للبحث</p>
          <p className="text-xs text-muted-foreground">
            {hasActiveFilters ? "جرّب تعديل كلمات البحث أو الفلاتر، أو أضف مستنداً جديداً." : "ابدأ بإضافة أول مستند إلى الأرشيف الداخلي."}
          </p>
          {!showAddForm ? (
            <Button type="button" size="sm" className="mt-1 gap-1.5" onClick={() => setShowAddForm(true)}>
              <Plus className="size-4" />
              أرشفة مستند جديد
            </Button>
          ) : null}
        </div>
      ) : (
        <>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3">
            {items.map((item) => (
              <article
                key={item.id}
                onClick={() => setActiveItem(item)}
                className="panel group flex cursor-pointer flex-col overflow-hidden transition-all hover:border-primary hover:shadow-md"
              >
                <div className="relative flex h-44 w-full items-center justify-center overflow-hidden bg-secondary/40">
                  {item.signedUrl ? (
                    <img
                      src={item.signedUrl}
                      alt={item.name}
                      loading="lazy"
                      decoding="async"
                      className="h-full w-full object-cover transition-transform duration-200 group-hover:scale-[1.03]"
                    />
                  ) : (
                    <div className="flex flex-col items-center gap-1.5 p-4 text-center text-xs text-muted-foreground">
                      <ImageIcon className="size-7 opacity-50" />
                      <span>{item.isLegacyBase64 ? "صورة أرشيف سابقة — اضغط للعرض" : "لا توجد معاينة"}</span>
                    </div>
                  )}
                  <span className="absolute start-2 top-2 rounded-md bg-background/90 px-2 py-0.5 text-[11px] font-bold shadow-sm backdrop-blur">
                    {item.category}
                  </span>
                  {item.sizeKb ? (
                    <span className="absolute end-2 top-2 rounded-md bg-background/85 px-2 py-0.5 text-[10px] font-medium text-muted-foreground backdrop-blur" dir="ltr">
                      WebP · {item.sizeKb} KB
                    </span>
                  ) : null}
                </div>

                <div className="flex flex-1 flex-col gap-1.5 p-3.5">
                  <div className="flex items-start justify-between gap-2">
                    <h3 className="line-clamp-1 font-bold leading-snug">{item.name}</h3>
                    <span className="shrink-0 text-[11px] text-muted-foreground" dir="ltr">
                      {item.docDate}
                    </span>
                  </div>

                  {(item.party || item.refCode) ? (
                    <div className="flex flex-wrap gap-1.5 text-xs">
                      {item.party ? (
                        <span className="rounded bg-secondary px-2 py-0.5 font-medium">{item.party}</span>
                      ) : null}
                      {item.refCode ? (
                        <span className="rounded bg-primary/10 px-2 py-0.5 font-mono text-primary" dir="ltr">
                          #{item.refCode}
                        </span>
                      ) : null}
                    </div>
                  ) : null}

                  {item.notes ? (
                    <p className="line-clamp-2 text-xs text-muted-foreground">{item.notes}</p>
                  ) : null}

                  <div className="mt-auto flex items-center justify-between border-t border-border/60 pt-2 text-[11px] text-muted-foreground">
                    <span className="truncate">
                      {item.createdByName}
                      {isGlobal ? ` · ${item.warehouseName}` : ""}
                    </span>
                    <span className="shrink-0 font-semibold text-primary">عرض التفاصيل</span>
                  </div>
                </div>
              </article>
            ))}
          </div>

          {/* Pagination */}
          {totalPages > 1 ? (
            <div className="mt-5 flex items-center justify-between rounded-lg border border-border bg-card px-4 py-2.5 text-sm">
              <Button
                type="button"
                variant="outline"
                size="sm"
                className="gap-1"
                disabled={page <= 1}
                onClick={() => setPage((p) => Math.max(1, p - 1))}
              >
                <ChevronRight className="size-4" />
                السابق
              </Button>
              <span className="text-xs text-muted-foreground">
                صفحة <strong className="text-foreground">{page}</strong> من <strong className="text-foreground">{totalPages}</strong> · إجمالي {total} مستند
              </span>
              <Button
                type="button"
                variant="outline"
                size="sm"
                className="gap-1"
                disabled={page >= totalPages}
                onClick={() => setPage((p) => Math.min(totalPages, p + 1))}
              >
                التالي
                <ChevronLeft className="size-4" />
              </Button>
            </div>
          ) : null}
        </>
      )}

      {/* Lightbox Modal */}
      {activeItem ? (
        <div
          role="dialog"
          aria-modal="true"
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/80 p-3 backdrop-blur-sm sm:p-6"
          onClick={() => setActiveItem(null)}
        >
          <div
            className="flex max-h-[92vh] w-full max-w-4xl flex-col overflow-hidden rounded-xl border border-border bg-card shadow-2xl"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between gap-3 border-b border-border px-4 py-3">
              <div className="min-w-0">
                <h3 className="truncate font-bold">{activeItem.name}</h3>
                <p className="truncate text-xs text-muted-foreground">
                  {activeItem.category}
                  {activeItem.party ? ` · ${activeItem.party}` : ""}
                  {activeItem.refCode ? ` · #${activeItem.refCode}` : ""}
                  {` · ${activeItem.docDate}`}
                  {isGlobal ? ` · ${activeItem.warehouseName}` : ""}
                </p>
              </div>
              <Button type="button" variant="ghost" size="icon" aria-label="إغلاق" onClick={() => setActiveItem(null)}>
                <X className="size-5" />
              </Button>
            </div>

            <div className="flex flex-1 items-center justify-center overflow-auto bg-black/90 p-3">
              {loadingLegacy ? (
                <div className="flex items-center gap-2 py-20 text-sm text-white/80">
                  <Loader2 className="size-5 animate-spin" />
                  جارٍ تحميل الصورة…
                </div>
              ) : activeImageSrc ? (
                <img
                  src={activeImageSrc}
                  alt={activeItem.name}
                  className="max-h-[62vh] max-w-full rounded object-contain"
                />
              ) : (
                <p className="py-20 text-sm text-white/70">تعذر عرض الصورة</p>
              )}
            </div>

            <div className="space-y-3 border-t border-border p-4">
              <div className="flex flex-wrap items-center justify-between gap-2 text-xs text-muted-foreground">
                <span>
                  أُضيف بواسطة: <strong className="text-foreground">{activeItem.createdByName}</strong> ·{" "}
                  {new Date(activeItem.createdAt).toLocaleString("en-GB")}
                </span>
                {activeItem.sizeKb ? (
                  <span dir="ltr">
                    WebP · {activeItem.sizeKb} KB
                  </span>
                ) : null}
              </div>

              {activeItem.notes ? (
                <p className="rounded-md bg-secondary/50 px-3 py-2 text-sm">{activeItem.notes}</p>
              ) : null}

              <div className="flex flex-wrap items-center justify-between gap-2 pt-1">
                <div className="flex flex-wrap gap-2">
                  <Button type="button" variant="secondary" size="sm" className="gap-1.5" disabled={!activeImageSrc} onClick={handleDownloadActive}>
                    <Download className="size-4" />
                    تنزيل الصورة
                  </Button>
                  <Button type="button" variant="outline" size="sm" className="gap-1.5" disabled={!activeImageSrc} onClick={handlePrintActive}>
                    <Printer className="size-4" />
                    طباعة
                  </Button>
                </div>

                {activeItem.canDelete ? (
                  confirmDeleteId === activeItem.id ? (
                    <div className="flex items-center gap-2">
                      <Button
                        type="button"
                        variant="destructive"
                        size="sm"
                        disabled={deleteMutation.isPending}
                        onClick={() => deleteMutation.mutate(activeItem.id)}
                      >
                        {deleteMutation.isPending ? <Loader2 className="size-4 animate-spin" /> : "تأكيد الحذف النهائي"}
                      </Button>
                      <Button type="button" variant="ghost" size="sm" onClick={() => setConfirmDeleteId(null)}>
                        تراجع
                      </Button>
                    </div>
                  ) : (
                    <Button
                      type="button"
                      variant="ghost"
                      size="sm"
                      className="gap-1.5 text-destructive hover:bg-destructive/10 hover:text-destructive"
                      onClick={() => setConfirmDeleteId(activeItem.id)}
                    >
                      <Trash2 className="size-4" />
                      حذف المستند
                    </Button>
                  )
                ) : null}
              </div>
            </div>
          </div>
        </div>
      ) : null}
    </AppShell>
  );
}
