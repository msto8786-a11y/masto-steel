import 'dart:async';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masto_steel_app/core/network/dio_client.dart';
import 'package:masto_steel_app/core/notifications/masto_notification_service.dart';
import 'package:masto_steel_app/core/sync/connectivity_service.dart';
import 'package:masto_steel_app/data/local/app_database.dart';
import 'package:masto_steel_app/data/repositories/masto_repositories.dart';
import 'package:masto_steel_app/data/sync/sync_engine.dart';
import 'package:masto_steel_app/data/sync/sync_queue_guard.dart';

class _TestConnectivity implements ConnectivityService {
  final _ctrl = StreamController<NetworkSyncState>.broadcast();

  @override
  bool get isOnline => true;

  @override
  Stream<NetworkSyncState> get stateStream => _ctrl.stream;

  @override
  void setSyncing(bool syncing) {
    _ctrl.add(syncing ? NetworkSyncState.syncing : NetworkSyncState.online);
  }

  @override
  Future<void> dispose() async {
    await _ctrl.close();
  }
}

void main() {
  late AppDatabase db;
  late DioClient dio;
  late _TestConnectivity conn;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dio = DioClient(storage: const FlutterSecureStorage());
    conn = _TestConnectivity();
  });

  tearDown(() async {
    conn.dispose();
    await db.close();
  });

  test('Pre-enqueue validation rejects insufficient export stock and unavailable customer coil', () async {
    final engine = SyncEngine(db: db, dio: dio, connectivity: conn, enableAutoTimer: false);
    final repo = MovementRepository(db, engine);

    // رصيد متوفر: 100 كغ لوح حديد
    await db.into(db.movements).insert(
          MovementsCompanion.insert(
            id: 'imp-1',
            kind: 'import',
            stockClass: const Value('sheets'),
            weight: 100,
            material: 'لوح حديد',
            materialSpec: const Value('3×125×250'),
            warehouseId: const Value('w1'),
            syncStatus: const Value('synced'),
          ),
        );

    // 1) محاولة تصدير 250 كغ (> 100 كغ) -> تُرفض مسبقاً قبل الإدراج
    await expectLater(
      repo.recordMovement(
        kind: 'export',
        weight: 250,
        material: 'لوح حديد',
        materialSpec: '3×125×250',
        stockClass: 'sheets',
        partyName: 'عميل',
        driverName: 'سائق',
        vehicleNumber: '111',
        warehouseId: 'w1',
        createdBy: 'u1',
        createdByName: 'أمين',
      ),
      throwsA(
        isA<SyncValidationException>().having(
          (e) => e.message,
          'message',
          contains('الوزن أكبر من الرصيد الحالي'),
        ),
      ),
    );
    expect(await db.select(db.syncQueue).get(), isEmpty);

    // 2) محاولة customer_coil_action لأمانة غير موجودة -> تُرفض مسبقاً
    await expectLater(
      engine.enqueue(
        entityType: 'customer_coil_action',
        operation: 'rpc',
        rpcName: 'customer_coil_action',
        payload: {
          '_action': 'flatten',
          '_data': {'id': 'missing-coil-id', 'sheets': []},
        },
      ),
      throwsA(
        isA<SyncValidationException>().having(
          (e) => e.message,
          'message',
          contains('الأمانة غير متاحة'),
        ),
      ),
    );
    expect(await db.select(db.syncQueue).get(), isEmpty);
  });

  test('Blocks dependent operations on pending/failed item, catches pre-push invalid stock & coil without raising retryCount, and cleans up cleanly', () async {
    final pushedIds = <String>[];
    final engine = SyncEngine(
      db: db,
      dio: dio,
      connectivity: conn,
      enableAutoTimer: false,
      pushOverride: (item, payload) async {
        pushedIds.add(item.id);
        if (item.id == 'op-1-pending-imp') {
          throw Exception('انقطاع مؤقت بالشبكة');
        }
        return {'ok': true};
      },
      pullOverride: () async {},
    );

    final t1 = DateTime.utc(2026, 12, 30, 8, 0, 0);
    final t2 = DateTime.utc(2026, 12, 30, 8, 1, 0);
    final t3 = DateTime.utc(2026, 12, 30, 8, 2, 0);
    final t4 = DateTime.utc(2026, 12, 30, 8, 3, 0);

    // أمانة مسلّمة مسبقاً (غير متاحة للتفريد)
    await db.into(db.customerCoilOrders).insert(
          CustomerCoilOrdersCompanion.insert(
            id: 'coil-delivered',
            warehouseId: 'w1',
            ownerName: 'عميل قديم',
            weight: 500,
            thickness: 2,
            width: 125,
            status: const Value('delivered'),
            syncStatus: const Value('synced'),
          ),
        );

    // مخزون متوفر لنطاق مختلف: 50 كغ فقط
    await db.into(db.movements).insert(
          MovementsCompanion.insert(
            id: 'stock-b',
            kind: 'import',
            stockClass: const Value('sheets'),
            weight: 50,
            material: 'لوح حديد',
            materialSpec: const Value('2×100×200'),
            warehouseId: const Value('w1'),
            syncStatus: const Value('synced'),
          ),
        );

    // 1) عملية معلّقة (وارد رول سيفشل شبكياً) + عملية تابعة على نفس الصنف (صادر)
    await db.into(db.movements).insert(
          MovementsCompanion.insert(
            id: 'op-1-pending-imp',
            kind: 'import',
            stockClass: const Value('standard'),
            weight: 300,
            material: 'رول حديد',
            materialSpec: const Value('3×125'),
            warehouseId: const Value('w1'),
            syncStatus: const Value('pending'),
          ),
        );
    await engine.enqueue(
      id: 'op-1-pending-imp',
      entityType: 'movements',
      operation: 'insert',
      createdAt: t1,
      validateBeforeEnqueue: false,
      payload: {
        'id': 'op-1-pending-imp',
        'kind': 'import',
        'stock_class': 'standard',
        'weight': 300,
        'material': 'رول حديد',
        'material_spec': '3×125',
        'warehouse_id': 'w1',
      },
    );

    // عملية تابعة (صادر من نفس رول op-1)
    await engine.enqueue(
      id: 'op-2-dependent-exp',
      entityType: 'movements',
      operation: 'insert',
      createdAt: t2,
      validateBeforeEnqueue: false,
      payload: {
        'id': 'op-2-dependent-exp',
        'kind': 'export',
        'stock_class': 'standard',
        'weight': 100,
        'material': 'رول حديد',
        'material_spec': '3×125',
        'warehouse_id': 'w1',
      },
    );

    // 2) حركة movements برصيد غير كافٍ (200 كغ بينما المتوفر 50 كغ)
    await db.into(db.movements).insert(
          MovementsCompanion.insert(
            id: 'op-3-insufficient-exp',
            kind: 'export',
            stockClass: const Value('sheets'),
            weight: 200,
            material: 'لوح حديد',
            materialSpec: const Value('2×100×200'),
            warehouseId: const Value('w1'),
            syncStatus: const Value('pending'),
          ),
        );
    await engine.enqueue(
      id: 'op-3-insufficient-exp',
      entityType: 'movements',
      operation: 'insert',
      createdAt: t3,
      validateBeforeEnqueue: false,
      payload: {
        'id': 'op-3-insufficient-exp',
        'kind': 'export',
        'stock_class': 'sheets',
        'weight': 200,
        'material': 'لوح حديد',
        'material_spec': '2×100×200',
        'warehouse_id': 'w1',
      },
    );

    // 3) customer_coil_action لأمانة غير متاحة (delivered)
    await engine.enqueue(
      id: 'op-4-unavailable-coil',
      entityType: 'customer_coil_action',
      operation: 'rpc',
      rpcName: 'customer_coil_action',
      createdAt: t4,
      validateBeforeEnqueue: false,
      payload: {
        '_action': 'flatten',
        '_data': {'id': 'coil-delivered', 'sheets': []},
      },
    );

    // التشغيل الأول
    await engine.processQueueOnce();

    // التحقق أن op-1 فقط أُرسلت للسيرفر؛ أما التابعة والعمليتان غير الصالحتين لم تُرسل أصلاً!
    expect(pushedIds, ['op-1-pending-imp']);

    final q1 = await (db.select(db.syncQueue)..where((t) => t.id.equals('op-1-pending-imp'))).getSingle();
    final q2 = await (db.select(db.syncQueue)..where((t) => t.id.equals('op-2-dependent-exp'))).getSingle();
    final q3 = await (db.select(db.syncQueue)..where((t) => t.id.equals('op-3-insufficient-exp'))).getSingle();
    final q4 = await (db.select(db.syncQueue)..where((t) => t.id.equals('op-4-unavailable-coil'))).getSingle();

    expect(q1.status, 'failed');
    expect(q1.retryCount, 1);

    // التابعة أُجّلت بدون رفع عدّاد الفشل
    expect(q2.status, 'blocked');
    expect(q2.retryCount, 0);
    expect(q2.lastError, contains('مؤجّل'));

    // الصادر برصيد غير كافٍ أُوقف بـ needs_review بدون رفع retryCount وبرسالة واضحة
    expect(q3.status, 'needs_review');
    expect(q3.retryCount, 0);
    expect(q3.lastError, contains('الوزن أكبر من الرصيد الحالي'));

    // إجراء الأمانة غير المتاحة أُوقف بـ needs_review بدون رفع retryCount وبرسالة واضحة
    expect(q4.status, 'needs_review');
    expect(q4.retryCount, 0);
    expect(q4.lastError, contains('الأمانة غير متاحة'));

    // التشغيل الثاني (محاكاة التايمر الدوري): لا يُعيد إرسال op-3 ولا op-4 ولا op-2!
    pushedIds.clear();
    await engine.processQueueOnce();
    expect(pushedIds, ['op-1-pending-imp']); // فقط الخطأ الشبكي القابل للإعادة

    // إلغاء العمليتين غير الصالحتين ينظّف الصف المحلي أيضاً
    await engine.cancelQueueItem('op-3-insufficient-exp');
    await engine.cancelQueueItem('op-4-unavailable-coil');
    expect(
      await (db.select(db.movements)..where((t) => t.id.equals('op-3-insufficient-exp'))).getSingleOrNull(),
      isNull,
    );
  });

  test('Chronological execution, UUID remap for customer_coil -> action, and refresh-before-retry leaves zero stuck errors', () async {
    final events = <String>[];
    bool serverHasExtraStock = false;

    final engine = SyncEngine(
      db: db,
      dio: dio,
      connectivity: conn,
      enableAutoTimer: false,
      pullOverride: () async {
        events.add('pull');
        if (serverHasExtraStock) {
          await db.into(db.movements).insertOnConflictUpdate(
                MovementsCompanion.insert(
                  id: 'srv-imp-topup',
                  kind: 'import',
                  stockClass: const Value('sheets'),
                  weight: 500,
                  material: 'لوح حديد',
                  materialSpec: const Value('4×125×250'),
                  warehouseId: const Value('w1'),
                  syncStatus: const Value('synced'),
                ),
              );
        }
      },
      pushOverride: (item, payload) async {
        events.add('push:${item.id}');
        if (item.entityType == 'customer_coil') {
          // السيرفر يعيد UUID حقيقياً جديداً
          await db.into(db.customerCoilOrders).insertOnConflictUpdate(
                CustomerCoilOrdersCompanion.insert(
                  id: 'srv-coil-99',
                  warehouseId: 'w1',
                  ownerName: 'أحمد',
                  weight: 800,
                  thickness: 3,
                  width: 125,
                  status: const Value('received'),
                  syncStatus: const Value('synced'),
                ),
              );
          return {'id': 'srv-coil-99'};
        }
        if (item.entityType == 'customer_coil_action') {
          final data = payload['_data'] as Map;
          expect(data['id'], 'srv-coil-99'); // تأكيد ربط UUID السيرفر تلقائياً
        }
        return {'ok': true};
      },
    );

    // إدراج أمانة محلية + إجراء تفريد تابع لها + صادر بانتظار تحديث الرصيد من السيرفر
    final t1 = DateTime.utc(2026, 12, 30, 9, 0, 0);
    final t2 = DateTime.utc(2026, 12, 30, 9, 1, 0);
    final t3 = DateTime.utc(2026, 12, 30, 9, 2, 0);

    await db.into(db.customerCoilOrders).insert(
          CustomerCoilOrdersCompanion.insert(
            id: 'local-coil-1',
            warehouseId: 'w1',
            ownerName: 'أحمد',
            weight: 800,
            thickness: 3,
            width: 125,
            status: const Value('received'),
            syncStatus: const Value('pending'),
          ),
        );

    // ندخلها بترتيب معكوس لاختبار الفرز الزمني الحقيقي (createdAt ASC)
    await engine.enqueue(
      id: 'op-export-needs-topup',
      entityType: 'movements',
      operation: 'insert',
      createdAt: t3,
      validateBeforeEnqueue: false,
      payload: {
        'id': 'op-export-needs-topup',
        'kind': 'export',
        'stock_class': 'sheets',
        'weight': 300,
        'material': 'لوح حديد',
        'material_spec': '4×125×250',
        'warehouse_id': 'w1',
      },
    );
    await engine.enqueue(
      id: 'op-coil-flatten',
      entityType: 'customer_coil_action',
      operation: 'rpc',
      rpcName: 'customer_coil_action',
      createdAt: t2,
      validateBeforeEnqueue: false,
      payload: {
        '_action': 'flatten',
        '_data': {'id': 'local-coil-1', 'sheets': []},
      },
    );
    await engine.enqueue(
      id: 'local-coil-1',
      entityType: 'customer_coil',
      operation: 'rpc',
      rpcName: 'customer_coil_action',
      createdAt: t1,
      validateBeforeEnqueue: false,
      payload: {
        '_action': 'receive',
        '_data': {'warehouse_id': 'w1', 'owner_name': 'أحمد', 'weight': 800},
      },
    );

    // التشغيل الأول: receive ينجح ويعيد ربط UUID -> flatten ينجح -> export يتوقف بـ needs_review لعدم توفر الرصيد بعد
    await engine.processQueueOnce();
    expect(events, ['push:local-coil-1', 'push:op-coil-flatten']);
    final expRow = await (db.select(db.syncQueue)..where((t) => t.id.equals('op-export-needs-topup'))).getSingle();
    expect(expRow.status, 'needs_review');

    // الآن يتوفر الرصيد على السيرفر ونضغط «إعادة محاولة»: يجب أن يسحب من السيرفر أولاً ثم يرسل الصادر بنجاح!
    events.clear();
    serverHasExtraStock = true;
    await engine.retryFailed();

    expect(events.first, 'pull'); // التحديث من السيرفر أولاً!
    expect(events, contains('push:op-export-needs-topup'));

    // التأكد من عدم بقاء أي أخطاء أو عمليات عالقة في الطابور
    final remainingErrors = await (db.select(db.syncQueue)
          ..where((t) => t.status.isNotValue('synced')))
        .get();
    expect(remainingErrors, isEmpty);
  });

  test('Paginated pull fetches all pages, deletes stale synced rows, preserves pending/failed rows and localImagePath, and updates sync_meta', () async {
    // 5 حركات على السيرفر سيتم سحبها على 3 صفحات (pageSize = 2: صفان + صفان + صف واحد)
    final serverRows = List.generate(
      5,
      (i) => <String, dynamic>{
        'id': 'srv-${i + 1}',
        'qr_code': 'R-${100 + i}',
        'kind': 'import',
        'ownership': 'owned',
        'stock_class': 'standard',
        'weight': 1000.0 + i * 100,
        'item_count': 1,
        'material': 'رول',
        'material_spec': 'زيات · 2×1250',
        'party_name': 'مورد ${i + 1}',
        'warehouse_id': 'w1',
        'verified': i == 0,
        'verified_at': i == 0 ? '2026-12-30T10:00:00Z' : null,
        'verified_by_name': i == 0 ? 'المحاسب' : null,
        'created_at': '2026-12-30T08:0${5 - i}:00Z',
      },
    );

    // حركات محلية مسبقة:
    // 1) srv-1 موجودة مسبقاً ولها صورة محلية localImagePath يجب الحفاظ عليها
    // 2) stale-synced-1 مزامَنة لكنها حُذفت من السيرفر -> يجب حذفها محلياً
    // 3) local-pending-1 معلّقة محلياً (لم تُرفع بعد) -> يجب حمايتها وعدم حذفها
    // 4) local-failed-1 فاشلة محلياً -> يجب حمايتها وعدم حذفها
    await db.batch((b) {
      b.insertAll(db.movements, [
        MovementsCompanion.insert(
          id: 'srv-1',
          kind: 'import',
          weight: 1000,
          material: 'رول',
          warehouseId: const Value('w1'),
          localImagePath: const Value('/tmp/local_photo_1.jpg'),
          syncStatus: const Value('synced'),
        ),
        MovementsCompanion.insert(
          id: 'stale-synced-1',
          kind: 'import',
          weight: 500,
          material: 'رول',
          warehouseId: const Value('w1'),
          syncStatus: const Value('synced'),
        ),
        MovementsCompanion.insert(
          id: 'local-pending-1',
          kind: 'export',
          weight: 200,
          material: 'رول',
          warehouseId: const Value('w1'),
          syncStatus: const Value('pending'),
        ),
        MovementsCompanion.insert(
          id: 'local-failed-1',
          kind: 'export',
          weight: 150,
          material: 'رول',
          warehouseId: const Value('w1'),
          syncStatus: const Value('failed'),
        ),
      ]);
    });

    final requestedOffsets = <int>[];
    final engine = SyncEngine(
      db: db,
      dio: dio,
      connectivity: conn,
      enableAutoTimer: false,
      pageSize: 2,
      fetchTableOverride: (table, select, query) async {
        expect(table, 'movements');
        expect(query['ownership'], 'eq.owned');
        expect(query['warehouse_id'], 'eq.w1');
        final offset = int.parse(query['offset'].toString());
        final limit = int.parse(query['limit'].toString());
        requestedOffsets.add(offset);
        if (offset >= serverRows.length) return const [];
        final end = (offset + limit < serverRows.length) ? offset + limit : serverRows.length;
        return serverRows.sublist(offset, end);
      },
    );
    engine.setScopedWarehouse('w1');

    await engine.pullMovementsForTesting();

    // التحقق من سحب جميع الصفحات الثلاث (0, 2, 4)
    expect(requestedOffsets, [0, 2, 4]);

    final localRows = await db.select(db.movements).get();
    final byId = {for (final r in localRows) r.id: r};

    // جميع الصفوف الـ 5 من السيرفر موجودة
    for (var i = 1; i <= 5; i++) {
      expect(byId.containsKey('srv-$i'), isTrue);
    }
    // حفظ أعمدة التدقيق والصورة المحلية
    expect(byId['srv-1']!.localImagePath, '/tmp/local_photo_1.jpg');
    expect(byId['srv-1']!.verified, isTrue);
    expect(byId['srv-1']!.verifiedByName, 'المحاسب');
    expect(byId['srv-1']!.verifiedAt, isNotNull);

    // حذف السجل المزامَن المتقادم فقط
    expect(byId.containsKey('stale-synced-1'), isFalse);

    // حماية السجلات المعلّقة والفاشلة محلياً
    expect(byId.containsKey('local-pending-1'), isTrue);
    expect(byId.containsKey('local-failed-1'), isTrue);

    // تسجيل وقت آخر مزامنة في sync_meta
    final meta = await (db.select(db.syncMeta)..where((t) => t.tableKey.equals('movements'))).getSingleOrNull();
    expect(meta, isNotNull);
  });

  test('Paginated pull aborts without deleting any local synced rows if a subsequent page fails', () async {
    await db.into(db.movements).insert(
          MovementsCompanion.insert(
            id: 'keep-me-synced',
            kind: 'import',
            weight: 2500,
            material: 'لوح',
            warehouseId: const Value('w1'),
            syncStatus: const Value('synced'),
          ),
        );

    final engine = SyncEngine(
      db: db,
      dio: dio,
      connectivity: conn,
      enableAutoTimer: false,
      pageSize: 2,
      fetchTableOverride: (table, select, query) async {
        final offset = int.parse(query['offset'].toString());
        if (offset == 0) {
          return [
            {
              'id': 'page1-a',
              'kind': 'import',
              'ownership': 'owned',
              'weight': 100,
              'material': 'لوح',
              'warehouse_id': 'w1',
              'created_at': '2026-12-30T08:00:00Z',
            },
            {
              'id': 'page1-b',
              'kind': 'import',
              'ownership': 'owned',
              'weight': 100,
              'material': 'لوح',
              'warehouse_id': 'w1',
              'created_at': '2026-12-30T07:00:00Z',
            },
          ];
        }
        throw Exception('انقطاع الشبكة في الصفحة الثانية');
      },
    );

    await expectLater(engine.pullMovementsForTesting(), throwsException);

    // يجب بقاء السجل المحلي المزامَن سليماً دون مسح جزئي
    final kept = await (db.select(db.movements)..where((t) => t.id.equals('keep-me-synced'))).getSingleOrNull();
    expect(kept, isNotNull);
    expect(kept!.weight, 2500);
  });

  test('MastoRoleAlertWatcher sends phone notifications for Manager (unpriced invoices & purchases) and Accountant (movements, priced invoices, batches, purchases, coils)', () async {
    final fired = <(String, String)>[];
    final notif = MastoNotificationService(onNotifyOverride: (t, b) => fired.add((t, b)));
    final watcher = MastoRoleAlertWatcher(db: db, notifications: notif);

    // فاتورة قديمة موجودة قبل بدء المراقبة -> لا يجب أن ترسل إشعاراً قديماً
    await db.into(db.invoices).insert(
          InvoicesCompanion.insert(
            id: 'old-inv-1',
            invoiceNumber: const Value('INV-100'),
            customerName: 'عميل قديم',
            total: const Value(500),
            priced: const Value(false),
            warehouseId: const Value('w1'),
          ),
        );

    await watcher.start(role: 'manager', warehouseId: 'w1');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(fired, isEmpty);

    // وصول فاتورة جديدة غير مسعّرة -> يرسل إشعاراً لهاتف المدير
    await db.into(db.invoices).insert(
          InvoicesCompanion.insert(
            id: 'new-inv-2',
            invoiceNumber: const Value('INV-101'),
            customerName: 'شركة النور',
            total: const Value(1200),
            priced: const Value(false),
            warehouseId: const Value('w1'),
          ),
        );
    // وصول وارد جديد بانتظار تسعير البضاعة -> يرسل إشعاراً لهاتف المدير
    await db.into(db.movements).insert(
          MovementsCompanion.insert(
            id: 'new-imp-1',
            kind: 'import',
            weight: 3000,
            material: 'رول',
            materialSpec: const Value('2×1250'),
            partyName: const Value('مورد الحديد'),
            warehouseId: const Value('w1'),
          ),
        );
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(fired.any((e) => e.$1.contains('فاتورة جديدة بانتظار التسعير') && e.$2.contains('INV-101')), isTrue);
    expect(fired.any((e) => e.$1.contains('وارد جديد بانتظار تسعير البضاعة')), isTrue);

    // التبديل إلى دور المحاسب
    fired.clear();
    await watcher.start(role: 'accountant', warehouseId: 'w1');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(fired, isEmpty);

    // 1) حركة جديدة غير مؤكدة
    await db.into(db.movements).insert(
          MovementsCompanion.insert(
            id: 'acc-mov-1',
            kind: 'export',
            weight: 800,
            material: 'لوح',
            warehouseId: const Value('w1'),
            verified: const Value(false),
          ),
        );
    // 2) فاتورة مسعّرة جديدة للتأكيد
    await db.into(db.invoices).insert(
          InvoicesCompanion.insert(
            id: 'acc-inv-1',
            invoiceNumber: const Value('INV-102'),
            customerName: 'عميل المسعّر',
            total: const Value(800),
            priced: const Value(true),
            pricedTotal: const Value(650),
            verified: const Value(false),
            warehouseId: const Value('w1'),
          ),
        );
    // 3) دفعة مرفقات مركبة جديدة للمراجعة
    await db.into(db.importAttachmentBatches).insert(
          ImportAttachmentBatchesCompanion.insert(
            id: 'acc-batch-1',
            warehouseId: 'w1',
            movementIdsJson: '[]',
            vehicleNumber: const Value('9988'),
            totalWeight: const Value(4000),
            reviewed: const Value(false),
          ),
        );
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(fired.any((e) => e.$1.contains('حركة صادر جديدة للتدقيق')), isTrue);
    expect(fired.any((e) => e.$1.contains('فاتورة مسعّرة بانتظار التأكيد') && e.$2.contains('INV-102')), isTrue);
    expect(fired.any((e) => e.$1.contains('مرفقات جديدة للمراجعة') && e.$2.contains('9988')), isTrue);

    await watcher.stop();
  });
}
