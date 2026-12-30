import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../../core/config/app_config.dart';
import '../../core/network/dio_client.dart';
import '../../core/sync/connectivity_service.dart';
import '../local/app_database.dart';

/// محرك المزامنة ثنائي الاتجاه (Offline-First) الموثوق:
/// 1) كل عملية تُحفظ محلياً فوراً مع UUID v4 داخل جدول SyncQueue بحالة `pending`.
/// 2) يرفع صور الوزن ومرفقات الدفعات تلقائياً إلى Storage قبل حفظ الحركة.
/// 3) يحذف الصفوف المؤقتة المحلية فور نجاح الرفع (بما فيها `rolling_job`) لمنع أي تكرار في السجل.
/// 4) يسحب جميع الجداول بشكل معزول (فشل جدول واحد لا يوقف بقية الجداول).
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
    _periodicTimer = Timer.periodic(const Duration(seconds: 45), (_) {
      if (connectivity.isOnline && !_running) {
        unawaited(syncNow());
      }
    });
  }

  final AppDatabase db;
  final DioClient dio;
  final ConnectivityService connectivity;
  final Uuid _uuid = const Uuid();
  StreamSubscription<NetworkSyncState>? _sub;
  Timer? _periodicTimer;
  bool _running = false;
  String? lastSyncError;
  DateTime? lastSyncedAt;
  String? _scopedWarehouseId;

  /// تحديد المستودع النشط للعزل التام (null للإدارة والمعدّل لرؤية كل المستودعات).
  void setScopedWarehouse(String? warehouseId) {
    final clean = warehouseId?.trim();
    _scopedWarehouseId = (clean == null || clean.isEmpty) ? null : clean;
  }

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
            retryCount: const Value(0),
            lastError: const Value(null),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
    if (connectivity.isOnline) {
      unawaited(syncNow());
    }
    return opId;
  }

  /// إعادة محاولة جميع العناصر الفاشلة في الطابور يدوياً.
  Future<void> retryFailed() async {
    await (db.update(db.syncQueue)..where((t) => t.status.equals('failed'))).write(
      SyncQueueCompanion(
        status: const Value('pending'),
        retryCount: const Value(0),
        lastError: const Value(null),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
    await syncNow(force: true);
  }

  /// تنفيذ مزامنة كاملة: Push Queue ثم Pull جميع الجداول.
  Future<void> syncNow({bool force = false}) async {
    if (_running) return;
    if (!force && !connectivity.isOnline) return;
    final hasSession = await dio.ensureFreshSession();
    if (!hasSession) return;

    _running = true;
    lastSyncError = null;
    connectivity.setSyncing(true);
    try {
      await _pushPendingQueue();
      await _pullReferenceData();
      lastSyncedAt = DateTime.now();
    } catch (e) {
      lastSyncError = DioClient.formatError(e);
    } finally {
      _running = false;
      connectivity.setSyncing(false);
    }
  }

  Future<void> _pushPendingQueue() async {
    final pending = await (db.select(db.syncQueue)
          ..where((t) =>
              t.status.isIn(['pending', 'failed']) &
              t.retryCount.isSmallerThanValue(AppConfig.maxSyncRetries))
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

        // رفع صور دفعات المرفقات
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

        // رفع صورة الوزن الإلزامية للحركة قبل إدراج الحركة في movements
        String? uploadedWeightImage;
        if (item.entityType == 'movements' && localPaths.isNotEmpty && (payload['image_url'] == null || payload['image_url'].toString().isEmpty)) {
          final whId = payload['warehouse_id']?.toString() ?? 'shared';
          final path = localPaths.first;
          final name = path.split(RegExp(r'[/\\]')).last;
          final ext = name.contains('.') ? name.split('.').last.toLowerCase() : 'jpg';
          final remotePath = 'weights/$whId/${item.id}.$ext';
          await dio.uploadImage(localPath: path, remotePath: remotePath);
          payload['image_url'] = remotePath;
          uploadedWeightImage = remotePath;
        }

        if (item.operation == 'rpc' && item.rpcName != null) {
          await dio.rpc(item.rpcName!, payload);
        } else {
          await dio.dio.post<dynamic>(
            '/rest/v1/${item.entityType}',
            data: payload,
            options: Options(headers: {'Prefer': 'resolution=merge-duplicates,return=minimal'}),
          );
        }

        await (db.update(db.syncQueue)..where((t) => t.id.equals(item.id))).write(
          SyncQueueCompanion(
            status: const Value('synced'),
            lastError: const Value(null),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );

        await _reconcileLocalRowAfterPush(item, uploadedWeightImage: uploadedWeightImage);
      } catch (e) {
        final msg = DioClient.formatError(e);
        lastSyncError = msg;
        await (db.update(db.syncQueue)..where((t) => t.id.equals(item.id))).write(
          SyncQueueCompanion(
            status: const Value('failed'),
            retryCount: Value(item.retryCount + 1),
            lastError: Value(msg),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
      }
    }
  }

  /// تنظيف/تحديث الصف المؤقت محلياً بعد نجاح رفعه حتى لا يتكرر عند سحب نسخة السيرفر.
  Future<void> _reconcileLocalRowAfterPush(SyncQueueData item, {String? uploadedWeightImage}) async {
    switch (item.entityType) {
      case 'movements':
        await (db.update(db.movements)..where((t) => t.id.equals(item.id))).write(
          MovementsCompanion(
            syncStatus: const Value('synced'),
            imageUrl: uploadedWeightImage != null ? Value(uploadedWeightImage) : const Value.absent(),
          ),
        );
      case 'rolling_job':
        // السيرفر ينشئ UUID جديداً لسجل الدرفلة؛ نحذف الصف المؤقت منعاً لتكرار السجل
        await (db.delete(db.rollingJobs)..where((t) => t.id.equals(item.id))).go();
      case 'return':
        await (db.delete(db.movements)..where((t) => t.id.equals(item.id))).go();
      case 'invoice_from_exports':
        await (db.delete(db.invoiceItems)..where((t) => t.invoiceId.equals(item.id))).go();
        await (db.delete(db.invoices)..where((t) => t.id.equals(item.id))).go();
      case 'attachment_batch':
        await (db.delete(db.importAttachmentBatches)..where((t) => t.id.equals(item.id))).go();
      case 'customer_coil':
        await (db.delete(db.customerCoilOrders)..where((t) => t.id.equals(item.id))).go();
      case 'customer_coil_action':
        final payload = Map<String, dynamic>.from(jsonDecode(item.payloadJson) as Map);
        final data = payload['_data'];
        if (data is Map && data['id'] != null) {
          await (db.update(db.customerCoilOrders)..where((t) => t.id.equals(data['id'].toString()))).write(
            const CustomerCoilOrdersCompanion(syncStatus: Value('synced')),
          );
        }
      case 'price_purchase':
        final payload = Map<String, dynamic>.from(jsonDecode(item.payloadJson) as Map);
        final movId = payload['p_movement_id']?.toString();
        if (movId != null) {
          await (db.update(db.importPurchasePrices)..where((t) => t.movementId.equals(movId))).write(
            const ImportPurchasePricesCompanion(syncStatus: Value('synced')),
          );
        }
    }
  }

  /// سحب جميع الجداول بشكل معزول (كل جدول داخل try/catch مستقل).
  Future<void> _pullReferenceData() async {
    final errors = <String>[];
    Future<void> safePull(String name, Future<void> Function() fn) async {
      try {
        await fn();
      } catch (e) {
        errors.add('$name: ${DioClient.formatError(e)}');
      }
    }

    await safePull('materials', _pullMaterials);
    await safePull('material_specs', _pullMaterialSpecs);
    await safePull('directory', _pullDirectory);
    await safePull('warehouses', _pullWarehouses);
    await safePull('movements', _pullMovements);
    await safePull('invoices', _pullInvoices);
    await safePull('attachments', _pullAttachmentBatches);
    await safePull('transfers', _pullTransfers);
    await safePull('rolling_jobs', _pullRollingJobs);
    await safePull('customer_coils', _pullCustomerCoils);
    await safePull('purchase_prices', _pullPurchasePrices);

    if (errors.isNotEmpty) {
      lastSyncError = errors.first;
    }
  }

  Future<void> _pullMovements() async {
    final query = <String, dynamic>{'order': 'created_at.desc', 'limit': '2000'};
    if (_scopedWarehouseId != null) {
      query['warehouse_id'] = 'eq.$_scopedWarehouseId';
    }
    final res = await dio.getTable(
      'movements',
      select:
          'id,qr_code,kind,stock_class,weight,item_count,material,material_spec,party_name,driver_name,vehicle_number,notes,warehouse_id,return_of,return_reason,transfer_id,invoice_number,rolling_job_id,source_movement_id,created_by,created_by_name,image_url,verified,created_at',
      query: query,
    );
    final list = (res.data as List?) ?? [];
    if (_scopedWarehouseId != null) {
      await (db.delete(db.movements)
            ..where((t) => t.syncStatus.equals('synced') & t.warehouseId.isNotValue(_scopedWarehouseId!)))
          .go();
    }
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
            rollingJobId: Value(m['rolling_job_id']?.toString()),
            sourceMovementId: Value(m['source_movement_id']?.toString()),
            createdBy: Value(m['created_by']?.toString()),
            createdByName: Value(m['created_by_name']?.toString()),
            imageUrl: Value(m['image_url']?.toString()),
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

  /// سحب الفواتير مع جميع بنودها (`invoice_items`).
  Future<void> _pullInvoices() async {
    final query = <String, dynamic>{'order': 'created_at.desc', 'limit': '400'};
    if (_scopedWarehouseId != null) {
      query['warehouse_id'] = 'eq.$_scopedWarehouseId';
    }
    final res = await dio.getTable(
      'invoices',
      select:
          'id,invoice_number,customer_name,driver_name,vehicle_number,total,priced,priced_total,priced_by_name,priced_at,verified,warehouse_id,created_at,invoice_items(id,material,material_spec,weight,quantity,unit_price,line_total)',
      query: query,
    );
    final list = (res.data as List?) ?? [];
    if (_scopedWarehouseId != null) {
      await (db.delete(db.invoices)
            ..where((t) => t.syncStatus.equals('synced') & t.warehouseId.isNotValue(_scopedWarehouseId!)))
          .go();
    }
    await db.batch((b) {
      for (final raw in list) {
        final i = raw as Map<String, dynamic>;
        final invId = i['id'].toString();
        final ts = DateTime.tryParse(i['created_at']?.toString() ?? '') ?? DateTime.now().toUtc();
        final pricedAt = DateTime.tryParse(i['priced_at']?.toString() ?? '');
        b.insert(
          db.invoices,
          InvoicesCompanion.insert(
            id: invId,
            invoiceNumber: Value(i['invoice_number']?.toString()),
            customerName: i['customer_name']?.toString() ?? '',
            driverName: Value(i['driver_name']?.toString()),
            vehicleNumber: Value(i['vehicle_number']?.toString()),
            total: Value((i['total'] as num?)?.toDouble() ?? 0),
            priced: Value(i['priced'] == true),
            pricedTotal: Value((i['priced_total'] as num?)?.toDouble()),
            pricedByName: Value(i['priced_by_name']?.toString()),
            pricedAt: Value(pricedAt),
            verified: Value(i['verified'] == true),
            warehouseId: Value(i['warehouse_id']?.toString()),
            syncStatus: const Value('synced'),
            createdAt: Value(ts),
            updatedAt: Value(ts),
          ),
          mode: InsertMode.insertOrReplace,
        );
        final items = (i['invoice_items'] as List?) ?? [];
        for (final rawItem in items) {
          final it = rawItem as Map<String, dynamic>;
          b.insert(
            db.invoiceItems,
            InvoiceItemsCompanion.insert(
              id: it['id'].toString(),
              invoiceId: invId,
              material: it['material']?.toString() ?? '',
              materialSpec: Value(it['material_spec']?.toString()),
              weight: Value((it['weight'] as num?)?.toDouble()),
              quantity: Value((it['quantity'] as num?)?.toDouble()),
              unitPrice: Value((it['unit_price'] as num?)?.toDouble()),
              lineTotal: Value((it['line_total'] as num?)?.toDouble()),
            ),
            mode: InsertMode.insertOrReplace,
          );
        }
      }
    });
  }

  /// سحب سجل الدرفلة والهالك (`rolling_jobs` + `rolling_sheets`) مع إزالة أي صفوف محلية قديمة مكررة.
  Future<void> _pullRollingJobs() async {
    final query = <String, dynamic>{'order': 'created_at.desc', 'limit': '500'};
    if (_scopedWarehouseId != null) {
      query['warehouse_id'] = 'eq.$_scopedWarehouseId';
    }
    final res = await dio.getTable(
      'rolling_jobs',
      select:
          'id,movement_id,qr_code,notes,created_at,created_by_name,warehouse_id,mode,consumed_weight,output_weight,remaining_weight,scrap_weight,scrap_notes,movement:movements!rolling_jobs_movement_id_fkey(material,material_spec,weight),sheets:rolling_sheets!rolling_sheets_job_id_fkey(id,sheet_count,length_cm,width_cm,thickness_mm,weight_kg,output_movement:movements!rolling_sheets_output_movement_id_fkey(qr_code))',
      query: query,
    );
    final list = (res.data as List?) ?? [];
    final pendingQueueIds = (await (db.select(db.syncQueue)
              ..where((t) => t.entityType.equals('rolling_job') & t.status.isIn(['pending', 'syncing', 'failed'])))
            .get())
        .map((q) => q.id)
        .toSet();

    // حذف الصفوف المتزامنة القديمة وإعادة إدراج نسخة السيرفر لمنع أي تكرار أو بيانات مستودع آخر
    await (db.delete(db.rollingJobs)..where((t) => t.id.isNotIn(pendingQueueIds.toList()))).go();
    await db.batch((b) {
      for (final raw in list) {
        final j = raw as Map<String, dynamic>;
        final ts = DateTime.tryParse(j['created_at']?.toString() ?? '') ?? DateTime.now().toUtc();
        final mov = j['movement'] as Map<String, dynamic>?;
        final sheets = (j['sheets'] as List?) ?? [];
        b.insert(
          db.rollingJobs,
          RollingJobsCompanion.insert(
            id: j['id'].toString(),
            movementId: Value(j['movement_id']?.toString()),
            qrCode: Value(j['qr_code']?.toString() ?? ''),
            warehouseId: Value(j['warehouse_id']?.toString()),
            mode: Value(j['mode']?.toString() ?? 'partial'),
            consumedWeight: Value((j['consumed_weight'] as num?)?.toDouble() ?? 0),
            outputWeight: Value((j['output_weight'] as num?)?.toDouble() ?? 0),
            remainingWeight: Value((j['remaining_weight'] as num?)?.toDouble() ?? 0),
            scrapWeight: Value((j['scrap_weight'] as num?)?.toDouble() ?? 0),
            scrapNotes: Value(j['scrap_notes']?.toString() ?? ''),
            notes: Value(j['notes']?.toString() ?? ''),
            material: Value(mov?['material']?.toString() ?? 'رول'),
            materialSpec: Value(mov?['material_spec']?.toString() ?? ''),
            sourceWeight: Value((mov?['weight'] as num?)?.toDouble() ?? 0),
            sheetsJson: Value(jsonEncode(sheets)),
            createdByName: Value(j['created_by_name']?.toString() ?? ''),
            syncStatus: const Value('synced'),
            createdAt: Value(ts),
            updatedAt: Value(ts),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  /// سحب أمانات التفريد للعملاء (`customer_coil_orders`).
  Future<void> _pullCustomerCoils() async {
    final query = <String, dynamic>{'order': 'created_at.desc', 'limit': '500'};
    if (_scopedWarehouseId != null) {
      query['warehouse_id'] = 'eq.$_scopedWarehouseId';
    }
    final res = await dio.getTable(
      'customer_coil_orders',
      select:
          'id,code,warehouse_id,owner_name,phone,material,weight,thickness,width,status,notes,output_notes,sheets,scrap_weight,scrap_notes,recipient,created_by_name,flattened_at,delivered_at,verified_at,verified_by_name,created_at',
      query: query,
    );
    final list = (res.data as List?) ?? [];
    if (_scopedWarehouseId != null) {
      await (db.delete(db.customerCoilOrders)
            ..where((t) => t.syncStatus.equals('synced') & t.warehouseId.isNotValue(_scopedWarehouseId!)))
          .go();
    }
    await db.batch((b) {
      for (final raw in list) {
        final c = raw as Map<String, dynamic>;
        final ts = DateTime.tryParse(c['created_at']?.toString() ?? '') ?? DateTime.now().toUtc();
        b.insert(
          db.customerCoilOrders,
          CustomerCoilOrdersCompanion.insert(
            id: c['id'].toString(),
            code: Value(c['code']?.toString()),
            warehouseId: c['warehouse_id']?.toString() ?? '',
            ownerName: c['owner_name']?.toString() ?? '',
            phone: Value(c['phone']?.toString() ?? ''),
            material: Value(c['material']?.toString() ?? 'رول'),
            weight: (c['weight'] as num?)?.toDouble() ?? 0,
            thickness: (c['thickness'] as num?)?.toDouble() ?? 0,
            width: (c['width'] as num?)?.toDouble() ?? 0,
            status: Value(c['status']?.toString() ?? 'received'),
            notes: Value(c['notes']?.toString() ?? ''),
            outputNotes: Value(c['output_notes']?.toString() ?? ''),
            sheetsJson: Value(jsonEncode(c['sheets'] ?? [])),
            scrapWeight: Value((c['scrap_weight'] as num?)?.toDouble() ?? 0),
            scrapNotes: Value(c['scrap_notes']?.toString() ?? ''),
            recipient: Value(c['recipient']?.toString() ?? ''),
            createdByName: Value(c['created_by_name']?.toString() ?? ''),
            flattenedAt: Value(DateTime.tryParse(c['flattened_at']?.toString() ?? '')),
            deliveredAt: Value(DateTime.tryParse(c['delivered_at']?.toString() ?? '')),
            verifiedAt: Value(DateTime.tryParse(c['verified_at']?.toString() ?? '')),
            verifiedByName: Value(c['verified_by_name']?.toString()),
            syncStatus: const Value('synced'),
            createdAt: Value(ts),
            updatedAt: Value(ts),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  /// سحب أسعار شراء الواردات (`import_purchase_prices`) للمدير والمحاسب والإدارة.
  Future<void> _pullPurchasePrices() async {
    final res = await dio.getTable(
      'import_purchase_prices',
      select: 'movement_id,unit_price,total_cost,notes,priced_by_name,priced_at,verified',
      query: {'order': 'priced_at.desc', 'limit': '1000'},
    );
    final list = (res.data as List?) ?? [];
    await db.batch((b) {
      for (final raw in list) {
        final p = raw as Map<String, dynamic>;
        final movId = p['movement_id'].toString();
        final ts = DateTime.tryParse(p['priced_at']?.toString() ?? '') ?? DateTime.now().toUtc();
        b.insert(
          db.importPurchasePrices,
          ImportPurchasePricesCompanion.insert(
            id: movId,
            movementId: movId,
            unitPrice: Value((p['unit_price'] as num?)?.toDouble() ?? 0),
            totalCost: Value((p['total_cost'] as num?)?.toDouble() ?? 0),
            notes: Value(p['notes']?.toString() ?? ''),
            pricedByName: Value(p['priced_by_name']?.toString() ?? ''),
            pricedAt: Value(ts),
            verified: Value(p['verified'] == true),
            syncStatus: const Value('synced'),
            updatedAt: Value(ts),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  Future<void> _pullAttachmentBatches() async {
    final query = <String, dynamic>{'order': 'created_at.desc', 'limit': '300'};
    if (_scopedWarehouseId != null) {
      query['warehouse_id'] = 'eq.$_scopedWarehouseId';
    }
    final res = await dio.getTable(
      'import_attachment_batches',
      select:
          'id,batch_code,warehouse_id,movement_ids,total_weight,driver_name,vehicle_number,notes,images,reviewed,created_by_name,reviewed_by_name,created_at',
      query: query,
    );
    final list = (res.data as List?) ?? [];
    if (_scopedWarehouseId != null) {
      await (db.delete(db.importAttachmentBatches)
            ..where((t) => t.syncStatus.equals('synced') & t.warehouseId.isNotValue(_scopedWarehouseId!)))
          .go();
    }
    await db.batch((b) {
      for (final raw in list) {
        final x = raw as Map<String, dynamic>;
        final ts = DateTime.tryParse(x['created_at']?.toString() ?? '') ?? DateTime.now().toUtc();
        b.insert(
          db.importAttachmentBatches,
          ImportAttachmentBatchesCompanion.insert(
            id: x['id'].toString(),
            batchCode: Value(x['batch_code']?.toString()),
            warehouseId: x['warehouse_id']?.toString() ?? '',
            movementIdsJson: jsonEncode(x['movement_ids'] ?? []),
            totalWeight: Value((x['total_weight'] as num?)?.toDouble() ?? 0),
            driverName: Value(x['driver_name']?.toString() ?? ''),
            vehicleNumber: Value(x['vehicle_number']?.toString() ?? ''),
            notes: Value(x['notes']?.toString() ?? ''),
            remoteImagesJson: Value(jsonEncode(x['images'] ?? [])),
            createdByName: Value(x['created_by_name']?.toString() ?? ''),
            reviewedByName: Value(x['reviewed_by_name']?.toString()),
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
    final query = <String, dynamic>{'order': 'created_at.desc', 'limit': '200'};
    if (_scopedWarehouseId != null) {
      query['or'] = '(source_warehouse_id.eq.$_scopedWarehouseId,destination_warehouse_id.eq.$_scopedWarehouseId)';
    }
    final res = await dio.getTable(
      'warehouse_transfers',
      select:
          'id,transfer_code,source_warehouse_id,destination_warehouse_id,status,items,total_weight,driver_name,vehicle_number,notes,created_at',
      query: query,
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

  Future<void> _pullMaterialSpecs() async {
    final res = await dio.getTable('material_specs', select: 'id,material_id,name,created_at');
    final list = (res.data as List?) ?? [];
    await db.batch((b) {
      for (final raw in list) {
        final s = raw as Map<String, dynamic>;
        b.insert(
          db.materialSpecs,
          MaterialSpecsCompanion.insert(
            id: s['id'].toString(),
            materialId: Value(s['material_id']?.toString()),
            name: s['name'].toString(),
            updatedAt: Value(DateTime.tryParse(s['created_at']?.toString() ?? '') ?? DateTime.now().toUtc()),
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
    _periodicTimer?.cancel();
    await _sub?.cancel();
  }
}
