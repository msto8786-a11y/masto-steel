/**
 * Pure metadata codec, storage-reference helpers, and filtering rules for the
 * Internal Archive (WebP in Supabase Storage + structured metadata in `archives.notes`).
 *
 * Uses zero-migration conventions:
 * - `archives.image_base64` stores `"storage:archives/<warehouse>/<YYYY-MM>/<id>.webp"`
 *   for new WebP files (legacy raw base64 rows remain readable).
 * - `archives.notes` stores an optional structured header followed by free notes:
 *   `masto_archive|v=1|cat=<cat>|party=<party>|ref=<ref>|date=<YYYY-MM-DD>|kb=<kb>||<notes>`
 */

export const ARCHIVE_STORAGE_PREFIX = "storage:";
export const ARCHIVE_META_PREFIX = "masto_archive|";

export const ARCHIVE_CATEGORIES = [
  "فواتير",
  "قبان ووزن",
  "سندات تسليم",
  "مرتجعات",
  "صيانة",
  "أخرى",
] as const;

export type ArchiveCategory = (typeof ARCHIVE_CATEGORIES)[number];

export interface ArchiveMeta {
  category: ArchiveCategory;
  party: string;
  refCode: string;
  docDate: string;
  sizeKb: number | null;
  notes: string;
}

export function isStorageArchiveRef(value: string | null | undefined): boolean {
  return typeof value === "string" && value.startsWith(ARCHIVE_STORAGE_PREFIX) && value.length > ARCHIVE_STORAGE_PREFIX.length;
}

export function extractArchiveStoragePath(value: string | null | undefined): string | null {
  if (!isStorageArchiveRef(value)) return null;
  const path = value!.slice(ARCHIVE_STORAGE_PREFIX.length).trim();
  if (!path || path.includes("..") || path.startsWith("/")) return null;
  return path;
}

export function toArchiveStorageRef(path: string): string {
  const clean = path.replace(/^\/+/, "").trim();
  return `${ARCHIVE_STORAGE_PREFIX}${clean}`;
}

export function buildArchiveStoragePath(warehouseId: string | null | undefined, docDate: string, id: string, ext: "webp" | "jpg" = "webp"): string {
  const folder = warehouseId && /^[0-9a-f-]{8,}$/i.test(warehouseId) ? warehouseId : "general";
  const ym = /^\d{4}-\d{2}/.test(docDate) ? docDate.slice(0, 7) : new Date().toISOString().slice(0, 7);
  const safeId = id.replace(/[^a-zA-Z0-9_-]/g, "");
  return `archives/${folder}/${ym}/${safeId}.${ext}`;
}

function cleanField(value: string | null | undefined): string {
  return (value ?? "").replace(/[\r\n|]+/g, " ").replace(/\s+/g, " ").trim();
}

export function normalizeArchiveCategory(value: string | null | undefined): ArchiveCategory {
  const trimmed = (value ?? "").trim();
  if ((ARCHIVE_CATEGORIES as readonly string[]).includes(trimmed)) {
    return trimmed as ArchiveCategory;
  }
  return "أخرى";
}

export function encodeArchiveNotes(input: Partial<ArchiveMeta>): string {
  const category = normalizeArchiveCategory(input.category);
  const party = cleanField(input.party);
  const refCode = cleanField(input.refCode);
  const docDate = /^\d{4}-\d{2}-\d{2}$/.test(input.docDate ?? "") ? input.docDate! : "";
  const sizeKb = typeof input.sizeKb === "number" && Number.isFinite(input.sizeKb) && input.sizeKb > 0 ? Math.round(input.sizeKb) : null;
  const notes = (input.notes ?? "").trim();

  const parts = [
    "v=1",
    `cat=${category}`,
    party ? `party=${party}` : "",
    refCode ? `ref=${refCode}` : "",
    docDate ? `date=${docDate}` : "",
    sizeKb !== null ? `kb=${sizeKb}` : "",
  ].filter(Boolean);

  return `${ARCHIVE_META_PREFIX}${parts.join("|")}||${notes}`;
}

export function decodeArchiveNotes(raw: string | null | undefined, fallbackCreatedAt?: string): ArchiveMeta {
  const fallbackDate = fallbackCreatedAt && /^\d{4}-\d{2}-\d{2}/.test(fallbackCreatedAt) ? fallbackCreatedAt.slice(0, 10) : "";
  if (!raw || !raw.startsWith(ARCHIVE_META_PREFIX)) {
    return {
      category: "أخرى",
      party: "",
      refCode: "",
      docDate: fallbackDate,
      sizeKb: null,
      notes: (raw ?? "").trim(),
    };
  }

  const body = raw.slice(ARCHIVE_META_PREFIX.length);
  const sepIndex = body.indexOf("||");
  const header = sepIndex >= 0 ? body.slice(0, sepIndex) : body;
  const notes = sepIndex >= 0 ? body.slice(sepIndex + 2).trim() : "";

  let category: ArchiveCategory = "أخرى";
  let party = "";
  let refCode = "";
  let docDate = fallbackDate;
  let sizeKb: number | null = null;

  for (const token of header.split("|")) {
    const eq = token.indexOf("=");
    if (eq <= 0) continue;
    const key = token.slice(0, eq).trim();
    const val = token.slice(eq + 1).trim();
    if (!val) continue;
    if (key === "cat") category = normalizeArchiveCategory(val);
    else if (key === "party") party = val;
    else if (key === "ref") refCode = val;
    else if (key === "date" && /^\d{4}-\d{2}-\d{2}$/.test(val)) docDate = val;
    else if (key === "kb") {
      const parsed = Number(val);
      if (Number.isFinite(parsed) && parsed > 0) sizeKb = Math.round(parsed);
    }
  }

  return { category, party, refCode, docDate, sizeKb, notes };
}

/** Human-readable single-line summary for tables and daily reports. */
export function formatArchiveNotesSummary(raw: string | null | undefined): string {
  const meta = decodeArchiveNotes(raw);
  const parts: string[] = [];
  if (meta.category && meta.category !== "أخرى") parts.push(meta.category);
  if (meta.party) parts.push(`الطرف: ${meta.party}`);
  if (meta.refCode) parts.push(`مرجع: ${meta.refCode}`);
  if (meta.notes) parts.push(meta.notes);
  return parts.join(" · ") || "—";
}

export interface ArchiveSearchableRow {
  name: string | null;
  notes: string | null;
  created_at: string;
  created_by_name: string | null;
  warehouse_id: string | null;
}

export interface ArchiveFilter {
  query?: string;
  category?: string;
  from?: string;
  to?: string;
  warehouseId?: string;
}

export function matchesArchiveFilter(row: ArchiveSearchableRow, filter: ArchiveFilter): boolean {
  const meta = decodeArchiveNotes(row.notes, row.created_at);

  if (filter.warehouseId && filter.warehouseId !== "all" && row.warehouse_id !== filter.warehouseId) {
    return false;
  }

  if (filter.category && filter.category !== "all" && meta.category !== filter.category) {
    return false;
  }

  const effectiveDay = meta.docDate || row.created_at.slice(0, 10);
  if (filter.from && effectiveDay < filter.from) return false;
  if (filter.to && effectiveDay > filter.to) return false;

  const q = (filter.query ?? "").trim().toLowerCase();
  if (q) {
    const haystack = [
      row.name ?? "",
      meta.category,
      meta.party,
      meta.refCode,
      meta.docDate,
      meta.notes,
      row.created_by_name ?? "",
    ]
      .join(" ")
      .toLowerCase();
    const terms = q.split(/\s+/).filter(Boolean);
    if (!terms.every((t) => haystack.includes(t))) return false;
  }

  return true;
}
