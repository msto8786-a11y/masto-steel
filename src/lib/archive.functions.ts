import { createServerFn } from "@tanstack/react-start";
import { z } from "zod";
import { requireSupabaseAuth } from "@/integrations/supabase/auth-middleware";
import {
  decodeArchiveNotes,
  extractArchiveStoragePath,
  matchesArchiveFilter,
  type ArchiveCategory,
} from "./archive-meta";
import { hasGlobalWarehouseAccess, resolveRole, type Role } from "./role-navigation";

export interface InternalArchiveItem {
  id: string;
  name: string;
  category: ArchiveCategory;
  party: string;
  refCode: string;
  docDate: string;
  sizeKb: number | null;
  notes: string;
  createdAt: string;
  createdBy: string | null;
  createdByName: string;
  warehouseId: string | null;
  warehouseName: string;
  signedUrl: string | null;
  storagePath: string | null;
  isLegacyBase64: boolean;
  canDelete: boolean;
}

export interface InternalArchiveListResult {
  items: InternalArchiveItem[];
  total: number;
  page: number;
  pageSize: number;
  totalPages: number;
}

async function resolveStaffScope(context: {
  userId: string;
  supabase: Parameters<typeof Object>[0] & {
    from: (table: string) => any;
    rpc: (fn: string, args?: Record<string, unknown>) => any;
  };
}): Promise<{ role: Role; isGlobal: boolean; warehouseId: string | null }> {
  const { data: rows, error } = await context.supabase
    .from("user_roles")
    .select("role, warehouse_id")
    .eq("user_id", context.userId);
  if (error) throw error;
  const role = resolveRole(rows ?? []);
  if (!role) throw new Error("غير مصرح بالوصول إلى الأرشيف");
  const isGlobal = hasGlobalWarehouseAccess(role);
  const roleRow = (rows ?? []).find((r: { role: string; warehouse_id: string | null }) => r.role === role);
  const warehouseId = isGlobal ? null : (roleRow?.warehouse_id ?? null);
  if (!isGlobal && !warehouseId) throw new Error("يجب ربط الحساب بمستودع قبل الوصول للأرشيف");
  return { role, isGlobal, warehouseId };
}

const listInputSchema = z.object({
  query: z.string().max(120).optional().default(""),
  category: z.string().max(40).optional().default("all"),
  from: z.string().regex(/^$|^\d{4}-\d{2}-\d{2}$/).optional().default(""),
  to: z.string().regex(/^$|^\d{4}-\d{2}-\d{2}$/).optional().default(""),
  warehouseId: z.string().max(64).optional().default("all"),
  page: z.number().int().min(1).max(1000).optional().default(1),
  pageSize: z.number().int().min(1).max(40).optional().default(20),
});

/**
 * Memory-safe, paginated internal archive query.
 * Metadata is queried WITHOUT `image_base64`, then signed Storage URLs are
 * generated ONLY for the current page's items (max 40). Legacy raw base64 rows
 * are never sent in the list payload; they load on demand via `getArchiveLegacyImage`.
 */
export const listInternalArchives = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .inputValidator((data: unknown) => listInputSchema.parse(data))
  .handler(async ({ data, context }): Promise<InternalArchiveListResult> => {
    const scope = await resolveStaffScope(context as never);
    const { supabaseAdmin } = await import("@/integrations/supabase/client.server");

    const effectiveWarehouse = scope.isGlobal
      ? data.warehouseId && data.warehouseId !== "all"
        ? data.warehouseId
        : null
      : scope.warehouseId;

    // Fetch lightweight metadata only — never pull base64 blobs when listing/searching.
    let metaQuery = supabaseAdmin
      .from("archives")
      .select("id, name, notes, created_at, created_by, created_by_name, warehouse_id")
      .order("created_at", { ascending: false })
      .limit(2000);

    if (effectiveWarehouse) {
      metaQuery = metaQuery.eq("warehouse_id", effectiveWarehouse);
    }

    const [{ data: metaRows, error: metaErr }, { data: warehouses, error: whErr }] = await Promise.all([
      metaQuery,
      supabaseAdmin.from("warehouses").select("id, name"),
    ]);
    if (metaErr) throw metaErr;
    if (whErr) throw whErr;

    const whMap = new Map<string, string>((warehouses ?? []).map((w) => [w.id, w.name]));

    const filtered = (metaRows ?? []).filter((row) =>
      matchesArchiveFilter(row, {
        query: data.query,
        category: data.category,
        from: data.from,
        to: data.to,
        warehouseId: effectiveWarehouse ?? "all",
      }),
    );

    const total = filtered.length;
    const totalPages = Math.max(1, Math.ceil(total / data.pageSize));
    const page = Math.min(data.page, totalPages);
    const slice = filtered.slice((page - 1) * data.pageSize, page * data.pageSize);

    // Inspect `image_base64` ONLY for the current page IDs, and extract Storage paths.
    const refMap = new Map<string, { storagePath: string | null; isLegacyBase64: boolean }>();
    if (slice.length > 0) {
      const { data: imgRows, error: imgErr } = await supabaseAdmin
        .from("archives")
        .select("id, image_base64")
        .in(
          "id",
          slice.map((r) => r.id),
        );
      if (imgErr) throw imgErr;
      for (const r of imgRows ?? []) {
        const storagePath = extractArchiveStoragePath(r.image_base64);
        refMap.set(r.id, {
          storagePath,
          isLegacyBase64: !storagePath && Boolean(r.image_base64),
        });
      }
    }

    const paths = [...new Set([...refMap.values()].map((v) => v.storagePath).filter((p): p is string => Boolean(p)))];
    const signedUrlMap = new Map<string, string>();
    if (paths.length > 0) {
      const { data: signedList, error: signErr } = await supabaseAdmin.storage
        .from("warehouse")
        .createSignedUrls(paths, 3600);
      if (!signErr && signedList) {
        for (const entry of signedList) {
          if (entry.path && entry.signedUrl) {
            signedUrlMap.set(entry.path, entry.signedUrl);
          }
        }
      }
    }

    const items: InternalArchiveItem[] = slice.map((row) => {
      const meta = decodeArchiveNotes(row.notes, row.created_at);
      const ref = refMap.get(row.id) ?? { storagePath: null, isLegacyBase64: false };
      return {
        id: row.id,
        name: row.name?.trim() || "مستند بدون عنوان",
        category: meta.category,
        party: meta.party,
        refCode: meta.refCode,
        docDate: meta.docDate || row.created_at.slice(0, 10),
        sizeKb: meta.sizeKb,
        notes: meta.notes,
        createdAt: row.created_at,
        createdBy: row.created_by,
        createdByName: row.created_by_name ?? "—",
        warehouseId: row.warehouse_id,
        warehouseName: row.warehouse_id ? (whMap.get(row.warehouse_id) ?? "—") : "عام",
        signedUrl: ref.storagePath ? (signedUrlMap.get(ref.storagePath) ?? null) : null,
        storagePath: ref.storagePath,
        isLegacyBase64: ref.isLegacyBase64,
        canDelete: scope.role === "admin" || row.created_by === context.userId,
      };
    });

    return { items, total, page, pageSize: data.pageSize, totalPages };
  });

const singleIdSchema = z.object({ id: z.string().uuid() });

/** Loads a single legacy base64 archive image on demand when opened in lightbox. */
export const getArchiveLegacyImage = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .inputValidator((data: unknown) => singleIdSchema.parse(data))
  .handler(async ({ data, context }): Promise<{ dataUrl: string | null }> => {
    const scope = await resolveStaffScope(context as never);
    const { supabaseAdmin } = await import("@/integrations/supabase/client.server");

    const { data: row, error } = await supabaseAdmin
      .from("archives")
      .select("id, warehouse_id, image_base64")
      .eq("id", data.id)
      .maybeSingle();
    if (error) throw error;
    if (!row) throw new Error("المستند غير موجود");
    if (!scope.isGlobal && row.warehouse_id !== scope.warehouseId) {
      throw new Error("غير مصرح بالوصول إلى هذا المستند");
    }

    const storagePath = extractArchiveStoragePath(row.image_base64);
    if (storagePath) {
      const { data: signed, error: signErr } = await supabaseAdmin.storage
        .from("warehouse")
        .createSignedUrl(storagePath, 3600);
      if (signErr) throw signErr;
      return { dataUrl: signed?.signedUrl ?? null };
    }

    if (!row.image_base64) return { dataUrl: null };
    if (row.image_base64.startsWith("data:")) return { dataUrl: row.image_base64 };
    const mime = row.image_base64.startsWith("iVBOR") ? "image/png" : "image/jpeg";
    return { dataUrl: `data:${mime};base64,${row.image_base64}` };
  });

/** Deletes an internal archive record AND removes its WebP file from Storage. */
export const deleteInternalArchive = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .inputValidator((data: unknown) => singleIdSchema.parse(data))
  .handler(async ({ data, context }): Promise<{ deleted: true }> => {
    const scope = await resolveStaffScope(context as never);
    const { supabaseAdmin } = await import("@/integrations/supabase/client.server");

    const { data: row, error } = await supabaseAdmin
      .from("archives")
      .select("id, warehouse_id, created_by, image_base64")
      .eq("id", data.id)
      .maybeSingle();
    if (error) throw error;
    if (!row) throw new Error("المستند غير موجود");
    if (!scope.isGlobal && row.warehouse_id !== scope.warehouseId) {
      throw new Error("غير مصرح بحذف مستند من مستودع آخر");
    }
    if (scope.role !== "admin" && row.created_by !== context.userId) {
      throw new Error("يمكن فقط للإدارة أو منشئ المستند حذفه");
    }

    const storagePath = extractArchiveStoragePath(row.image_base64);
    if (storagePath) {
      await supabaseAdmin.storage.from("warehouse").remove([storagePath]);
    }

    const { error: delErr } = await supabaseAdmin.from("archives").delete().eq("id", data.id);
    if (delErr) throw delErr;
    return { deleted: true };
  });

/** Legacy export retained for backward compatibility; internal WebP archives are never deleted by it. */
export const migrateArchive = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .handler(async ({ context }) => {
    const { data: staff } = await context.supabase.rpc("is_staff", { _user_id: context.userId });
    if (!staff) throw new Error("Forbidden");
    const { data: isAdmin } = await context.supabase.rpc("has_role", { _user_id: context.userId, _role: "admin" });
    const { data: wh } = await context.supabase.rpc("current_warehouse");
    const { migrateDailyArchive } = await import("./archive.server");
    try {
      return await migrateDailyArchive(isAdmin ? null : ((wh as string | null) ?? "none"));
    } catch (e) {
      return { sent: false, count: 0, reason: (e as Error).message };
    }
  });
