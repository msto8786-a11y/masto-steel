import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

/// 1. المستودعات
class Warehouses extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get servicesJson => text().withDefault(const Constant('[]'))();
  TextColumn get invoiceAddress => text().withDefault(const Constant(''))();
  TextColumn get invoicePhones => text().withDefault(const Constant(''))();
  TextColumn get invoiceFooterNote => text().withDefault(const Constant(''))();
  BoolColumn get active => boolean().withDefault(const Constant(true))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// 2. المواد والمواصفات
class Materials extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

class MaterialSpecs extends Table {
  TextColumn get id => text()();
  TextColumn get materialId => text().nullable()();
  TextColumn get name => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// 3. دليل القوائم المنسدلة (عملاء، موردون، سائقون، مركبات)
class DirectoryEntries extends Table {
  TextColumn get id => text()();
  TextColumn get kind => text()(); // customer | supplier | driver | vehicle
  TextColumn get name => text()();
  TextColumn get phone => text().withDefault(const Constant(''))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// 4. دفتر الحركات (وارد، صادر، مرتجع، مناقلة، درفلة، هالك) — Append-Only
class Movements extends Table {
  TextColumn get id => text()(); // UUID v4
  TextColumn get qrCode => text().nullable()();
  TextColumn get kind => text()(); // import | export
  TextColumn get ownership => text().withDefault(const Constant('owned'))(); // owned | trust
  TextColumn get stockClass => text().withDefault(const Constant('standard'))();
  RealColumn get weight => real()();
  IntColumn get itemCount => integer().withDefault(const Constant(0))();
  TextColumn get material => text()();
  TextColumn get materialSpec => text().nullable()();
  TextColumn get partyName => text().nullable()();
  TextColumn get driverName => text().nullable()();
  TextColumn get vehicleNumber => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get warehouseId => text().nullable()();
  TextColumn get returnOf => text().nullable()();
  TextColumn get returnReason => text().nullable()();
  TextColumn get transferId => text().nullable()();
  TextColumn get invoiceNumber => text().nullable()();
  TextColumn get rollingJobId => text().nullable()();
  TextColumn get sourceMovementId => text().nullable()();
  TextColumn get createdBy => text().nullable()();
  TextColumn get createdByName => text().nullable()();
  TextColumn get imageUrl => text().nullable()();
  TextColumn get localImagePath => text().nullable()();
  BoolColumn get verified => boolean().withDefault(const Constant(false))();
  DateTimeColumn get verifiedAt => dateTime().nullable()();
  TextColumn get verifiedByName => text().nullable()();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))(); // pending | synced | failed
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// 5. الفواتير وبنودها
class Invoices extends Table {
  TextColumn get id => text()();
  TextColumn get invoiceNumber => text().nullable()();
  TextColumn get customerName => text()();
  TextColumn get driverName => text().nullable()();
  TextColumn get vehicleNumber => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get createdByName => text().nullable()();
  RealColumn get total => real().withDefault(const Constant(0))();
  BoolColumn get priced => boolean().withDefault(const Constant(false))();
  RealColumn get pricedTotal => real().nullable()();
  TextColumn get pricedByName => text().nullable()();
  DateTimeColumn get pricedAt => dateTime().nullable()();
  BoolColumn get verified => boolean().withDefault(const Constant(false))();
  DateTimeColumn get verifiedAt => dateTime().nullable()();
  TextColumn get verifiedByName => text().nullable()();
  TextColumn get warehouseId => text().nullable()();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

class InvoiceItems extends Table {
  TextColumn get id => text()();
  TextColumn get invoiceId => text()();
  TextColumn get material => text()();
  TextColumn get materialSpec => text().nullable()();
  RealColumn get weight => real().nullable()();
  RealColumn get quantity => real().nullable()();
  RealColumn get unitPrice => real().nullable()();
  RealColumn get lineTotal => real().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 6. دفعات مرفقات الواردات («إرفاق») مع حفظ مسارات الصور المحلية والسحابية
class ImportAttachmentBatches extends Table {
  TextColumn get id => text()();
  TextColumn get batchCode => text().nullable()();
  TextColumn get warehouseId => text()();
  TextColumn get movementIdsJson => text()();
  RealColumn get totalWeight => real().withDefault(const Constant(0))();
  TextColumn get driverName => text().withDefault(const Constant(''))();
  TextColumn get vehicleNumber => text().withDefault(const Constant(''))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  TextColumn get localImagePathsJson => text().withDefault(const Constant('[]'))();
  TextColumn get remoteImagesJson => text().withDefault(const Constant('[]'))();
  TextColumn get createdByName => text().withDefault(const Constant(''))();
  TextColumn get reviewedByName => text().nullable()();
  BoolColumn get reviewed => boolean().withDefault(const Constant(false))();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// 7. المناقلات بين المستودعات (مع رمز تحقق OTP)
class WarehouseTransfers extends Table {
  TextColumn get id => text()();
  TextColumn get transferCode => text().nullable()();
  TextColumn get sourceWarehouseId => text()();
  TextColumn get destinationWarehouseId => text()();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  TextColumn get itemsJson => text()();
  RealColumn get totalWeight => real()();
  TextColumn get driverName => text().withDefault(const Constant(''))();
  TextColumn get vehicleNumber => text().withDefault(const Constant(''))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// 8. أمانات التفريد للعملاء (3 مراحل: received -> ready -> delivered)
class CustomerCoilOrders extends Table {
  TextColumn get id => text()();
  TextColumn get code => text().nullable()();
  TextColumn get warehouseId => text()();
  TextColumn get ownerName => text()();
  TextColumn get phone => text().withDefault(const Constant(''))();
  TextColumn get material => text().withDefault(const Constant('رول'))();
  RealColumn get weight => real()();
  RealColumn get thickness => real()();
  RealColumn get width => real()();
  TextColumn get status => text().withDefault(const Constant('received'))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  TextColumn get outputNotes => text().withDefault(const Constant(''))();
  TextColumn get sheetsJson => text().withDefault(const Constant('[]'))();
  RealColumn get scrapWeight => real().withDefault(const Constant(0))();
  TextColumn get scrapNotes => text().withDefault(const Constant(''))();
  TextColumn get recipient => text().withDefault(const Constant(''))();
  TextColumn get createdByName => text().withDefault(const Constant(''))();
  DateTimeColumn get flattenedAt => dateTime().nullable()();
  DateTimeColumn get deliveredAt => dateTime().nullable()();
  DateTimeColumn get verifiedAt => dateTime().nullable()();
  TextColumn get verifiedByName => text().nullable()();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// 9. سجل الدرفلة والهالك (rolling_jobs + rolling_sheets)
class RollingJobs extends Table {
  TextColumn get id => text()();
  TextColumn get movementId => text().nullable()();
  TextColumn get qrCode => text().withDefault(const Constant(''))();
  TextColumn get warehouseId => text().nullable()();
  TextColumn get mode => text().withDefault(const Constant('partial'))(); // partial | full
  RealColumn get consumedWeight => real().withDefault(const Constant(0))();
  RealColumn get outputWeight => real().withDefault(const Constant(0))();
  RealColumn get remainingWeight => real().withDefault(const Constant(0))();
  RealColumn get scrapWeight => real().withDefault(const Constant(0))();
  TextColumn get scrapNotes => text().withDefault(const Constant(''))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  TextColumn get material => text().withDefault(const Constant('رول'))();
  TextColumn get materialSpec => text().withDefault(const Constant(''))();
  RealColumn get sourceWeight => real().withDefault(const Constant(0))();
  TextColumn get sheetsJson => text().withDefault(const Constant('[]'))();
  TextColumn get createdByName => text().withDefault(const Constant(''))();
  TextColumn get syncStatus => text().withDefault(const Constant('synced'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// 9ب. الرولات قيد التفريد (المرحلة الأولى من تفريد الرولات قبل إدخال الناتج والتأكيد)
class ActiveRollingSessions extends Table {
  TextColumn get coilId => text()();
  TextColumn get qrCode => text().withDefault(const Constant(''))();
  TextColumn get material => text().withDefault(const Constant('رول'))();
  TextColumn get materialSpec => text().withDefault(const Constant(''))();
  RealColumn get availableWeight => real().withDefault(const Constant(0))();
  DateTimeColumn get startedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {coilId};
}

/// 10. أسعار شراء الواردات (import_purchase_prices)
class ImportPurchasePrices extends Table {
  TextColumn get id => text()();
  TextColumn get movementId => text()();
  RealColumn get unitPrice => real().withDefault(const Constant(0))();
  RealColumn get totalCost => real().withDefault(const Constant(0))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  TextColumn get pricedByName => text().withDefault(const Constant(''))();
  DateTimeColumn get pricedAt => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get verified => boolean().withDefault(const Constant(false))();
  TextColumn get syncStatus => text().withDefault(const Constant('synced'))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// 11. جدول انتظار المزامنة (Sync Queue) — قلب معمارية Offline-First
class SyncQueue extends Table {
  TextColumn get id => text()(); // UUID v4 (Idempotency Key)
  TextColumn get entityType => text()();
  TextColumn get operation => text()(); // insert | rpc
  TextColumn get rpcName => text().nullable()();
  TextColumn get payloadJson => text()();
  TextColumn get localFilePathsJson => text().withDefault(const Constant('[]'))();
  TextColumn get status => text().withDefault(const Constant('pending'))(); // pending | syncing | synced | failed
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// 12. طابع آخر مزامنة لكل جدول (Delta Pull)
class SyncMeta extends Table {
  TextColumn get tableKey => text()();
  DateTimeColumn get lastSyncedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {tableKey};
}

@DriftDatabase(tables: [
  Warehouses,
  Materials,
  MaterialSpecs,
  DirectoryEntries,
  Movements,
  Invoices,
  InvoiceItems,
  ImportAttachmentBatches,
  WarehouseTransfers,
  CustomerCoilOrders,
  RollingJobs,
  ActiveRollingSessions,
  ImportPurchasePrices,
  SyncQueue,
  SyncMeta,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());
  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await _safeAddColumn(m, movements, movements.rollingJobId);
            await _safeAddColumn(m, movements, movements.createdByName);
            await _safeAddColumn(m, invoices, invoices.pricedByName);
            await _safeAddColumn(m, invoices, invoices.pricedAt);
            await _safeAddColumn(m, importAttachmentBatches, importAttachmentBatches.createdByName);
            await _safeAddColumn(m, importAttachmentBatches, importAttachmentBatches.reviewedByName);
            await _safeAddColumn(m, customerCoilOrders, customerCoilOrders.material);
            await _safeAddColumn(m, customerCoilOrders, customerCoilOrders.sheetsJson);
            await _safeAddColumn(m, customerCoilOrders, customerCoilOrders.scrapWeight);
            await _safeAddColumn(m, customerCoilOrders, customerCoilOrders.scrapNotes);
            await _safeAddColumn(m, customerCoilOrders, customerCoilOrders.recipient);
            await _safeAddColumn(m, customerCoilOrders, customerCoilOrders.createdByName);
            await _safeAddColumn(m, customerCoilOrders, customerCoilOrders.flattenedAt);
            await _safeAddColumn(m, customerCoilOrders, customerCoilOrders.deliveredAt);
            await _safeAddColumn(m, customerCoilOrders, customerCoilOrders.verifiedAt);
            await _safeAddColumn(m, customerCoilOrders, customerCoilOrders.verifiedByName);
            await m.createTable(rollingJobs);
            await m.createTable(importPurchasePrices);
          }
          if (from < 3) {
            await _safeAddColumn(m, movements, movements.sourceMovementId);
            await _safeAddColumn(m, movements, movements.createdBy);
            await _safeAddColumn(m, movements, movements.imageUrl);
            await _safeAddColumn(m, movements, movements.localImagePath);
            await m.createTable(activeRollingSessions);
          }
          if (from < 4) {
            await _safeAddColumn(m, movements, movements.ownership);
          }
          if (from < 5) {
            await _safeAddColumn(m, movements, movements.verifiedAt);
            await _safeAddColumn(m, movements, movements.verifiedByName);
            await _safeAddColumn(m, invoices, invoices.notes);
            await _safeAddColumn(m, invoices, invoices.createdByName);
            await _safeAddColumn(m, invoices, invoices.verifiedAt);
            await _safeAddColumn(m, invoices, invoices.verifiedByName);
          }
        },
      );

  Future<void> _safeAddColumn(Migrator m, TableInfo table, GeneratedColumn col) async {
    try {
      await m.addColumn(table, col);
    } catch (_) {
      // العمود موجود مسبقاً
    }
  }

  Stream<int> watchPendingQueueCount() {
    final query = select(syncQueue)..where((t) => t.status.isIn(['pending', 'blocked', 'failed', 'needs_review']));
    return query.watch().map((rows) => rows.length);
  }

  /// مسح الكاش المحلي الخاص بالمستودع/الحساب عند تسجيل الخروج أو تبديل الحساب
  /// حتى لا تختلط بيانات مستودع ببيانات مستودع آخر على نفس الهاتف.
  Future<void> clearAccountScopedCache() async {
    await transaction(() async {
      await delete(movements).go();
      await delete(invoiceItems).go();
      await delete(invoices).go();
      await delete(importAttachmentBatches).go();
      await delete(warehouseTransfers).go();
      await delete(customerCoilOrders).go();
      await delete(rollingJobs).go();
      await delete(activeRollingSessions).go();
      await delete(importPurchasePrices).go();
      await delete(syncMeta).go();
    });
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'masto_steel_offline.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
