import 'dart:async';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masto_steel_app/core/network/dio_client.dart';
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
}
