import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../../core/catalog/steel_catalog.dart';
import '../../core/numbering/code_generator.dart';
import '../local/app_database.dart';
import '../sync/sync_engine.dart';
import '../sync/sync_queue_guard.dart';

/// مستودع القوائم المنسدلة (عملاء، موردون، سائقون، مركبات) — يقرأ من SQLite المحلية فوراً.
class DirectoryRepository {
  DirectoryRepository(this.db, this.syncEngine);
  final AppDatabase db;
  final SyncEngine syncEngine;
  final Uuid _uuid = const Uuid();

  Stream<List<DirectoryEntry>> watchByKind(String kind) {
    return (db.select(db.directoryEntries)
          ..where((t) => t.kind.equals(kind))
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Future<String> addEntry({required String kind, required String name}) async {
    final clean = name.trim();
    final id = _uuid.v4();
    await db.into(db.directoryEntries).insertOnConflictUpdate(
          DirectoryEntriesCompanion.insert(
            id: id,
            kind: kind,
            name: clean,
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
    await syncEngine.enqueue(
      entityType: 'directory_entries',
      operation: 'insert',
      payload: {'id': id, 'kind': kind, 'name': clean},
      validateBeforeEnqueue: false,
    );
    return clean;
  }
}

/// مستودع المواد والمواصفات — Read-Local-First.
class MaterialsRepository {
  MaterialsRepository(this.db, [this.syncEngine]);
  final AppDatabase db;
  final SyncEngine? syncEngine;
  final Uuid _uuid = const Uuid();

  Stream<List<Material>> watchMaterials() {
    return (db.select(db.materials)..orderBy([(t) => OrderingTerm.asc(t.name)])).watch();
  }

  Future<String> addMaterial(String name) async {
    final clean = name.replaceAll(RegExp(r'[|=]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    final id = _uuid.v4();
    await db.into(db.materials).insertOnConflictUpdate(
          MaterialsCompanion.insert(
            id: id,
            name: clean,
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
    await syncEngine?.enqueue(
      entityType: 'materials',
      operation: 'insert',
      payload: {'id': id, 'name': clean},
      validateBeforeEnqueue: false,
    );
    return clean;
  }

  Stream<List<MaterialSpec>> watchSpecs({String? materialId}) {
    final q = db.select(db.materialSpecs);
    if (materialId != null) q.where((t) => t.materialId.equals(materialId));
    q.orderBy([(t) => OrderingTerm.asc(t.name)]);
    return q.watch();
  }

  /// إضافة قيمة مخصّصة لحقل (النوع، السماكة، العرض، الطول، المواصفة) وتخزينها في `material_specs`.
  Future<String> addCatalogFieldValue({
    required String categoryName,
    required String fieldKey,
    required String value,
    bool numeric = false,
  }) async {
    var normalized = value.replaceAll(RegExp(r'[|=]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (numeric) {
      normalized = _normalizeNumericDigits(normalized);
      final parsed = double.tryParse(normalized);
      if (parsed != null && parsed > 0) {
        normalized = parsed == parsed.truncateToDouble() ? parsed.toInt().toString() : parsed.toString();
      }
    }
    final cleanVal = SteelCatalog.normalizeTypeLabel(normalized);
    final encodedName = SteelCatalog.encodeCustomFieldValue(categoryName, fieldKey, cleanVal);
    final id = _uuid.v4();
    await db.into(db.materialSpecs).insertOnConflictUpdate(
          MaterialSpecsCompanion.insert(
            id: id,
            name: encodedName,
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
    await syncEngine?.enqueue(
      entityType: 'material_specs',
      operation: 'insert',
      payload: {'id': id, 'name': encodedName},
      validateBeforeEnqueue: false,
    );
    return cleanVal;
  }

  static String _normalizeNumericDigits(String input) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';
    final buf = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      final ai = arabic.indexOf(ch);
      if (ai >= 0) {
        buf.write(ai);
      } else if (persian.indexOf(ch) >= 0) {
        buf.write(persian.indexOf(ch));
      } else if (ch == '٫' || ch == ',') {
        buf.write('.');
      } else {
        buf.write(ch);
      }
    }
    return buf.toString();
  }
}

/// مستودع الحركات (وارد / صادر / مرتجع) — يتحقق من الرصيد مسبقاً ثم يحفظ محلياً ويزامن.
class MovementRepository {
  MovementRepository(this.db, this.syncEngine);
  final AppDatabase db;
  final SyncEngine syncEngine;
  final Uuid _uuid = const Uuid();

  Stream<List<Movement>> watchRecent({
    int limit = 200,
    String? warehouseId,
    bool operationalOnly = false,
  }) {
    final q = db.select(db.movements);
    if (warehouseId != null && warehouseId.isNotEmpty) {
      q.where((t) => t.warehouseId.equals(warehouseId));
    }
    if (operationalOnly) {
      q.where((t) =>
          t.stockClass.isNotValue('scrap') &
          t.rollingJobId.isNull() &
          t.material.isNotValue('هالك'));
    }
    q
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
      ..limit(limit);
    return q.watch();
  }

  Future<String> recordMovement({
    required String kind, // import | export
    required double weight,
    required String material,
    required String materialSpec,
    required String partyName,
    required String driverName,
    required String vehicleNumber,
    required String warehouseId,
    required String createdBy,
    required String createdByName,
    String stockClass = 'standard',
    String? sourceMovementId,
    String? notes,
    String? localImagePath,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toUtc();
    final cleanPhoto = localImagePath?.trim();
    final cleanMat = material.trim();
    final cleanSpec = materialSpec.trim().isEmpty ? null : materialSpec.trim();
    final cleanSourceId = sourceMovementId?.trim().isEmpty == true ? null : sourceMovementId?.trim();
    final cleanWhId = warehouseId.trim().isEmpty ? null : warehouseId.trim();

    // تحقق مسبق قبل الحفظ المحلي وقبل إدراج الصادر في الطابور
    if (kind == 'export') {
      final check = await SyncQueueGuard.validateExportStock(
        db,
        warehouseId: cleanWhId ?? '',
        material: cleanMat,
        materialSpec: cleanSpec,
        stockClass: stockClass,
        weight: weight,
        sourceMovementId: cleanSourceId,
        excludeMovementId: id,
      );
      if (!check.ok) {
        throw SyncValidationException(check.message ?? 'الوزن أكبر من الرصيد الحالي');
      }
    }

    // توليد رمز متسلسل يبدأ من 100 ببادئة مختلفة لكل نوع (R / SH / IN / OUT)
    final existingCodes = (await db.select(db.movements).get()).map((m) => m.qrCode);
    final prefix = CodeGenerator.prefixForMovement(
      kind: kind,
      material: cleanMat,
      stockClass: stockClass,
    );
    final qrCode = CodeGenerator.nextCode(prefix, existingCodes);

    await db.into(db.movements).insert(
          MovementsCompanion.insert(
            id: id,
            qrCode: Value(qrCode),
            kind: kind,
            stockClass: Value(stockClass),
            weight: weight,
            material: cleanMat,
            materialSpec: Value(cleanSpec),
            partyName: Value(partyName.trim()),
            driverName: Value(driverName.trim()),
            vehicleNumber: Value(vehicleNumber.trim()),
            notes: Value(notes?.trim().isEmpty == true ? null : notes?.trim()),
            warehouseId: Value(cleanWhId),
            sourceMovementId: Value(cleanSourceId),
            createdBy: Value(createdBy),
            createdByName: Value(createdByName),
            localImagePath: Value(cleanPhoto?.isNotEmpty == true ? cleanPhoto : null),
            syncStatus: const Value('pending'),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );

    await syncEngine.enqueue(
      id: id,
      entityType: 'movements',
      operation: 'insert',
      createdAt: now,
      validateBeforeEnqueue: false, // تم التحقق أعلاه
      localFilePaths: [if (cleanPhoto != null && cleanPhoto.isNotEmpty) cleanPhoto],
      payload: {
        'id': id,
        'qr_code': qrCode,
        'kind': kind,
        'ownership': 'owned',
        'stock_class': stockClass,
        'item_count': 0,
        'weight': weight,
        'material': cleanMat,
        'material_spec': cleanSpec,
        'party_name': partyName.trim(),
        'driver_name': driverName.trim(),
        'vehicle_number': vehicleNumber.trim(),
        'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
        if (cleanWhId != null) 'warehouse_id': cleanWhId,
        if (cleanSourceId != null) 'source_movement_id': cleanSourceId,
        'created_by': createdBy,
        'created_by_name': createdByName,
      },
    );
    return id;
  }
}

/// مستودع مرفقات الواردات («إرفاق») — يحفظ مسارات الصور محلياً حتى يتوفر الإنترنت.
class AttachmentRepository {
  AttachmentRepository(this.db, this.syncEngine);
  final AppDatabase db;
  final SyncEngine syncEngine;
  final Uuid _uuid = const Uuid();

  Future<String> queueBatch({
    required String warehouseId,
    required List<String> movementIds,
    required List<String> localImagePaths,
    required double totalWeight,
    String driverName = '',
    String vehicleNumber = '',
    String notes = '',
  }) async {
    final id = _uuid.v4();
    await db.into(db.importAttachmentBatches).insert(
          ImportAttachmentBatchesCompanion.insert(
            id: id,
            warehouseId: warehouseId,
            movementIdsJson: jsonEncode(movementIds),
            totalWeight: Value(totalWeight),
            driverName: Value(driverName),
            vehicleNumber: Value(vehicleNumber),
            notes: Value(notes),
            localImagePathsJson: Value(jsonEncode(localImagePaths)),
            syncStatus: const Value('pending'),
          ),
        );

    await syncEngine.enqueue(
      id: id,
      entityType: 'attachment_batch',
      operation: 'rpc',
      rpcName: 'create_import_attachment_batch',
      localFilePaths: localImagePaths,
      payload: {
        'warehouse_id': warehouseId,
        'p_ids': movementIds,
        'p_driver': driverName.isEmpty ? null : driverName,
        'p_vehicle': vehicleNumber.isEmpty ? null : vehicleNumber,
        'p_notes': notes,
      },
    );
    return id;
  }
}
