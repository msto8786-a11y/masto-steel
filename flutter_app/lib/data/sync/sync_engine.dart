import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../../core/config/app_config.dart';
import '../../core/numbering/code_generator.dart';
import '../../core/network/dio_client.dart';
import '../../core/sync/connectivity_service.dart';
import '../local/app_database.dart';
import 'sync_queue_guard.dart';

/// محرك المزامنة ثنائي الاتجاه (Offline-First) الموثوق:
/// 1) كل عملية تُفحص مسبقاً (`SyncQueueGuard`) قبل إدراجها في الطابور وقبل إرسالها للسيرفر.
/// 2) تنفيذ متسلسل صارم حسب الترتيب الزمني الحقيقي (`createdAt ASC`).
/// 3) منع الفشل المتسلسل: عند وجود عملية معلّقة/فاشلة/تحتاج مراجعة، تُؤجَّل العمليات التابعة (`blocked`)
///    دون تكرار إرسالها أو رفع عدّاد الفشل بشكل مضلل.
/// 4) زر «إعادة محاولة» يحدّث الحالة من السيرفر أولاً قبل إعادة الإرسال، والإلغاء ينظّف الصف المحلي.
class SyncEngine {
  SyncEngine({
    required this.db,
    required this.dio,
    required this.connectivity,
    this.enableAutoTimer = true,
    this.pushOverride,
    this.pullOverride,
    this.fetchTableOverride,
    this.pageSize = 1000,
  }) {
    if (enableAutoTimer) {
      _sub = connectivity.stateStream.listen((state) {
        if (state == NetworkSyncState.online) {
          unawaited(syncNow());
        }
      });
      _periodicTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        if (connectivity.isOnline && !_running) {
          unawaited(syncNow());
        }
      });
    }
  }

  final AppDatabase db;
  final DioClient dio;
  final ConnectivityService connectivity;
  final bool enableAutoTimer;
  final Future<dynamic> Function(SyncQueueData item, Map<String, dynamic> payload)? pushOverride;
  final Future<void> Function()? pullOverride;
  final Future<List<Map<String, dynamic>>> Function(String table, String select, Map<String, dynamic> query)?
      fetchTableOverride;
  final int pageSize;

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

  /// إدراج عملية جديدة في طابور الانتظار المحلي بحالة pending بعد التحقق المسبق.
  Future<String> enqueue({
    required String entityType,
    required String operation,
    String? rpcName,
    required Map<String, dynamic> payload,
    List<String> localFilePaths = const [],
    String? id,
    DateTime? createdAt,
    bool validateBeforeEnqueue = true,
  }) async {
    final opId = id ?? _uuid.v4();
    if (validateBeforeEnqueue) {
      final check = await SyncQueueGuard.validateOperation(
        db,
        entityType: entityType,
        id: opId,
        payload: payload,
        isBeforeEnqueue: true,
      );
      if (!check.ok) {
        throw SyncValidationException(check.message ?? 'العملية غير صالحة');
      }
    }

    final ts = createdAt ?? DateTime.now().toUtc();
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
            createdAt: Value(ts),
            updatedAt: Value(ts),
          ),
        );
    if (enableAutoTimer && connectivity.isOnline) {
      unawaited(syncNow());
    }
    return opId;
  }

  /// إعادة محاولة جميع العناصر الفاشلة/المؤجّلة/التي تحتاج مراجعة:
  /// يحدّث الحالة من السيرفر أولاً ثم يعيد التحقق والإرسال بالترتيب الزمني.
  Future<void> retryFailed() async {
    await _runWithRefreshBeforeRetry();
  }

  /// إعادة محاولة عنصر محدد (مع تحديث الحالة من السيرفر أولاً وفك تأجيل التوابع).
  Future<void> retryItem(String id) async {
    await _runWithRefreshBeforeRetry(onlyId: id);
  }

  Future<void> _runWithRefreshBeforeRetry({String? onlyId}) async {
    if (_running) return;
    if (pullOverride == null) {
      final hasSession = await dio.ensureFreshSession();
      if (!hasSession) return;
    }

    _running = true;
    lastSyncError = null;
    connectivity.setSyncing(true);
    try {
      // 1) تحديث الحالة من السيرفر أولاً قبل إعادة الإرسال
      await _pullAllSafe();

      // 2) إعادة تفعيل العناصر المطلوبة + أي عناصر مؤجّلة (`blocked`) لإعادة تقييمها
      final now = DateTime.now().toUtc();
      if (onlyId != null) {
        await (db.update(db.syncQueue)..where((t) => t.id.equals(onlyId) | t.status.equals('blocked'))).write(
          SyncQueueCompanion(
            status: const Value('pending'),
            retryCount: const Value(0),
            lastError: const Value(null),
            updatedAt: Value(now),
          ),
        );
      } else {
        await (db.update(db.syncQueue)
              ..where((t) => t.status.isIn(['failed', 'blocked', 'needs_review'])))
            .write(
          SyncQueueCompanion(
            status: const Value('pending'),
            retryCount: const Value(0),
            lastError: const Value(null),
            updatedAt: Value(now),
          ),
        );
      }

      // 3) تنفيذ الطابور بالترتيب الزمني مع التحقق المسبق ومنع الفشل المتسلسل
      await _pushPendingQueue();

      // 4) سحب نهائي لتأكيد تطابق الحالة المحلية مع السيرفر
      await _pullAllSafe();
      lastSyncedAt = DateTime.now();
    } catch (e) {
      lastSyncError = DioClient.formatError(e);
    } finally {
      _running = false;
      connectivity.setSyncing(false);
    }
  }

  /// إلغاء عملية من الطابور وتنظيف/التراجع عن السجل المحلي المرتبط بها.
  Future<void> cancelQueueItem(String id) async {
    final item = await (db.select(db.syncQueue)..where((t) => t.id.equals(id))).getSingleOrNull();
    if (item == null) return;

    await (db.delete(db.syncQueue)..where((t) => t.id.equals(id))).go();
    await _cleanupLocalRowOnCancel(item);

    // إعادة تقييم العناصر المؤجّلة (`blocked`) بعد إلغاء العملية العالقة
    await (db.update(db.syncQueue)..where((t) => t.status.equals('blocked'))).write(
      SyncQueueCompanion(
        status: const Value('pending'),
        lastError: const Value(null),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<void> _cleanupLocalRowOnCancel(SyncQueueData item) async {
    switch (item.entityType) {
      case 'movements':
      case 'return':
        await (db.delete(db.movements)..where((t) => t.id.equals(item.id) & t.syncStatus.isNotValue('synced'))).go();
      case 'rolling_job':
        await (db.delete(db.rollingJobs)..where((t) => t.id.equals(item.id) & t.syncStatus.isNotValue('synced'))).go();
        await (db.delete(db.movements)
              ..where((t) => t.rollingJobId.equals(item.id) & t.syncStatus.isNotValue('synced')))
            .go();
      case 'invoice_from_exports':
        await (db.delete(db.invoiceItems)..where((t) => t.invoiceId.equals(item.id))).go();
        await (db.delete(db.invoices)..where((t) => t.id.equals(item.id) & t.syncStatus.isNotValue('synced'))).go();
      case 'attachment_batch':
        await (db.delete(db.importAttachmentBatches)..where((t) => t.id.equals(item.id) & t.syncStatus.isNotValue('synced'))).go();
      case 'customer_coil':
        await (db.delete(db.customerCoilOrders)..where((t) => t.id.equals(item.id) & t.syncStatus.isNotValue('synced'))).go();
      case 'customer_coil_action':
        // إعادة سحب حالة الأمانة الحقيقية من السيرفر إن أمكن
        try {
          if (pullOverride != null) {
            await pullOverride!();
          } else if (connectivity.isOnline) {
            await _pullCustomerCoils();
          }
        } catch (_) {}
      case 'price_purchase':
        final payload = _decodePayload(item.payloadJson);
        final movId = payload['p_movement_id']?.toString();
        if (movId != null) {
          await (db.delete(db.importPurchasePrices)..where((t) => t.movementId.equals(movId) & t.syncStatus.isNotValue('synced'))).go();
        }
    }
  }

  /// تنفيذ مزامنة كاملة: Push Queue (بالتسلسل الزمني) ثم Pull جميع الجداول.
  Future<void> syncNow({bool force = false}) async {
    if (_running) return;
    if (!force && !connectivity.isOnline && pushOverride == null) return;
    if (pushOverride == null) {
      final hasSession = await dio.ensureFreshSession();
      if (!hasSession) return;
    }

    _running = true;
    lastSyncError = null;
    connectivity.setSyncing(true);
    try {
      await _pushPendingQueue();
      await _pullAllSafe();
      lastSyncedAt = DateTime.now();
    } catch (e) {
      lastSyncError = DioClient.formatError(e);
    } finally {
      _running = false;
      connectivity.setSyncing(false);
    }
  }

  /// دالة مساعدة للاختبار المباشر لمعالجة طابور المزامنة بالتسلسل الزمني.
  Future<void> processQueueOnce() => _pushPendingQueue();

  Future<void> _pullAllSafe() async {
    if (pullOverride != null) {
      await pullOverride!();
    } else {
      await _pullReferenceData();
    }
  }

  Map<String, dynamic> _decodePayload(String raw) {
    try {
      final d = jsonDecode(raw);
      if (d is Map) return Map<String, dynamic>.from(d);
    } catch (_) {}
    return <String, dynamic>{};
  }

  bool _isBusinessValidationHttpError(Object e) {
    if (e is DioException) {
      final code = e.response?.statusCode;
      if (code != null && code >= 400 && code < 500 && code != 401 && code != 408 && code != 429) {
        return true;
      }
    }
    return false;
  }

  Future<void> _pushPendingQueue() async {
    // قراءة جميع العناصر غير المتزامنة بترتيبها الزمني الحقيقي
    final queue = await (db.select(db.syncQueue)
          ..where((t) => t.status.isIn(['pending', 'blocked', 'failed', 'needs_review']))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt), (t) => OrderingTerm.asc(t.id)]))
        .get();

    final blockedKeys = <String>{};
    final excludedInvalidIds = queue
        .where((q) => q.status == 'failed' || q.status == 'needs_review' || q.status == 'blocked')
        .map((q) => q.id)
        .toSet();

    for (final rawItem in queue) {
      // إعادة قراءة العنصر لاحتمال تحديث payload الخاص به (مثل ربط UUID الأمانة بعد نجاح استلامها)
      final item = await (db.select(db.syncQueue)..where((t) => t.id.equals(rawItem.id))).getSingleOrNull();
      if (item == null || item.status == 'synced') continue;

      final payload = _decodePayload(item.payloadJson);
      final deps = SyncQueueGuard.dependencyKeys(item.entityType, item.id, payload);
      final prod = SyncQueueGuard.producedKeys(item.entityType, item.id, payload);

      // 1) العناصر التي تحتاج مراجعة أو استنفدت محاولات الشبكة لا يُعاد إرسالها تلقائياً كل دقيقة
      if (item.status == 'needs_review' || (item.status == 'failed' && item.retryCount >= AppConfig.maxSyncRetries)) {
        blockedKeys.addAll(deps);
        blockedKeys.addAll(prod);
        continue;
      }

      // 2) منع الفشل المتسلسل: إذا كان هناك عنصر سابق معلّق/فاشل في نفس النطاق، نؤجّل هذا العنصر دون رفع retryCount
      if (SyncQueueGuard.hasBlockedDependency(item.entityType, item.id, payload, blockedKeys)) {
        final msg = SyncQueueGuard.deferMessageFor(item.entityType);
        await (db.update(db.syncQueue)..where((t) => t.id.equals(item.id))).write(
          SyncQueueCompanion(
            status: const Value('blocked'),
            lastError: Value(msg),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
        blockedKeys.addAll(deps);
        blockedKeys.addAll(prod);
        excludedInvalidIds.add(item.id);
        continue;
      }

      // 3) التحقق المسبق قبل الإرسال للسيرفر (رصيد المخزون / توفر وحالة الأمانة) دون رفع retryCount
      final preCheck = await SyncQueueGuard.validateOperation(
        db,
        entityType: item.entityType,
        id: item.id,
        payload: payload,
        isBeforeEnqueue: false,
        excludedFailedOrNeedsReviewIds: excludedInvalidIds,
      );
      if (!preCheck.ok) {
        final msg = preCheck.message ?? 'العملية غير صالحة للمزامنة';
        lastSyncError = msg;
        await (db.update(db.syncQueue)..where((t) => t.id.equals(item.id))).write(
          SyncQueueCompanion(
            status: const Value('needs_review'),
            lastError: Value(msg),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
        blockedKeys.addAll(deps);
        blockedKeys.addAll(prod);
        excludedInvalidIds.add(item.id);
        continue;
      }

      // 4) بدء إرسال العنصر الصالح
      await (db.update(db.syncQueue)..where((t) => t.id.equals(item.id))).write(
        SyncQueueCompanion(
          status: const Value('syncing'),
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );

      try {
        final localPaths = List<String>.from(jsonDecode(item.localFilePathsJson) as List);
        String? uploadedWeightImage;
        dynamic responseData;

        if (pushOverride != null) {
          responseData = await pushOverride!(item, payload);
        } else {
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
          if (item.entityType == 'movements' &&
              localPaths.isNotEmpty &&
              (payload['image_url'] == null || payload['image_url'].toString().isEmpty)) {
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
            final res = await dio.rpc(item.rpcName!, payload);
            responseData = res.data;
          } else {
            try {
              final res = await dio.dio.post<dynamic>(
                '/rest/v1/${item.entityType}',
                data: payload,
                options: Options(headers: {'Prefer': 'resolution=merge-duplicates,return=minimal'}),
              );
              responseData = res.data;
            } on DioException catch (de) {
              final body = de.response?.data?.toString() ?? '';
              final isQrConflict = item.entityType == 'movements' &&
                  payload['qr_code'] != null &&
                  (de.response?.statusCode == 409 || body.contains('23505')) &&
                  body.contains('qr_code');
              final isLegacyRollingTriggerOnDirectExport = item.entityType == 'movements' &&
                  payload['kind'] == 'export' &&
                  payload['rolling_job_id'] == null &&
                  payload['source_movement_id'] != null &&
                  (body.contains('تُنشأ أرصدة التحويل') || body.contains('شاشة الدرفلة فقط'));

              if (isQrConflict) {
                // في حال تعارض رمز QR بين جهازين عملا أوفلاين، نرقّي الرمز تلقائياً ونعيد المحاولة
                final bumped = CodeGenerator.bumpCode(payload['qr_code'].toString());
                payload['qr_code'] = bumped;
                await (db.update(db.movements)..where((t) => t.id.equals(item.id))).write(
                  MovementsCompanion(qrCode: Value(bumped)),
                );
                final res = await dio.dio.post<dynamic>(
                  '/rest/v1/${item.entityType}',
                  data: payload,
                  options: Options(headers: {'Prefer': 'resolution=merge-duplicates,return=minimal'}),
                );
                responseData = res.data;
              } else if (isLegacyRollingTriggerOnDirectExport) {
                // توافق عكسي مع Trigger قاعدة البيانات القديم الذي يرفض source_movement_id خارج commit_rolling:
                // نزيل source_movement_id من الطلب البعيد فقط حتى تمر حركة الصادر وتتحرر كل الفواتير المعلّقة عليها فوراً.
                final fallbackPayload = Map<String, dynamic>.from(payload)..remove('source_movement_id');
                final res = await dio.dio.post<dynamic>(
                  '/rest/v1/${item.entityType}',
                  data: fallbackPayload,
                  options: Options(headers: {'Prefer': 'resolution=merge-duplicates,return=minimal'}),
                );
                responseData = res.data;
              } else {
                rethrow;
              }
            }
          }
        }

        await (db.update(db.syncQueue)..where((t) => t.id.equals(item.id))).write(
          SyncQueueCompanion(
            status: const Value('synced'),
            lastError: const Value(null),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );

        excludedInvalidIds.remove(item.id);
        await _reconcileLocalRowAfterPush(
          item,
          uploadedWeightImage: uploadedWeightImage,
          responseData: responseData,
        );
      } catch (e) {
        final msg = DioClient.formatError(e);
        lastSyncError = msg;
        final isBusinessErr = _isBusinessValidationHttpError(e);
        await (db.update(db.syncQueue)..where((t) => t.id.equals(item.id))).write(
          SyncQueueCompanion(
            status: Value(isBusinessErr ? 'needs_review' : 'failed'),
            retryCount: Value(isBusinessErr ? item.retryCount : item.retryCount + 1),
            lastError: Value(msg),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
        // حجب العمليات التابعة في نفس النطاق حتى لا تتكرر أخطاء متسلسلة
        blockedKeys.addAll(deps);
        blockedKeys.addAll(prod);
        excludedInvalidIds.add(item.id);
      }
    }
  }

  /// تنظيف/تحديث الصف المؤقت محلياً بعد نجاح رفعه حتى لا يتكرر عند سحب نسخة السيرفر.
  Future<void> _reconcileLocalRowAfterPush(
    SyncQueueData item, {
    String? uploadedWeightImage,
    dynamic responseData,
  }) async {
    switch (item.entityType) {
      case 'movements':
        await (db.update(db.movements)..where((t) => t.id.equals(item.id))).write(
          MovementsCompanion(
            syncStatus: const Value('synced'),
            imageUrl: uploadedWeightImage != null ? Value(uploadedWeightImage) : const Value.absent(),
          ),
        );
      case 'rolling_job':
        await (db.delete(db.rollingJobs)..where((t) => t.id.equals(item.id))).go();
        await (db.delete(db.movements)
              ..where((t) => t.rollingJobId.equals(item.id) & t.syncStatus.isNotValue('synced')))
            .go();
      case 'return':
        await (db.delete(db.movements)..where((t) => t.id.equals(item.id))).go();
      case 'invoice_from_exports':
        await (db.delete(db.invoiceItems)..where((t) => t.invoiceId.equals(item.id))).go();
        await (db.delete(db.invoices)..where((t) => t.id.equals(item.id))).go();
      case 'attachment_batch':
        await (db.delete(db.importAttachmentBatches)..where((t) => t.id.equals(item.id))).go();
      case 'customer_coil':
        // إذا أعاد السيرفر UUID جديداً للأمانة نربطه بأي customer_coil_action تابعة في الطابور
        String? serverCoilId;
        if (responseData is Map && responseData['id'] != null) {
          serverCoilId = responseData['id'].toString();
        }
        if (serverCoilId != null && serverCoilId.isNotEmpty && serverCoilId != item.id) {
          final queuedActions = await (db.select(db.syncQueue)
                ..where((t) => t.entityType.equals('customer_coil_action') & t.status.isNotValue('synced')))
              .get();
          for (final qa in queuedActions) {
            final p = _decodePayload(qa.payloadJson);
            final data = p['_data'];
            if (data is Map && data['id']?.toString() == item.id) {
              final updatedData = Map<String, dynamic>.from(data)..['id'] = serverCoilId;
              p['_data'] = updatedData;
              await (db.update(db.syncQueue)..where((t) => t.id.equals(qa.id))).write(
                SyncQueueCompanion(
                  payloadJson: Value(jsonEncode(p)),
                  updatedAt: Value(DateTime.now().toUtc()),
                ),
              );
            }
          }
        }
        await (db.delete(db.customerCoilOrders)..where((t) => t.id.equals(item.id))).go();
      case 'customer_coil_action':
        final payload = _decodePayload(item.payloadJson);
        final data = payload['_data'];
        if (data is Map && data['id'] != null) {
          await (db.update(db.customerCoilOrders)..where((t) => t.id.equals(data['id'].toString()))).write(
            const CustomerCoilOrdersCompanion(syncStatus: Value('synced')),
          );
        }
      case 'price_purchase':
        final payload = _decodePayload(item.payloadJson);
        final movId = payload['p_movement_id']?.toString();
        if (movId != null) {
          await (db.update(db.importPurchasePrices)..where((t) => t.movementId.equals(movId))).write(
            const ImportPurchasePricesCompanion(syncStatus: Value('synced')),
          );
        }
    }
  }

  /// سحب جميع الجداول بشكل معزول (كل جدول داخل try/catch مستقل) مع تصفّح كامل دون سقف 2000 صف.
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

  /// دالة مساعدة للسحب المباشر (مفيدة للاختبارات وتحديث الجداول دون دفع الطابور).
  Future<void> pullMovementsForTesting() => _pullMovements();

  /// سحب جميع الصفحات من PostgREST بدون أي سقف ثابت (limit/offset مع ترتيب ثابت حتمي).
  Future<List<Map<String, dynamic>>> _fetchAllPages(
    String table, {
    required String select,
    Map<String, dynamic> baseQuery = const {},
    String order = 'created_at.desc,id.desc',
  }) async {
    final all = <Map<String, dynamic>>[];
    final seenIds = <String>{};
    var offset = 0;
    final limit = pageSize > 0 ? pageSize : 1000;

    while (true) {
      final pageQuery = <String, dynamic>{
        ...baseQuery,
        'order': order,
        'limit': '$limit',
        'offset': '$offset',
      };
      final List<dynamic> page;
      if (fetchTableOverride != null) {
        page = await fetchTableOverride!(table, select, pageQuery);
      } else {
        final res = await dio.getTable(table, select: select, query: pageQuery);
        page = (res.data as List?) ?? const [];
      }
      for (final raw in page) {
        if (raw is! Map) continue;
        final row = Map<String, dynamic>.from(raw);
        final key = row['id']?.toString() ?? row['movement_id']?.toString();
        if (key != null && !seenIds.add(key)) continue;
        all.add(row);
      }
      if (page.length < limit) break;
      offset += page.length;
      if (offset >= 250000) break; // حد أمان من الحلقات اللانهائية
    }
    return all;
  }

  /// حذف معرّفات متقادمة على دفعات آمنة لـ SQLite (الحد الأقصى للمتغيرات في IN).
  Future<void> _deleteByIdChunks(
    Iterable<String> staleIds,
    Future<void> Function(List<String> chunk) deleteChunk,
  ) async {
    final ids = staleIds.toList();
    const chunkSize = 400;
    for (var i = 0; i < ids.length; i += chunkSize) {
      final end = (i + chunkSize < ids.length) ? i + chunkSize : ids.length;
      await deleteChunk(ids.sublist(i, end));
    }
  }

  Future<void> _recordSyncMeta(String tableKey) async {
    await db.into(db.syncMeta).insertOnConflictUpdate(
          SyncMetaCompanion.insert(
            tableKey: tableKey,
            lastSyncedAt: DateTime.now().toUtc(),
          ),
        );
  }

  /// سحب كامل حركات المخزون بالتصفّح (Pagination) مع تنظيف السجلات المزامَنة المحذوفة من السيرفر
  /// وحماية كاملة للسجلات المحلية المعلّقة (`pending` / `failed` / `needs_review` / `blocked`).
  Future<void> _pullMovements() async {
    final baseQuery = <String, dynamic>{
      'ownership': 'eq.owned',
    };
    if (_scopedWarehouseId != null) {
      baseQuery['warehouse_id'] = 'eq.$_scopedWarehouseId';
    }
    final list = await _fetchAllPages(
      'movements',
      select:
          'id,qr_code,kind,ownership,stock_class,weight,item_count,material,material_spec,party_name,driver_name,vehicle_number,notes,warehouse_id,return_of,return_reason,transfer_id,invoice_number,rolling_job_id,source_movement_id,created_by,created_by_name,image_url,verified,verified_at,verified_by_name,created_at',
      baseQuery: baseQuery,
      order: 'created_at.desc,id.desc',
    );

    final serverIds = list.map((m) => m['id'].toString()).toSet();

    await db.transaction(() async {
      final existingRows = await db.select(db.movements).get();
      final localPhotos = <String, String>{};
      final staleSyncedIds = <String>[];
      for (final row in existingRows) {
        if ((row.localImagePath ?? '').isNotEmpty) {
          localPhotos[row.id] = row.localImagePath!;
        }
        if (row.syncStatus == 'synced' && !serverIds.contains(row.id)) {
          staleSyncedIds.add(row.id);
        }
      }

      await _deleteByIdChunks(staleSyncedIds, (chunk) async {
        await (db.delete(db.movements)..where((t) => t.id.isIn(chunk) & t.syncStatus.equals('synced'))).go();
      });

      await db.batch((b) {
        for (final m in list) {
          final id = m['id'].toString();
          final ts = DateTime.tryParse(m['created_at']?.toString() ?? '') ?? DateTime.now().toUtc();
          final verifiedAt = DateTime.tryParse(m['verified_at']?.toString() ?? '');
          b.insert(
            db.movements,
            MovementsCompanion.insert(
              id: id,
              qrCode: Value(m['qr_code']?.toString()),
              kind: m['kind'].toString(),
              ownership: Value(m['ownership']?.toString() ?? 'owned'),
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
              localImagePath: Value(localPhotos[id]),
              verified: Value(m['verified'] == true),
              verifiedAt: Value(verifiedAt),
              verifiedByName: Value(m['verified_by_name']?.toString()),
              syncStatus: const Value('synced'),
              createdAt: Value(ts),
              updatedAt: Value(ts),
            ),
            mode: InsertMode.insertOrReplace,
          );
        }
      });

      await _recordSyncMeta('movements');
    });
  }

  /// سحب الفواتير مع جميع بنودها (`invoice_items`) بالتصفّح الكامل وتنظيف السجلات المحذوفة.
  Future<void> _pullInvoices() async {
    final baseQuery = <String, dynamic>{};
    if (_scopedWarehouseId != null) {
      baseQuery['warehouse_id'] = 'eq.$_scopedWarehouseId';
    }
    final list = await _fetchAllPages(
      'invoices',
      select:
          'id,invoice_number,customer_name,driver_name,vehicle_number,notes,created_by_name,total,priced,priced_total,priced_by_name,priced_at,verified,verified_at,verified_by_name,warehouse_id,created_at,invoice_items(id,material,material_spec,weight,quantity,unit_price,line_total)',
      baseQuery: baseQuery,
      order: 'created_at.desc,id.desc',
    );

    final serverIds = list.map((i) => i['id'].toString()).toSet();

    await db.transaction(() async {
      final existing = await db.select(db.invoices).get();
      final staleIds = existing
          .where((row) => row.syncStatus == 'synced' && !serverIds.contains(row.id))
          .map((row) => row.id)
          .toList();

      await _deleteByIdChunks(staleIds, (chunk) async {
        await (db.delete(db.invoiceItems)..where((t) => t.invoiceId.isIn(chunk))).go();
        await (db.delete(db.invoices)..where((t) => t.id.isIn(chunk) & t.syncStatus.equals('synced'))).go();
      });

      await db.batch((b) {
        for (final i in list) {
          final invId = i['id'].toString();
          final ts = DateTime.tryParse(i['created_at']?.toString() ?? '') ?? DateTime.now().toUtc();
          final pricedAt = DateTime.tryParse(i['priced_at']?.toString() ?? '');
          final verifiedAt = DateTime.tryParse(i['verified_at']?.toString() ?? '');
          b.insert(
            db.invoices,
            InvoicesCompanion.insert(
              id: invId,
              invoiceNumber: Value(i['invoice_number']?.toString()),
              customerName: i['customer_name']?.toString() ?? '',
              driverName: Value(i['driver_name']?.toString()),
              vehicleNumber: Value(i['vehicle_number']?.toString()),
              notes: Value(i['notes']?.toString()),
              createdByName: Value(i['created_by_name']?.toString()),
              total: Value((i['total'] as num?)?.toDouble() ?? 0),
              priced: Value(i['priced'] == true),
              pricedTotal: Value((i['priced_total'] as num?)?.toDouble()),
              pricedByName: Value(i['priced_by_name']?.toString()),
              pricedAt: Value(pricedAt),
              verified: Value(i['verified'] == true),
              verifiedAt: Value(verifiedAt),
              verifiedByName: Value(i['verified_by_name']?.toString()),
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

      await _recordSyncMeta('invoices');
    });
  }

  /// سحب سجل الدرفلة والهالك (`rolling_jobs` + `rolling_sheets`) بالتصفّح الكامل.
  Future<void> _pullRollingJobs() async {
    final baseQuery = <String, dynamic>{};
    if (_scopedWarehouseId != null) {
      baseQuery['warehouse_id'] = 'eq.$_scopedWarehouseId';
    }
    final list = await _fetchAllPages(
      'rolling_jobs',
      select:
          'id,movement_id,qr_code,notes,created_at,created_by_name,warehouse_id,mode,consumed_weight,output_weight,remaining_weight,scrap_weight,scrap_notes,movement:movements!rolling_jobs_movement_id_fkey(material,material_spec,weight),sheets:rolling_sheets!rolling_sheets_job_id_fkey(id,sheet_count,length_cm,width_cm,thickness_mm,weight_kg,output_movement:movements!rolling_sheets_output_movement_id_fkey(qr_code))',
      baseQuery: baseQuery,
      order: 'created_at.desc,id.desc',
    );

    final serverIds = list.map((j) => j['id'].toString()).toSet();

    await db.transaction(() async {
      final pendingQueueIds = (await (db.select(db.syncQueue)
                ..where((t) =>
                    t.entityType.equals('rolling_job') &
                    t.status.isIn(['pending', 'syncing', 'failed', 'blocked', 'needs_review'])))
              .get())
          .map((q) => q.id)
          .toSet();

      final existing = await db.select(db.rollingJobs).get();
      final staleIds = existing
          .where((row) =>
              row.syncStatus == 'synced' && !pendingQueueIds.contains(row.id) && !serverIds.contains(row.id))
          .map((row) => row.id)
          .toList();

      await _deleteByIdChunks(staleIds, (chunk) async {
        await (db.delete(db.rollingJobs)..where((t) => t.id.isIn(chunk) & t.syncStatus.equals('synced'))).go();
      });

      await db.batch((b) {
        for (final j in list) {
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

      await _recordSyncMeta('rolling_jobs');
    });
  }

  /// سحب أمانات التفريد للعملاء (`customer_coil_orders`) بالتصفّح الكامل وتنظيف السجلات المحذوفة.
  Future<void> _pullCustomerCoils() async {
    final baseQuery = <String, dynamic>{};
    if (_scopedWarehouseId != null) {
      baseQuery['warehouse_id'] = 'eq.$_scopedWarehouseId';
    }
    final list = await _fetchAllPages(
      'customer_coil_orders',
      select:
          'id,code,warehouse_id,owner_name,phone,material,weight,thickness,width,status,notes,output_notes,sheets,scrap_weight,scrap_notes,recipient,created_by_name,flattened_at,delivered_at,verified_at,verified_by_name,created_at',
      baseQuery: baseQuery,
      order: 'created_at.desc,id.desc',
    );

    final serverIds = list.map((c) => c['id'].toString()).toSet();

    await db.transaction(() async {
      final existing = await db.select(db.customerCoilOrders).get();
      final staleIds = existing
          .where((row) => row.syncStatus == 'synced' && !serverIds.contains(row.id))
          .map((row) => row.id)
          .toList();

      await _deleteByIdChunks(staleIds, (chunk) async {
        await (db.delete(db.customerCoilOrders)..where((t) => t.id.isIn(chunk) & t.syncStatus.equals('synced'))).go();
      });

      await db.batch((b) {
        for (final c in list) {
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

      await _recordSyncMeta('customer_coil_orders');
    });
  }

  /// سحب أسعار شراء الواردات (`import_purchase_prices`) بالتصفّح الكامل.
  Future<void> _pullPurchasePrices() async {
    final list = await _fetchAllPages(
      'import_purchase_prices',
      select: 'movement_id,unit_price,total_cost,notes,priced_by_name,priced_at,verified',
      order: 'priced_at.desc,movement_id.desc',
    );
    final serverIds = list.map((p) => p['movement_id'].toString()).toSet();

    await db.transaction(() async {
      final existing = await db.select(db.importPurchasePrices).get();
      final staleIds = existing
          .where((row) => row.syncStatus == 'synced' && !serverIds.contains(row.id))
          .map((row) => row.id)
          .toList();

      await _deleteByIdChunks(staleIds, (chunk) async {
        await (db.delete(db.importPurchasePrices)..where((t) => t.id.isIn(chunk) & t.syncStatus.equals('synced'))).go();
      });

      await db.batch((b) {
        for (final p in list) {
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

      await _recordSyncMeta('import_purchase_prices');
    });
  }

  Future<void> _pullAttachmentBatches() async {
    final baseQuery = <String, dynamic>{};
    if (_scopedWarehouseId != null) {
      baseQuery['warehouse_id'] = 'eq.$_scopedWarehouseId';
    }
    final list = await _fetchAllPages(
      'import_attachment_batches',
      select:
          'id,batch_code,warehouse_id,movement_ids,total_weight,driver_name,vehicle_number,notes,images,reviewed,created_by_name,reviewed_by_name,created_at',
      baseQuery: baseQuery,
      order: 'created_at.desc,id.desc',
    );
    final serverIds = list.map((x) => x['id'].toString()).toSet();

    await db.transaction(() async {
      final existing = await db.select(db.importAttachmentBatches).get();
      final staleIds = existing
          .where((row) => row.syncStatus == 'synced' && !serverIds.contains(row.id))
          .map((row) => row.id)
          .toList();

      await _deleteByIdChunks(staleIds, (chunk) async {
        await (db.delete(db.importAttachmentBatches)..where((t) => t.id.isIn(chunk) & t.syncStatus.equals('synced'))).go();
      });

      await db.batch((b) {
        for (final x in list) {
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

      await _recordSyncMeta('import_attachment_batches');
    });
  }

  Future<void> _pullTransfers() async {
    final baseQuery = <String, dynamic>{};
    if (_scopedWarehouseId != null) {
      baseQuery['or'] = '(source_warehouse_id.eq.$_scopedWarehouseId,destination_warehouse_id.eq.$_scopedWarehouseId)';
    }
    final list = await _fetchAllPages(
      'warehouse_transfers',
      select:
          'id,transfer_code,source_warehouse_id,destination_warehouse_id,status,items,total_weight,driver_name,vehicle_number,notes,created_at',
      baseQuery: baseQuery,
      order: 'created_at.desc,id.desc',
    );
    final serverIds = list.map((t) => t['id'].toString()).toSet();

    await db.transaction(() async {
      final existing = await db.select(db.warehouseTransfers).get();
      final staleIds = existing
          .where((row) => row.syncStatus == 'synced' && !serverIds.contains(row.id))
          .map((row) => row.id)
          .toList();

      await _deleteByIdChunks(staleIds, (chunk) async {
        await (db.delete(db.warehouseTransfers)..where((t) => t.id.isIn(chunk) & t.syncStatus.equals('synced'))).go();
      });

      await db.batch((b) {
        for (final t in list) {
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

      await _recordSyncMeta('warehouse_transfers');
    });
  }

  Future<void> _pullMaterials() async {
    final list = await _fetchAllPages('materials', select: 'id,name,created_at', order: 'id.asc');
    await db.batch((b) {
      for (final m in list) {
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
    await _recordSyncMeta('materials');
  }

  Future<void> _pullMaterialSpecs() async {
    final list = await _fetchAllPages('material_specs', select: 'id,material_id,name,created_at', order: 'id.asc');
    await db.batch((b) {
      for (final s in list) {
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
    await _recordSyncMeta('material_specs');
  }

  Future<void> _pullDirectory() async {
    final list = await _fetchAllPages(
      'directory_entries',
      select: 'id,kind,name,phone,notes,created_at',
      order: 'id.asc',
    );
    await db.batch((b) {
      for (final d in list) {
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
    await _recordSyncMeta('directory_entries');
  }

  Future<void> _pullWarehouses() async {
    final list = await _fetchAllPages(
      'warehouses',
      select: 'id,name,services,invoice_address,invoice_phones,invoice_footer_note,active',
      order: 'id.asc',
    );
    await db.batch((b) {
      for (final w in list) {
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
    await _recordSyncMeta('warehouses');
  }

  Future<void> dispose() async {
    _periodicTimer?.cancel();
    await _sub?.cancel();
  }
}
