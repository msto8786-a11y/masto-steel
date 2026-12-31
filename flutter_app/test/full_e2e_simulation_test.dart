import 'dart:async';
import 'dart:convert';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masto_steel_app/core/catalog/steel_catalog.dart';
import 'package:masto_steel_app/core/inventory/coil_stock.dart';
import 'package:masto_steel_app/core/inventory/inventory_math.dart';
import 'package:masto_steel_app/core/inventory/movement_log.dart';
import 'package:masto_steel_app/core/network/dio_client.dart';
import 'package:masto_steel_app/core/numbering/code_generator.dart';
import 'package:masto_steel_app/core/qr/spec_qr.dart';
import 'package:masto_steel_app/core/sync/connectivity_service.dart';
import 'package:masto_steel_app/data/local/app_database.dart' hide Material;
import 'package:masto_steel_app/data/repositories/masto_repositories.dart';
import 'package:masto_steel_app/data/sync/sync_engine.dart';
import 'package:masto_steel_app/data/sync/sync_queue_guard.dart';
import 'package:masto_steel_app/features/accountant/accountant_screen.dart';
import 'package:masto_steel_app/features/admin/admin_screen.dart';
import 'package:masto_steel_app/features/keeper/customer_coils_screen.dart';
import 'package:masto_steel_app/features/keeper/keeper_dashboard_screen.dart';
import 'package:masto_steel_app/features/keeper/ledger_screen.dart';
import 'package:masto_steel_app/features/keeper/movement_form_screen.dart';
import 'package:masto_steel_app/features/keeper/qr_screen.dart';
import 'package:masto_steel_app/features/keeper/services_and_inventory_screens.dart';
import 'package:masto_steel_app/features/manager/manager_screen.dart';

class _SimConnectivity implements ConnectivityService {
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

Widget _wrapRtl(Widget child) {
  return ProviderScope(
    child: MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: child,
      ),
    ),
  );
}

void main() {
  late AppDatabase db;
  late _SimConnectivity conn;
  late SyncEngine sync;
  late MovementRepository movRepo;
  late DirectoryRepository dirRepo;
  late MaterialsRepository matRepo;
  late List<({String entity, Map<String, dynamic> payload})> pushedOps;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    conn = _SimConnectivity();
    pushedOps = [];
    sync = SyncEngine(
      db: db,
      dio: DioClient(),
      connectivity: conn,
      enableAutoTimer: false,
      pullOverride: () async {},
      pushOverride: (item, payload) async {
        pushedOps.add((entity: item.entityType, payload: Map<String, dynamic>.from(payload)));
        return {'ok': true};
      },
    );
    movRepo = MovementRepository(db, sync);
    dirRepo = DirectoryRepository(db, sync);
    matRepo = MaterialsRepository(db, sync);
  });

  tearDown(() async {
    sync.dispose();
    await conn.dispose();
    await db.close();
  });

  test('Full E2E Simulation: Imports, Exports, Coil Deduction, Rolling+Scrap, Returns, Numbering, Trust & Sync', () async {
    const wh = 'wh-damascus';
    const uid = 'keeper-1';
    const uname = 'أمين تجريبي';

    // =========================================================================
    // 1) واردات: 3 رولات (عرضين مختلفين) + لوح حديد + بروفيل — فحص الترقيم من 100
    // =========================================================================
    final coil1Id = await movRepo.recordMovement(
      kind: 'import',
      weight: 10000,
      material: 'رول حديد',
      materialSpec: '2×1250',
      stockClass: 'standard',
      partyName: 'مورد الشام',
      driverName: 'أحمد',
      vehicleNumber: '112233',
      warehouseId: wh,
      createdBy: uid,
      createdByName: uname,
    );
    final coil2Id = await movRepo.recordMovement(
      kind: 'import',
      weight: 8000,
      material: 'رول حديد',
      materialSpec: '3×1500',
      stockClass: 'standard',
      partyName: 'مورد حلب',
      driverName: 'خالد',
      vehicleNumber: '445566',
      warehouseId: wh,
      createdBy: uid,
      createdByName: uname,
    );
    final coil3Id = await movRepo.recordMovement(
      kind: 'import',
      weight: 6000,
      material: 'رول حديد',
      materialSpec: '2×1250',
      stockClass: 'standard',
      partyName: 'مورد الشام',
      driverName: 'أحمد',
      vehicleNumber: '112233',
      warehouseId: wh,
      createdBy: uid,
      createdByName: uname,
    );
    final sheetId = await movRepo.recordMovement(
      kind: 'import',
      weight: 3000,
      material: 'لوح حديد',
      materialSpec: '2×125×250',
      stockClass: 'sheets',
      partyName: 'مورد الألواح',
      driverName: 'سامي',
      vehicleNumber: '778899',
      warehouseId: wh,
      createdBy: uid,
      createdByName: uname,
    );
    final profileId = await movRepo.recordMovement(
      kind: 'import',
      weight: 1500,
      material: 'بروفيل',
      materialSpec: 'مربع 4×4 · 6م · 15كغ',
      stockClass: 'standard',
      partyName: 'مورد البروفيل',
      driverName: 'رامي',
      vehicleNumber: '990011',
      warehouseId: wh,
      createdBy: uid,
      createdByName: uname,
    );

    var allMoves = await db.select(db.movements).get();
    final byId = {for (final m in allMoves) m.id: m};
    expect(byId[coil1Id]!.qrCode, 'R-100');
    expect(byId[coil2Id]!.qrCode, 'R-101');
    expect(byId[coil3Id]!.qrCode, 'R-102');
    expect(byId[sheetId]!.qrCode, 'SH-100');
    expect(byId[profileId]!.qrCode, 'IN-100');

    // فحص المخزون الكلي بعد الواردات: 10000 + 8000 + 6000 + 3000 + 1500 = 28500
    var buckets = InventoryMath.groupInventory(allMoves, warehouseId: wh);
    expect(buckets.fold<double>(0, (s, b) => s + b.balance), closeTo(28500, 0.001));

    // فحص العروض المتوفرة للرولات والفلترة بالعرض
    var liveCoils = CoilStock.liveCoils(allMoves, allMoves, warehouseId: wh);
    expect(liveCoils.length, 3);
    expect(CoilStock.availableWidths(liveCoils), ['1250', '1500']);
    final width1250 = liveCoils.where((c) => CoilStock.widthMatches(c, '1250')).toList();
    expect(width1250.length, 2);
    expect(width1250.map((c) => c.movement.qrCode).toSet(), {'R-100', 'R-102'});

    // =========================================================================
    // 2) صادرات: صادر جزئي على R-100 ثم صادر كامل لبقيته + صادر ألواح + صادر بروفيل
    // =========================================================================
    final expCoilPartId = await movRepo.recordMovement(
      kind: 'export',
      weight: 4000,
      material: 'رول حديد',
      materialSpec: '2×1250',
      stockClass: 'standard',
      sourceMovementId: coil1Id,
      partyName: 'عميل 1',
      driverName: 'سائق 1',
      vehicleNumber: '1010',
      warehouseId: wh,
      createdBy: uid,
      createdByName: uname,
    );

    allMoves = await db.select(db.movements).get();
    expect(allMoves.firstWhere((m) => m.id == expCoilPartId).qrCode, 'OUT-100');
    expect(allMoves.firstWhere((m) => m.id == expCoilPartId).sourceMovementId, coil1Id);

    // التحقق الفوري من الخصم على الرولة R-100 وعلى المخزون الكلي!
    liveCoils = CoilStock.liveCoils(allMoves, allMoves, warehouseId: wh);
    final r100AfterPart = liveCoils.firstWhere((c) => c.movement.id == coil1Id);
    expect(r100AfterPart.remaining, closeTo(6000, 0.001));
    expect(r100AfterPart.consumed, closeTo(4000, 0.001));
    expect(r100AfterPart.isPartial, isTrue);

    buckets = InventoryMath.groupInventory(allMoves, warehouseId: wh);
    expect(buckets.fold<double>(0, (s, b) => s + b.balance), closeTo(24500, 0.001));
    final coil1250Bucket = buckets.firstWhere((b) => b.spec == '2×1250');
    expect(coil1250Bucket.balance, closeTo(12000, 0.001)); // 6000 (R-100) + 6000 (R-102)

    // يجب رفض أي صادر يتجاوز المتبقي على الرولة R-100 (المتبقي 6000 فقط)
    await expectLater(
      movRepo.recordMovement(
        kind: 'export',
        weight: 6500,
        material: 'رول حديد',
        materialSpec: '2×1250',
        stockClass: 'standard',
        sourceMovementId: coil1Id,
        partyName: 'عميل 1',
        driverName: 'سائق 1',
        vehicleNumber: '1010',
        warehouseId: wh,
        createdBy: uid,
        createdByName: uname,
      ),
      throwsA(isA<SyncValidationException>()),
    );

    // تصدير كامل المتبقي (6000 كغ) من R-100 -> يجب أن تختفي R-100 من الرولات الحيّة
    final expCoilRestId = await movRepo.recordMovement(
      kind: 'export',
      weight: 6000,
      material: 'رول حديد',
      materialSpec: '2×1250',
      stockClass: 'standard',
      sourceMovementId: coil1Id,
      partyName: 'عميل 2',
      driverName: 'سائق 2',
      vehicleNumber: '2020',
      warehouseId: wh,
      createdBy: uid,
      createdByName: uname,
    );
    allMoves = await db.select(db.movements).get();
    expect(allMoves.firstWhere((m) => m.id == expCoilRestId).qrCode, 'OUT-101');
    liveCoils = CoilStock.liveCoils(allMoves, allMoves, warehouseId: wh);
    expect(liveCoils.any((c) => c.movement.id == coil1Id), isFalse); // R-100 استُنفدت واختفت
    expect(liveCoils.map((c) => c.movement.qrCode).toSet(), {'R-101', 'R-102'});

    // صادر ألواح (1000 من 3000) + صادر بروفيل (500 من 1500)
    final expSheetId = await movRepo.recordMovement(
      kind: 'export',
      weight: 1000,
      material: 'لوح حديد',
      materialSpec: '2×125×250',
      stockClass: 'sheets',
      partyName: 'عميل 3',
      driverName: 'سائق 3',
      vehicleNumber: '3030',
      warehouseId: wh,
      createdBy: uid,
      createdByName: uname,
    );
    final expProfileId = await movRepo.recordMovement(
      kind: 'export',
      weight: 500,
      material: 'بروفيل',
      materialSpec: 'مربع 4×4 · 6م · 15كغ',
      stockClass: 'standard',
      partyName: 'عميل 4',
      driverName: 'سائق 4',
      vehicleNumber: '4040',
      warehouseId: wh,
      createdBy: uid,
      createdByName: uname,
    );

    allMoves = await db.select(db.movements).get();
    expect(allMoves.firstWhere((m) => m.id == expSheetId).qrCode, 'OUT-102');
    expect(allMoves.firstWhere((m) => m.id == expProfileId).qrCode, 'OUT-103');

    buckets = InventoryMath.groupInventory(allMoves, warehouseId: wh);
    expect(buckets.firstWhere((b) => b.material == 'لوح حديد').balance, closeTo(2000, 0.001));
    expect(buckets.firstWhere((b) => b.material == 'بروفيل').balance, closeTo(1000, 0.001));
    expect(buckets.fold<double>(0, (s, b) => s + b.balance), closeTo(17000, 0.001)); // 8000+6000+2000+1000

    // رفض صادر بروفيل أكبر من الرصيد (المتبقي 1000)
    await expectLater(
      movRepo.recordMovement(
        kind: 'export',
        weight: 1200,
        material: 'بروفيل',
        materialSpec: 'مربع 4×4 · 6م · 15كغ',
        stockClass: 'standard',
        partyName: 'عميل 4',
        driverName: 'سائق 4',
        vehicleNumber: '4040',
        warehouseId: wh,
        createdBy: uid,
        createdByName: uname,
      ),
      throwsA(isA<SyncValidationException>()),
    );

    // =========================================================================
    // 3) درفلة جزئية على R-101 (8000 كغ) -> 3050 ألواح + 150 هالك = 3200 مستهلك
    //    التأكد أن الهالك لا يدخل المخزون ولا سجل الواردات إطلاقاً!
    // =========================================================================
    final now = DateTime.now().toUtc();
    await db.into(db.rollingJobs).insert(
          RollingJobsCompanion.insert(
            id: 'job-1',
            movementId: Value(coil2Id),
            qrCode: const Value('R-101'),
            warehouseId: const Value(wh),
            mode: const Value('partial'),
            consumedWeight: const Value(3200),
            outputWeight: const Value(3050),
            remainingWeight: const Value(4800),
            scrapWeight: const Value(150),
            scrapNotes: const Value('قص أطراف'),
            material: const Value('رول حديد'),
            materialSpec: const Value('3×1500'),
            sourceWeight: const Value(8000),
            syncStatus: const Value('synced'),
            createdAt: Value(now),
          ),
        );
    // صفوف جدول movements التي يولّدها commit_rolling على السيرفر
    await db.into(db.movements).insert(
          MovementsCompanion.insert(
            id: 'roll-exp-1',
            qrCode: const Value('R-101'),
            kind: 'export',
            stockClass: const Value('standard'),
            weight: 3200,
            material: 'رول حديد',
            materialSpec: const Value('3×1500'),
            warehouseId: const Value(wh),
            rollingJobId: const Value('job-1'),
            sourceMovementId: Value(coil2Id),
            syncStatus: const Value('synced'),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    await db.into(db.movements).insert(
          MovementsCompanion.insert(
            id: 'roll-sheet-1',
            qrCode: const Value('SH-ROLL-1'),
            kind: 'import',
            stockClass: const Value('sheets'),
            weight: 3050,
            material: 'لوح حديد',
            materialSpec: const Value('3×150×300'),
            warehouseId: const Value(wh),
            rollingJobId: const Value('job-1'),
            syncStatus: const Value('synced'),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    await db.into(db.movements).insert(
          MovementsCompanion.insert(
            id: 'roll-scrap-1',
            qrCode: const Value('SCRAP-1'),
            kind: 'import',
            stockClass: const Value('scrap'),
            weight: 150,
            material: 'هالك درفلة',
            materialSpec: const Value('3×1500'),
            warehouseId: const Value(wh),
            rollingJobId: const Value('job-1'),
            syncStatus: const Value('synced'),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );

    allMoves = await db.select(db.movements).get();
    // الهالك والدرفلة مستبعدان تماماً من سجل الحركات التشغيلي!
    final ledgerRows = await movRepo.watchRecent(limit: 500, warehouseId: wh, operationalOnly: true).first;
    expect(ledgerRows.any((m) => m.id == 'roll-scrap-1'), isFalse);
    expect(ledgerRows.any((m) => m.id == 'roll-sheet-1'), isFalse);
    expect(ledgerRows.any((m) => m.id == 'roll-exp-1'), isFalse);
    expect(ledgerRows.every(isOperationalMovement), isTrue);

    // R-101 أصبح متبقيها 4800 كغ (مدرفلة جزئياً) والألواح الناتجة 3050 دخلت المخزون والهالك 150 لم يدخل!
    liveCoils = CoilStock.liveCoils(allMoves, allMoves, warehouseId: wh);
    final r101 = liveCoils.firstWhere((c) => c.movement.id == coil2Id);
    expect(r101.remaining, closeTo(4800, 0.001));
    expect(r101.isPartial, isTrue);

    buckets = InventoryMath.groupInventory(allMoves, warehouseId: wh);
    expect(buckets.any((b) => b.category == 'هالك'), isFalse);
    // إجمالي المخزون الآن: 17000 - 3200 + 3050 = 16850 (الهالك 150 خُصم ولم يُضف للمخزون!)
    expect(buckets.fold<double>(0, (s, b) => s + b.balance), closeTo(16850, 0.001));

    // =========================================================================
    // 4) مرتجع (RET-100) على صادر رول R-100 (1500 كغ) -> يعيد إحياء الرولة بـ 1500 كغ!
    // =========================================================================
    final retCode = CodeGenerator.nextCode(CodeGenerator.returnPrefix, allMoves.map((m) => m.qrCode));
    expect(retCode, 'RET-100');
    await db.into(db.movements).insert(
          MovementsCompanion.insert(
            id: 'ret-1',
            qrCode: Value(retCode),
            kind: 'import',
            stockClass: const Value('standard'),
            weight: 1500,
            material: 'رول حديد',
            materialSpec: const Value('2×1250'),
            partyName: const Value('عميل 2'),
            returnOf: Value(expCoilRestId),
            returnReason: const Value('فائض كمية'),
            warehouseId: const Value(wh),
            syncStatus: const Value('synced'),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );

    allMoves = await db.select(db.movements).get();
    liveCoils = CoilStock.liveCoils(allMoves, allMoves, warehouseId: wh);
    final r100Revived = liveCoils.firstWhere((c) => c.movement.id == coil1Id);
    expect(r100Revived.remaining, closeTo(1500, 0.001));
    buckets = InventoryMath.groupInventory(allMoves, warehouseId: wh);
    expect(buckets.fold<double>(0, (s, b) => s + b.balance), closeTo(18350, 0.001));

    // =========================================================================
    // 5) مذكرات الإخراج (INV-100+) وأمانات العملاء (TR-100+) وقائمة أصحاب الأمانات
    // =========================================================================
    final inv1 = CodeGenerator.nextCode(CodeGenerator.invoicePrefix, (await db.select(db.invoices).get()).map((i) => i.invoiceNumber));
    expect(inv1, 'INV-100');
    await db.into(db.invoices).insert(InvoicesCompanion.insert(id: 'inv-1', invoiceNumber: Value(inv1), customerName: 'عميل 1', warehouseId: const Value(wh)));
    final inv2 = CodeGenerator.nextCode(CodeGenerator.invoicePrefix, (await db.select(db.invoices).get()).map((i) => i.invoiceNumber));
    expect(inv2, 'INV-101');

    final addedOwner = await dirRepo.addEntry(kind: 'customer', name: 'شركة النور');
    expect(addedOwner, 'شركة النور');
    final dirCustomers = await dirRepo.watchByKind('customer').first;
    expect(dirCustomers.any((e) => e.name == 'شركة النور'), isTrue);

    final tr1 = CodeGenerator.nextCode(CodeGenerator.trustCoilPrefix, (await db.select(db.customerCoilOrders).get()).map((c) => c.code));
    expect(tr1, 'TR-100');
    await db.into(db.customerCoilOrders).insert(
          CustomerCoilOrdersCompanion.insert(
            id: 'tr-1',
            code: Value(tr1),
            warehouseId: wh,
            ownerName: addedOwner,
            weight: 5000,
            thickness: 2,
            width: 1250,
          ),
        );
    final tr2 = CodeGenerator.nextCode(CodeGenerator.trustCoilPrefix, (await db.select(db.customerCoilOrders).get()).map((c) => c.code));
    expect(tr2, 'TR-101');

    // أمانات العملاء لا تؤثر إطلاقاً على مخزون الشركة (يبقى 18350)
    buckets = InventoryMath.groupInventory(await db.select(db.movements).get(), warehouseId: wh);
    expect(buckets.fold<double>(0, (s, b) => s + b.balance), closeTo(18350, 0.001));

    // =========================================================================
    // 6) المزامنة الكاملة للطابور — التحقق من إرسال كل العمليات بدون أخطاء عالقة
    // =========================================================================
    await sync.syncNow(force: true);
    final remainingQueue = await db.select(db.syncQueue).get();
    final unsynced = remainingQueue.where((q) => q.status != 'synced').toList();
    expect(unsynced, isEmpty, reason: 'لا يجب بقاء أي أخطاء أو عمليات عالقة بعد المزامنة: $unsynced');

    // التحقق أن صادرات الرول أرسلت source_movement_id و qr_code للسيرفر!
    final coilExportPayload = pushedOps
        .firstWhere((op) => op.entity == 'movements' && op.payload['id'] == expCoilPartId)
        .payload;
    expect(coilExportPayload['qr_code'], 'OUT-100');
    expect(coilExportPayload['source_movement_id'], coil1Id);
    expect(coilExportPayload['weight'], 4000);
  });

  testWidgets('Widget E2E: Coil Export UI filters by width, auto-fills editable weight & deducts from InventoryScreen & LedgerScreen', (tester) async {
    const wh = 'wh-1';
    final now = DateTime.now().toUtc();

    // تجهيز بيانات: رول بعرض 1250 (متبقي 6000 من 10000) + رول بعرض 1500 (8000) + هالك (150) + عميل/سائق/مركبة
    await db.into(db.movements).insert(
          MovementsCompanion.insert(
            id: 'c-1250',
            qrCode: const Value('R-100'),
            kind: 'import',
            stockClass: const Value('standard'),
            weight: 10000,
            material: 'رول حديد',
            materialSpec: const Value('2×1250'),
            partyName: const Value('مورد 1'),
            warehouseId: const Value(wh),
            syncStatus: const Value('synced'),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    await db.into(db.movements).insert(
          MovementsCompanion.insert(
            id: 'c-1250-roll',
            qrCode: const Value('R-100'),
            kind: 'export',
            stockClass: const Value('standard'),
            weight: 4000,
            material: 'رول حديد',
            materialSpec: const Value('2×1250'),
            warehouseId: const Value(wh),
            rollingJobId: const Value('job-1'),
            sourceMovementId: const Value('c-1250'),
            syncStatus: const Value('synced'),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    await db.into(db.movements).insert(
          MovementsCompanion.insert(
            id: 'c-1500',
            qrCode: const Value('R-101'),
            kind: 'import',
            stockClass: const Value('standard'),
            weight: 8000,
            material: 'رول حديد',
            materialSpec: const Value('3×1500'),
            partyName: const Value('مورد 2'),
            warehouseId: const Value(wh),
            syncStatus: const Value('synced'),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    await db.into(db.movements).insert(
          MovementsCompanion.insert(
            id: 'scrap-row',
            qrCode: const Value('SCRAP-9'),
            kind: 'import',
            stockClass: const Value('scrap'),
            weight: 150,
            material: 'هالك درفلة',
            warehouseId: const Value(wh),
            rollingJobId: const Value('job-1'),
            syncStatus: const Value('synced'),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    await dirRepo.addEntry(kind: 'customer', name: 'عميل الواجهة');
    await dirRepo.addEntry(kind: 'driver', name: 'سائق الواجهة');
    await dirRepo.addEntry(kind: 'vehicle', name: 'سيارة 555');

    // 1) اختبار شاشة صادر الرول (MovementFormScreen) — حفظ فعلي من الواجهة!
    await tester.pumpWidget(
      _wrapRtl(
        MovementFormScreen(
          isImport: false,
          warehouseId: wh,
          userId: 'u-1',
          userName: 'أمين',
          database: db,
          movementRepo: movRepo,
          directoryRepo: dirRepo,
          materialsRepo: matRepo,
          requireWeightPhoto: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // اختيار نوع المادة: رول
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('رول').last);
    await tester.pumpAndSettle();

    // تظهر قائمة منسدلة لعرض الرول المتوفر (1250 و 1500)
    expect(find.text('عرض الرول (من المتوفر) *'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String>).at(1));
    await tester.pumpAndSettle();
    expect(find.text('عرض 1250'), findsOneWidget);
    expect(find.text('عرض 1500'), findsOneWidget);

    // اختيار العرض 1250 -> تظهر R-100 فقط (مدرفلة جزئياً بمتبقي 6,000 كغ) ولا تظهر R-101
    await tester.tap(find.text('عرض 1250').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('R-100'), findsOneWidget);
    expect(find.text('مدرفلة جزئياً'), findsOneWidget);
    expect(find.textContaining('R-101'), findsNothing);

    // اختيار الرولة R-100 -> يتعبّى الوزن تلقائياً 6000 ثم نعدّله إلى 2500!
    await tester.tap(find.textContaining('R-100'));
    await tester.pumpAndSettle();
    final weightField = find.widgetWithText(TextFormField, '6000');
    expect(weightField, findsOneWidget);
    await tester.enterText(weightField, '2500');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, '2500'), findsOneWidget);

    // اختيار العميل والسائق والمركبة ثم حفظ الصادر فعلياً من الواجهة!
    await tester.scrollUntilVisible(
      find.text('حفظ الصادر وخصم المخزون'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('العميل / الجهة المستلمة *'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('عميل الواجهة').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('اسم السائق *'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('سائق الواجهة').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('رقم المركبة / السيارة *'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('سيارة 555').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('حفظ الصادر وخصم المخزون'));
    await tester.pumpAndSettle();

    // التحقق أن الصادر حُفظ برمز OUT-100 ومرتبطاً بـ c-1250
    final savedExport = (await db.select(db.movements).get()).firstWhere((m) => m.qrCode == 'OUT-100');
    expect(savedExport.weight, 2500);
    expect(savedExport.sourceMovementId, 'c-1250');

    // 2) اختبار شاشة المخزون (InventoryScreen): خُصم 2500 كغ فوراً (14000 - 2500 = 11500، و R-100 = 3500)!
    await tester.pumpWidget(
      _wrapRtl(
        InventoryScreen(
          db: db,
          warehouseId: wh,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('هالك'), findsNothing);
    expect(find.textContaining('11,500 كغ'), findsWidgets);
    expect(find.textContaining('3,500 كغ'), findsWidgets);

    // 3) اختبار شاشة سجل الحركات (LedgerScreen): يظهر OUT-100 ولا يظهر الهالك أبداً!
    await tester.pumpWidget(
      _wrapRtl(
        LedgerScreen(
          warehouseId: wh,
          movementRepo: movRepo,
          attachmentRepo: AttachmentRepository(db, sync),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('هالك'), findsNothing);
    expect(find.textContaining('SCRAP-9'), findsNothing);
    expect(find.textContaining('OUT-100'), findsWidgets);

    // 4) اختبار شاشة تفريد الأمانات (CustomerCoilsScreen): قائمة منسدلة لصاحب الأمانة + زر الإضافة
    await tester.pumpWidget(
      _wrapRtl(
        CustomerCoilsScreen(
          db: db,
          syncEngine: sync,
          warehouseId: wh,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('استلام أمانة'));
    await tester.pumpAndSettle();
    expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
    expect(find.byTooltip('إضافة صاحب أمانة جديد'), findsOneWidget);
    expect(jsonEncode({'ok': true}), isNotEmpty);

    // تنظيف شجرة الواجهات ومؤقتات SnackBar/Drift قبل انتهاء الاختبار
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Spec QR: encodes Arabic non-coil specs as ASCII, shows weight-only total in QrScreen & prints from InventoryScreen', (tester) async {
    // 1) ترميز وفك ترميز QR للأصناف العربية (مجاري 16) بصيغة ASCII نقية
    const payload = SpecQrPayload(
      material: 'مجاري',
      spec: '16 · 12م · 220كغ',
      stockClass: 'standard',
    );
    final encoded = payload.encode();
    expect(encoded.startsWith('MSPEC:'), isTrue);
    expect(RegExp(r'^[A-Za-z0-9:_-]+$').hasMatch(encoded), isTrue);

    final parsed = SpecQrPayload.tryParse(encoded);
    expect(parsed, isNotNull);
    expect(parsed!.material, 'مجاري');
    expect(parsed.spec, '16 · 12م · 220كغ');
    expect(parsed.stockClass, 'standard');
    expect(parsed.bucketKey, InventoryMath.bucketKey('مجاري', '16 · 12م · 220كغ', 'standard'));

    // 2) إدخال مجاري 16 بالوزن الإجمالي (وارد 4400 كغ - صادر 600 كغ = 3800 كغ)
    const wh = 'wh-1';
    final now = DateTime.now().toUtc();
    await db.into(db.movements).insert(
          MovementsCompanion.insert(
            id: 'ch-in-1',
            qrCode: const Value('IN-100'),
            kind: 'import',
            stockClass: const Value('standard'),
            weight: 4400,
            material: 'مجاري',
            materialSpec: const Value('16 · 12م · 220كغ'),
            warehouseId: const Value(wh),
            syncStatus: const Value('synced'),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    await db.into(db.movements).insert(
          MovementsCompanion.insert(
            id: 'ch-out-1',
            qrCode: const Value('OUT-100'),
            kind: 'export',
            stockClass: const Value('standard'),
            weight: 600,
            material: 'مجاري',
            materialSpec: const Value('16 · 12م · 220كغ'),
            warehouseId: const Value(wh),
            syncStatus: const Value('synced'),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );

    // 3) شاشة إدارة QR تعرض تبويب «QR الأصناف (بالوزن)» وتُظهر مجاري 16 برصيد 3,800 كغ مع زر الطباعة
    await tester.pumpWidget(_wrapRtl(QrScreen(db: db)));
    await tester.pumpAndSettle();
    expect(find.text('QR الأصناف (بالوزن)'), findsOneWidget);
    expect(find.textContaining('3,800 كغ'), findsOneWidget);
    expect(find.byTooltip('طباعة / حفظ QR الصنف'), findsOneWidget);

    // 4) شاشة المخزون تعرض زر طباعة QR الصنف مباشرة على بطاقة المجاري
    await tester.pumpWidget(_wrapRtl(InventoryScreen(db: db, warehouseId: wh)));
    await tester.pumpAndSettle();
    expect(find.byTooltip('طباعة QR الصنف'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('UI & Permissions audit: Services-only tools, Accountant hides Archive, Manager AI simplified, custom types saved', (tester) async {
    final noop = () {};
    final dio = DioClient();

    // 1) حفظ نوع مخصّص جديد في material_specs (مثل «مجلفن» للوح) واسترجاعه عبر SteelCatalog
    final savedType = await matRepo.addCatalogFieldValue(
      categoryName: SteelCatalog.sheetCategory,
      fieldKey: 'type',
      value: 'مجلفن',
    );
    expect(savedType, 'مجلفن');
    final specRows = (await db.select(db.materialSpecs).get()).map((s) => s.name).toList();
    expect(SteelCatalog.customFieldValues(specRows, SteelCatalog.sheetCategory, 'type'), contains('مجلفن'));

    // 2) قسم الخدمات يحتوي «كشف حساب» و«حاسبة الحديد»
    await tester.pumpWidget(
      _wrapRtl(
        KeeperServicesScreen(
          onOpenReturns: noop,
          onOpenInvoices: noop,
          onOpenRolling: noop,
          onOpenQr: noop,
          onOpenStatement: noop,
          onOpenCalculator: noop,
          onOpenArchive: noop,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('كشف حساب'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('حاسبة الحديد'), 200);
    await tester.pumpAndSettle();
    expect(find.text('حاسبة الحديد'), findsOneWidget);

    // 3) لوحة أمين المستودع لا تحتوي «كشف حساب» ولا «حاسبة الحديد»
    await tester.pumpWidget(
      _wrapRtl(
        KeeperDashboardScreen(
          db: db,
          warehouseName: 'مستودع عدرا',
          isAdmin: false,
          syncState: NetworkSyncState.online,
          pendingCount: 0,
          onSyncTap: noop,
          onToggleTheme: noop,
          onLogout: noop,
          onOpenImport: noop,
          onOpenExport: noop,
          onOpenCoils: noop,
          onOpenTransfers: noop,
          onOpenServices: noop,
          onOpenLedger: noop,
          onOpenInventory: noop,
          onOpenReturns: noop,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('كشف حساب'), findsNothing);
    expect(find.text('حاسبة الحديد'), findsNothing);

    // 4) لوحة الإدارة لا تحتوي «كشف حساب» ولا «حاسبة الحديد»
    await tester.pumpWidget(
      _wrapRtl(
        AdminScreen(
          db: db,
          dio: dio,
          syncState: NetworkSyncState.online,
          pendingCount: 0,
          onSyncTap: noop,
          onToggleTheme: noop,
          onLogout: noop,
          onOpenKeeperHome: noop,
          onOpenManager: noop,
          onOpenAccountant: noop,
          onOpenInvoices: noop,
          onOpenRolling: noop,
          onOpenTransfers: noop,
          onOpenReturns: noop,
          onOpenQr: noop,
          onOpenInventory: noop,
          onOpenArchive: noop,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('كشف حساب'), findsNothing);
    expect(find.text('حاسبة الحديد'), findsNothing);

    // 5) واجهة المحاسب تحجب «الأرشيف الداخلي» بالكامل
    await tester.pumpWidget(
      _wrapRtl(
        AccountantScreen(
          db: db,
          dio: dio,
          syncEngine: sync,
          syncState: NetworkSyncState.online,
          pendingSyncCount: 0,
          canUnverify: false,
          onOpenReturns: noop,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('الأرشيف الداخلي'), findsNothing);
    expect(find.text('الحركات اليومية'), findsOneWidget);

    // 6) لوحة المدير (المساعد الذكي): إزالة البطاقة الزرقاء العلوية + الإبقاء على التبويبات والشات وأيقونة الإعدادات بالزاوية
    await tester.pumpWidget(
      _wrapRtl(
        ManagerScreen(
          db: db,
          dio: dio,
          syncEngine: sync,
          syncState: NetworkSyncState.online,
          pendingSyncCount: 0,
          onOpenReturns: noop,
          onOpenLedger: noop,
          onOpenArchive: noop,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('الفواتير'), findsOneWidget);
    expect(find.text('سجل الدرفلة'), findsOneWidget);
    expect(find.text('الرسوم البيانية'), findsNothing);
    expect(find.text('كشف حساب'), findsNothing);
    expect(find.text('الحاسبة'), findsNothing);
    expect(find.text('مساعد مسطو ستيل الذكي'), findsNothing);
    expect(find.byTooltip('إعدادات المساعد الذكي'), findsOneWidget);

    // فتح بطاقة الإعدادات من الأيقونة الصغيرة في الزاوية
    await tester.tap(find.byTooltip('إعدادات المساعد الذكي'));
    await tester.pumpAndSettle();
    expect(find.text('إعدادات المساعد الذكي'), findsOneWidget);
    expect(find.text('مفتاح Gemini API والنموذج'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  });
}
