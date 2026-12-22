import 'dart:async';
import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../../core/config/app_config.dart';
import '../../core/network/dio_client.dart';
import '../../core/sync/connectivity_service.dart';
import '../local/app_database.dart';

/// محرك المزامنة ثنائي الاتجاه (Offline-First):
/// 1) كل عملية تُحفظ محلياً فوراً مع UUID v4 داخل جدول SyncQueue بحالة `pending`.
/// 2) عند عودة الاتصال بالإنترنت يرفع الصور المحلية ثم ينفذ الطلبات بترتيب FIFO.
/// 3) بعد نجاح الرفع تتغير الحالة إلى `synced` ويتم سحب التحديثات من السيرفر (Delta Pull).
class SyncEngine {
  SyncEngine({
    required this.db,
    required this.dio,
    required this.connectivity,
  }) {
    _sub = connectivity.stateStream.listen((state) {
      if (state == NetworkSyncState.online) {
        unawaited(syncNow());
      }
    });
  }

  final AppDatabase db;
  final DioClient dio;
  final ConnectivityService connectivity;
  final Uuid _uuid = const Uuid();
  StreamSubscription<NetworkSyncState>? _sub;
  bool _running = false;

  /// إدراج عملية جديدة في طابور الانتظار المحلي بحالة pending.
  Future<String> enqueue({
    required String entityType,
    required String operation,
    String? rpcName,
    required Map<String, dynamic> payload,
    List<String> localFilePaths = const [],
    String? id,
  }) async {
    final opId = id ?? _uuid.v4();
    await db.into(db.syncQueue).insertOnConflictUpdate(
          SyncQueueCompanion.insert(
            id: opId,
            entityType: entityType,
            operation: operation,
            rpcName: Value(rpcName),
            payloadJson: jsonEncode(payload),
            localFilePathsJson: Value(jsonEncode(localFilePaths)),
            status: const Value('pending'),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
    if (connectivity.isOnline) {
      unawaited(syncNow());
    }
    return opId;
  }

  /// تنفيذ مزامنة كاملة: Push Queue ثم Pull التحديثات الأساسية.
  Future<void> syncNow() async {
    if (_running || !connectivity.isOnline) return;
    _running = true;
    connectivity.setSyncing(true);
    try {
      await _pushPendingQueue();
      await _pullReferenceData();
    } finally {
      _running = false;
      connectivity.setSyncing(false);
    }
  }

  Future<void> _pushPendingQueue() async {
    final pending = await (db.select(db.syncQueue)
          ..where((t) => t.status.isIn(['pending', 'failed']) & t.retryCount.isSmallerThanValue(AppConfig.maxSyncRetries))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();

    for (final item in pending) {
      await (db.update(db.syncQueue)..where((t) => t.id.equals(item.id))).write(
        SyncQueueCompanion(
          status: const Value('syncing'),
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );

      try {
        final payload = Map<String, dynamic>.from(jsonDecode(item.payloadJson) as Map);
        final localPaths = List<String>.from(jsonDecode(item.localFilePathsJson) as List);

        // رفع الصور المحلية أولاً عبر Dio MultipartFile قبل استدعاء RPC
        if (item.entityType == 'attachment_batch' && localPaths.isNotEmpty) {
          final whId = payload['warehouse_id']?.toString() ?? 'shared';
          final uploaded = <Map<String, String>>[];
          for (final path in localPaths) {
            final name = path.split(RegExp(r'[/\\]')).last;
            final ext = name.contains('.') ? name.split('.').last.toLowerCase() : 'jpg';
            final remotePath = 'attachments/$whId/${_uuid.v4()}.$ext';
            await dio.uploadImage(localPath: path, remotePath: remotePath);
            uploaded.add({'name': name, 'path': remotePath});
          }
          payload['p_images'] = uploaded;
          payload.remove('warehouse_id');
        }

        if (item.operation == 'rpc' && item.rpcName != null) {
          await dio.rpc(item.rpcName!, payload);
        } else {
          await dio.dio.post<dynamic>('/rest/v1/${item.entityType}', data: payload);
        }

        await (db.update(db.syncQueue)..where((t) => t.id.equals(item.id))).write(
          SyncQueueCompanion(
            status: const Value('synced'),
            lastError: const Value(null),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
      } catch (e) {
        await (db.update(db.syncQueue)..where((t) => t.id.equals(item.id))).write(
          SyncQueueCompanion(
            status: const Value('failed'),
            retryCount: Value(item.retryCount + 1),
            lastError: Value(e.toString()),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
      }
    }
  }

  /// سحب القوائم الأساسية والحركات والفواتير والمرفقات من السيرفر وتحديث SQLite المحلية.
  Future<void> _pullReferenceData() async {
    await _pullMaterials();
    await _pullDirectory();
    await _pullWarehouses();
    await _pullMovements();
    await _pullInvoices();
    await _pullAttachmentBatches();
    await _pullTransfers();
  }

  Future<void> _pullMovements() async {
    final res = await dio.getTable(
      'movements',
      select: 'id,qr_code,kind,stock_class,weight,item_count,material,material_spec,party_name,driver_name,vehicle_number,notes,warehouse_id,return_of,return_reason,transfer_id,invoice_number,verified,created_at',
      query: {'order': 'created_at.desc', 'limit': '500'},
    );
    final list = (res.data as List?) ?? [];
    await db.batch((b) {
      for (final raw in list) {
        final m = raw as Map<String, dynamic>;
        final ts = DateTime.tryParse(m['created_at']?.toString() ?? '') ?? DateTime.now().toUtc();
        b.insert(
          db.movements,
          MovementsCompanion.insert(
            id: m['id'].toString(),
            qrCode: Value(m['qr_code']?.toString()),
            kind: m['kind'].toString(),
            stockClass: Value(m['stock_class']?.toString() ?? 'standard'),
            weight: (m['weight'] as num).toDouble(),
            itemCount: Value((m['item_count'] as num?)?.toInt() ?? 0),
            material: m['material'].toString(),
            materialSpec: Value(m['material_spec']?.toString()),
            partyName: Value(m['party_name']?.toString()),
            driverName: Value(m['driver_name']?.toString()),
            vehicleNumber: Value(m['vehicle_number']?.toString()),
            notes: Value(m['notes']?.toString()),
            warehouseId: Value(m['warehouse_id']?.toString()),
            returnOf: Value(m['return_of']?.toString()),
            returnReason: Value(m['return_reason']?.toString()),
            transferId: Value(m['transfer_id']?.toString()),
            invoiceNumber: Value(m['invoice_number']?.toString()),
            verified: Value(m['verified'] == true),
            syncStatus: const Value('synced'),
            createdAt: Value(ts),
            updatedAt: Value(ts),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  Future<void> _pullInvoices() async {
    final res = await dio.getTable(
      'invoices',
      select: 'id,invoice_number,customer_name,driver_name,vehicle_number,total,priced,priced_total,verified,warehouse_id,created_at',
      query: {'order': 'created_at.desc', 'limit': '300'},
    );
    final list = (res.data as List?) ?? [];
    await db.batch((b) {
      for (final raw in list) {
        final i = raw as Map<String, dynamic>;
        final ts = DateTime.tryParse(i['created_at']?.toString() ?? '') ?? DateTime.now().toUtc();
        b.insert(
          db.invoices,
          InvoicesCompanion.insert(
            id: i['id'].toString(),
            invoiceNumber: Value(i['invoice_number']?.toString()),
            customerName: i['customer_name'].toString(),
            driverName: Value(i['driver_name']?.toString()),
            vehicleNumber: Value(i['vehicle_number']?.toString()),
            total: Value((i['total'] as num?)?.toDouble() ?? 0),
            priced: Value(i['priced'] == true),
            pricedTotal: Value((i['priced_total'] as num?)?.toDouble()),
            verified: Value(i['verified'] == true),
            warehouseId: Value(i['warehouse_id']?.toString()),
            syncStatus: const Value('synced'),
            createdAt: Value(ts),
            updatedAt: Value(ts),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  Future<void> _pullAttachmentBatches() async {
    final res = await dio.getTable(
      'import_attachment_batches',
      select: 'id,batch_code,warehouse_id,movement_ids,total_weight,driver_name,vehicle_number,notes,images,reviewed,created_at',
      query: {'order': 'created_at.desc', 'limit': '200'},
    );
    final list = (res.data as List?) ?? [];
    await db.batch((b) {
      for (final raw in list) {
        final x = raw as Map<String, dynamic>;
        final ts = DateTime.tryParse(x['created_at']?.toString() ?? '') ?? DateTime.now().toUtc();
        b.insert(
          db.importAttachmentBatches,
          ImportAttachmentBatchesCompanion.insert(
            id: x['id'].toString(),
            batchCode: Value(x['batch_code']?.toString()),
            warehouseId: x['warehouse_id'].toString(),
            movementIdsJson: jsonEncode(x['movement_ids'] ?? []),
            totalWeight: Value((x['total_weight'] as num?)?.toDouble() ?? 0),
            driverName: Value(x['driver_name']?.toString() ?? ''),
            vehicleNumber: Value(x['vehicle_number']?.toString() ?? ''),
            notes: Value(x['notes']?.toString() ?? ''),
            remoteImagesJson: Value(jsonEncode(x['images'] ?? [])),
            reviewed: Value(x['reviewed'] == true),
            syncStatus: const Value('synced'),
            createdAt: Value(ts),
            updatedAt: Value(ts),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  Future<void> _pullTransfers() async {
    final res = await dio.getTable(
      'warehouse_transfers',
      select: 'id,transfer_code,source_warehouse_id,destination_warehouse_id,status,items,total_weight,driver_name,vehicle_number,notes,created_at',
      query: {'order': 'created_at.desc', 'limit': '200'},
    );
    final list = (res.data as List?) ?? [];
    await db.batch((b) {
      for (final raw in list) {
        final t = raw as Map<String, dynamic>;
        final ts = DateTime.tryParse(t['created_at']?.toString() ?? '') ?? DateTime.now().toUtc();
        b.insert(
          db.warehouseTransfers,
          WarehouseTransfersCompanion.insert(
            id: t['id'].toString(),
            transferCode: Value(t['transfer_code']?.toString()),
            sourceWarehouseId: t['source_warehouse_id'].toString(),
            destinationWarehouseId: t['destination_warehouse_id'].toString(),
            status: Value(t['status']?.toString() ?? 'pending'),
            itemsJson: jsonEncode(t['items'] ?? []),
            totalWeight: (t['total_weight'] as num).toDouble(),
            driverName: Value(t['driver_name']?.toString() ?? ''),
            vehicleNumber: Value(t['vehicle_number']?.toString() ?? ''),
            notes: Value(t['notes']?.toString() ?? ''),
            syncStatus: const Value('synced'),
            createdAt: Value(ts),
            updatedAt: Value(ts),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  Future<void> _pullMaterials() async {
    final res = await dio.getTable('materials', select: 'id,name,created_at');
    final list = (res.data as List?) ?? [];
    await db.batch((b) {
      for (final raw in list) {
        final m = raw as Map<String, dynamic>;
        b.insert(
          db.materials,
          MaterialsCompanion.insert(
            id: m['id'].toString(),
            name: m['name'].toString(),
            updatedAt: Value(DateTime.tryParse(m['created_at']?.toString() ?? '') ?? DateTime.now().toUtc()),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  Future<void> _pullDirectory() async {
    final res = await dio.getTable('directory_entries', select: 'id,kind,name,phone,notes,created_at');
    final list = (res.data as List?) ?? [];
    await db.batch((b) {
      for (final raw in list) {
        final d = raw as Map<String, dynamic>;
        b.insert(
          db.directoryEntries,
          DirectoryEntriesCompanion.insert(
            id: d['id'].toString(),
            kind: d['kind'].toString(),
            name: d['name'].toString(),
            phone: Value(d['phone']?.toString() ?? ''),
            notes: Value(d['notes']?.toString() ?? ''),
            updatedAt: Value(DateTime.tryParse(d['created_at']?.toString() ?? '') ?? DateTime.now().toUtc()),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  Future<void> _pullWarehouses() async {
    final res = await dio.getTable(
      'warehouses',
      select: 'id,name,services,invoice_address,invoice_phones,invoice_footer_note,active',
    );
    final list = (res.data as List?) ?? [];
    await db.batch((b) {
      for (final raw in list) {
        final w = raw as Map<String, dynamic>;
        b.insert(
          db.warehouses,
          WarehousesCompanion.insert(
            id: w['id'].toString(),
            name: w['name'].toString(),
            servicesJson: Value(jsonEncode(w['services'] ?? [])),
            invoiceAddress: Value(w['invoice_address']?.toString() ?? ''),
            invoicePhones: Value(w['invoice_phones']?.toString() ?? ''),
            invoiceFooterNote: Value(w['invoice_footer_note']?.toString() ?? ''),
            active: Value(w['active'] == true),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  Future<void> dispose() async {
    await _sub?.cancel();
  }
}
