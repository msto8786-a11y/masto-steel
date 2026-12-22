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
  BoolColumn get verified => boolean().withDefault(const Constant(false))();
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
  RealColumn get total => real().withDefault(const Constant(0))();
  BoolColumn get priced => boolean().withDefault(const Constant(false))();
  RealColumn get pricedTotal => real().nullable()();
  BoolColumn get verified => boolean().withDefault(const Constant(false))();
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

/// 6. دفعات مرفقات الواردات («إرفاق») مع حفظ مسارات الصور المحلية على الجهاز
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

/// 8. أمانات التفريد للعملاء
class CustomerCoilOrders extends Table {
  TextColumn get id => text()();
  TextColumn get code => text().nullable()();
  TextColumn get warehouseId => text()();
  TextColumn get ownerName => text()();
  TextColumn get phone => text().withDefault(const Constant(''))();
  RealColumn get weight => real()();
  RealColumn get thickness => real()();
  RealColumn get width => real()();
  TextColumn get status => text().withDefault(const Constant('received'))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  TextColumn get outputNotes => text().withDefault(const Constant(''))();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// 9. جدول انتظار المزامنة (Sync Queue) — قلب معمارية Offline-First
class SyncQueue extends Table {
  TextColumn get id => text()(); // UUID v4 (Idempotency Key)
  TextColumn get entityType => text()(); // movement | return | invoice | attachment_batch | transfer | customer_coil | price_invoice | price_purchase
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

/// 10. طابع آخر مزامنة لكل جدول (Delta Pull)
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
  SyncQueue,
  SyncMeta,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 1;

  Stream<int> watchPendingQueueCount() {
    final query = select(syncQueue)..where((t) => t.status.isIn(['pending', 'failed']));
    return query.watch().map((rows) => rows.length);
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'masto_steel_offline.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
