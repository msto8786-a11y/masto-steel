import { describe, it, expect } from "bun:test";
import {
  ARCHIVE_CATEGORIES,
  buildArchiveStoragePath,
  decodeArchiveNotes,
  encodeArchiveNotes,
  extractArchiveStoragePath,
  formatArchiveNotesSummary,
  isStorageArchiveRef,
  matchesArchiveFilter,
  toArchiveStorageRef,
} from "./archive-meta";

describe("internal archive metadata & storage helpers", () => {
  it("encodes and decodes structured archive metadata cleanly", () => {
    const encoded = encodeArchiveNotes({
      category: "فواتير",
      party: "شركة الهدى | حلب",
      refCode: "INV-2026-041",
      docDate: "2026-12-30",
      sizeKb: 142.4,
      notes: "توقيع السائق واستلام كامل",
    });

    expect(encoded.startsWith("masto_archive|")).toBe(true);
    const decoded = decodeArchiveNotes(encoded);
    expect(decoded).toEqual({
      category: "فواتير",
      party: "شركة الهدى حلب",
      refCode: "INV-2026-041",
      docDate: "2026-12-30",
      sizeKb: 142,
      notes: "توقيع السائق واستلام كامل",
    });
    expect(formatArchiveNotesSummary(encoded)).toBe(
      "فواتير · الطرف: شركة الهدى حلب · مرجع: INV-2026-041 · توقيع السائق واستلام كامل",
    );
  });

  it("reads legacy plain-text notes without breaking", () => {
    const decoded = decodeArchiveNotes("ملاحظة قديمة", "2026-11-15T10:00:00Z");
    expect(decoded).toEqual({
      category: "أخرى",
      party: "",
      refCode: "",
      docDate: "2026-11-15",
      sizeKb: null,
      notes: "ملاحظة قديمة",
    });
    expect(formatArchiveNotesSummary("ملاحظة قديمة")).toBe("ملاحظة قديمة");
  });

  it("handles storage references safely and rejects traversal paths", () => {
    const path = buildArchiveStoragePath("12345678-aaaa-bbbb-cccc-1234567890ab", "2026-12-30", "doc-1");
    expect(path).toBe("archives/12345678-aaaa-bbbb-cccc-1234567890ab/2026-12/doc-1.webp");

    const ref = toArchiveStorageRef(path);
    expect(isStorageArchiveRef(ref)).toBe(true);
    expect(extractArchiveStoragePath(ref)).toBe(path);

    expect(isStorageArchiveRef("/9j/4AAQSkZJRgABAQAAAQABAAD")).toBe(false);
    expect(extractArchiveStoragePath("storage:../secret.txt")).toBeNull();
    expect(extractArchiveStoragePath("storage:/etc/passwd")).toBeNull();
  });

  it("filters by multi-word search, category, date range, and warehouse", () => {
    const row = {
      name: "وزن قبان سيارة 5512",
      notes: encodeArchiveNotes({
        category: "قبان ووزن",
        party: "أبو خالد",
        refCode: "WB-99",
        docDate: "2026-12-20",
        sizeKb: 88,
        notes: "رول 3 مم",
      }),
      created_at: "2026-12-20T09:00:00Z",
      created_by_name: "أحمد",
      warehouse_id: "wh-1",
    };

    expect(ARCHIVE_CATEGORIES).toContain("قبان ووزن");
    expect(matchesArchiveFilter(row, { query: "قبان wb-99 خالد", category: "قبان ووزن", from: "2026-12-01", to: "2026-12-31", warehouseId: "wh-1" })).toBe(true);
    expect(matchesArchiveFilter(row, { category: "فواتير" })).toBe(false);
    expect(matchesArchiveFilter(row, { from: "2026-12-21" })).toBe(false);
    expect(matchesArchiveFilter(row, { to: "2026-12-19" })).toBe(false);
    expect(matchesArchiveFilter(row, { warehouseId: "wh-2" })).toBe(false);
    expect(matchesArchiveFilter(row, { query: "غير موجود" })).toBe(false);
  });
});
