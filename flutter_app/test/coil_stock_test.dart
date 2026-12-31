import 'package:flutter_test/flutter_test.dart';
import 'package:masto_steel_app/core/catalog/steel_catalog.dart';
import 'package:masto_steel_app/core/inventory/coil_stock.dart';
import 'package:masto_steel_app/core/inventory/inventory_math.dart';
import 'package:masto_steel_app/core/inventory/movement_log.dart';
import 'package:masto_steel_app/core/numbering/code_generator.dart';
import 'package:masto_steel_app/data/local/app_database.dart';

Movement _mv({
  required String id,
  required String kind,
  required double weight,
  String material = 'رول',
  String? materialSpec = 'سماكة: 2 مم | عرض: 1250 مم',
  String stockClass = 'standard',
  String ownership = 'owned',
  String? qrCode,
  String? sourceMovementId,
  String? rollingJobId,
  String? returnOf,
  DateTime? createdAt,
}) {
  final ts = createdAt ?? DateTime(2026, 12, 1, 10, 0);
  return Movement(
    id: id,
    qrCode: qrCode ?? id,
    kind: kind,
    stockClass: stockClass,
    ownership: ownership,
    weight: weight,
    itemCount: 1,
    material: material,
    materialSpec: materialSpec,
    partyName: 'مورد تجريبي',
    driverName: null,
    vehicleNumber: null,
    notes: null,
    warehouseId: 'wh-1',
    returnOf: returnOf,
    returnReason: null,
    transferId: null,
    invoiceNumber: null,
    rollingJobId: rollingJobId,
    sourceMovementId: sourceMovementId,
    createdBy: 'u-1',
    createdByName: 'أمين',
    imageUrl: null,
    localImagePath: null,
    verified: true,
    verifiedAt: null,
    verifiedByName: null,
    syncStatus: 'synced',
    createdAt: ts,
    updatedAt: ts,
  );
}

void main() {
  test('isOperationalMovement & isScrapMovement exclude scrap (by class or name) and rolling entries', () {
    final normalImport = _mv(id: 'm1', kind: 'import', weight: 5000);
    final normalExport = _mv(id: 'm2', kind: 'export', weight: 1200);
    final sheetImport = _mv(id: 'm3', kind: 'import', weight: 2000, stockClass: 'sheets');
    final scrapFromRolling = _mv(id: 's1', kind: 'import', weight: 150, stockClass: 'scrap', rollingJobId: 'job-1');
    final scrapNoJob = _mv(id: 's2', kind: 'import', weight: 90, stockClass: 'scrap');
    final scrapByName = _mv(id: 's3', kind: 'import', weight: 60, material: 'هالك درفلة');
    final rolledSheet = _mv(id: 'r1', kind: 'import', weight: 3000, stockClass: 'sheets', rollingJobId: 'job-1');
    final rolledCoilConsume = _mv(id: 'r2', kind: 'export', weight: 3150, sourceMovementId: 'm1', rollingJobId: 'job-1');

    expect(isOperationalMovement(normalImport), isTrue);
    expect(isOperationalMovement(normalExport), isTrue);
    expect(isOperationalMovement(sheetImport), isTrue);
    expect(isScrapMovement(scrapFromRolling), isTrue);
    expect(isScrapMovement(scrapNoJob), isTrue);
    expect(isScrapMovement(scrapByName), isTrue);
    expect(isOperationalMovement(scrapFromRolling), isFalse);
    expect(isOperationalMovement(scrapNoJob), isFalse);
    expect(isOperationalMovement(scrapByName), isFalse);
    expect(isOperationalMovement(rolledSheet), isFalse);
    expect(isOperationalMovement(rolledCoilConsume), isFalse);
  });

  test('CodeGenerator starts all distinct prefixes from 100 and increments cleanly', () {
    expect(CodeGenerator.nextCode(CodeGenerator.invoicePrefix, const []), 'INV-100');
    expect(CodeGenerator.nextCode(CodeGenerator.coilPrefix, const []), 'R-100');
    expect(CodeGenerator.nextCode(CodeGenerator.sheetPrefix, const []), 'SH-100');
    expect(CodeGenerator.nextCode(CodeGenerator.importPrefix, const []), 'IN-100');
    expect(CodeGenerator.nextCode(CodeGenerator.exportPrefix, const []), 'OUT-100');
    expect(CodeGenerator.nextCode(CodeGenerator.returnPrefix, const []), 'RET-100');
    expect(CodeGenerator.nextCode(CodeGenerator.trustCoilPrefix, const []), 'TR-100');

    // Distinct prefixes do not collide with each other
    final existing = ['R-100', 'R-104', 'INV-100', 'OUT-102', 'MST-50'];
    expect(CodeGenerator.nextCode(CodeGenerator.coilPrefix, existing), 'R-105');
    expect(CodeGenerator.nextCode(CodeGenerator.invoicePrefix, existing), 'INV-101');
    expect(CodeGenerator.nextCode(CodeGenerator.exportPrefix, existing), 'OUT-103');
    expect(CodeGenerator.nextCode(CodeGenerator.trustCoilPrefix, existing), 'TR-100');

    // Prefix resolver distinguishes coils, sheets, generic imports, exports, and returns
    expect(
      CodeGenerator.prefixForMovement(kind: 'import', material: 'رول حديد', stockClass: 'standard'),
      'R',
    );
    expect(
      CodeGenerator.prefixForMovement(kind: 'import', material: 'لوح حديد', stockClass: 'sheets'),
      'SH',
    );
    expect(
      CodeGenerator.prefixForMovement(kind: 'import', material: 'بروفيل', stockClass: 'standard'),
      'IN',
    );
    expect(
      CodeGenerator.prefixForMovement(kind: 'export', material: 'رول حديد', stockClass: 'standard'),
      'OUT',
    );
    expect(
      CodeGenerator.prefixForMovement(kind: 'import', material: 'رول حديد', stockClass: 'standard', returnOf: 'exp-1'),
      'RET',
    );
    expect(CodeGenerator.bumpCode('R-105'), 'R-106');
  });

  test('CoilStock parses coil widths, filters by width, and deducts both linked and unlinked exports', () {
    final c1 = _mv(
      id: 'c1',
      kind: 'import',
      weight: 10000,
      qrCode: 'R-100',
      materialSpec: '2×1250',
      createdAt: DateTime(2026, 12, 1, 9, 0),
    );
    final c2 = _mv(
      id: 'c2',
      kind: 'import',
      weight: 8000,
      qrCode: 'R-101',
      materialSpec: 'سماكة: 3 مم | عرض: 1500 مم',
      createdAt: DateTime(2026, 12, 2, 9, 0),
    );
    final c3 = _mv(
      id: 'c3',
      kind: 'import',
      weight: 6000,
      qrCode: 'R-102',
      materialSpec: '2×1250',
      createdAt: DateTime(2026, 12, 3, 9, 0),
    );

    // Direct linked export on c1 (4,000 kg) + unlinked legacy export on 2×1250 (7,000 kg)
    // Linked deducts 4,000 from c1 (leaves 6,000 on c1).
    // Unlinked 7,000 deducts 6,000 from c1 (depletes c1) and 1,000 from c3 (leaves 5,000 on c3).
    final linkedExp = _mv(id: 'e1', kind: 'export', weight: 4000, sourceMovementId: 'c1', materialSpec: '2×1250');
    final unlinkedExp = _mv(id: 'e2', kind: 'export', weight: 7000, sourceMovementId: null, materialSpec: '2×1250');

    final all = [c1, c2, c3, linkedExp, unlinkedExp];
    final live = CoilStock.liveCoils(all, all, warehouseId: 'wh-1');

    expect(live.length, 2);
    final byId = {for (final c in live) c.movement.id: c};
    expect(byId.containsKey('c1'), isFalse); // fully depleted
    expect(byId['c2']!.remaining, 8000);
    expect(byId['c3']!.remaining, 5000);
    expect(byId['c3']!.isPartial, isTrue);

    // Width extraction & filtering (supports Arabic digits too)
    expect(CoilStock.availableWidths(live), ['1250', '1500']);
    final width1250 = live.where((c) => CoilStock.widthMatches(c, '1250')).toList();
    expect(width1250.map((c) => c.movement.id), ['c3']);
    final width1500Arabic = live.where((c) => CoilStock.widthMatches(c, '١٥٠٠')).toList();
    expect(width1500Arabic.map((c) => c.movement.id), ['c2']);

    // Bucket balance matches live remaining total exactly (13,000 kg)
    final buckets = InventoryMath.groupInventory(all, warehouseId: 'wh-1');
    final bucketTotal = buckets.fold<double>(0, (s, b) => s + b.balance);
    final liveTotal = live.fold<double>(0, (s, c) => s + c.remaining);
    expect(bucketTotal, closeTo(liveTotal, 0.001));
    expect(bucketTotal, 13000);
  });

  test('CoilStock restores coil remaining on returnOf and deducts direct exports from rolling availability', () {
    final coil = _mv(id: 'c1', kind: 'import', weight: 9000, qrCode: 'R-100');
    final directExp = _mv(id: 'e1', kind: 'export', weight: 3500, sourceMovementId: 'c1');
    final ret = _mv(id: 'ret1', kind: 'import', weight: 500, returnOf: 'e1');

    final all = [coil, directExp, ret];
    final live = CoilStock.liveCoils(all, all, warehouseId: 'wh-1');
    expect(live.single.remaining, 6000);
    expect(live.single.consumed, 3000);

    // Rolling availability must also reflect net 3,000 kg exported
    final availForRolling = CoilStock.availableForCoil(coil, all, const []);
    expect(availForRolling, 6000);
  });

  test('CoilStock.liveCoils respects toDate cutoff for consumptions', () {
    final coil = _mv(
      id: 'c1',
      kind: 'import',
      weight: 9000,
      createdAt: DateTime(2026, 12, 1, 9, 0),
    );
    final laterExport = _mv(
      id: 'e1',
      kind: 'export',
      weight: 4000,
      sourceMovementId: 'c1',
      createdAt: DateTime(2026, 12, 10, 12, 0),
    );

    final liveBefore = CoilStock.liveCoils(
      [coil, laterExport],
      [coil, laterExport],
      toDate: DateTime(2026, 12, 5),
    );
    expect(liveBefore.single.remaining, 9000);
    expect(liveBefore.single.isPartial, isFalse);

    final liveAfter = CoilStock.liveCoils(
      [coil, laterExport],
      [coil, laterExport],
      toDate: DateTime(2026, 12, 12),
    );
    expect(liveAfter.single.remaining, 5000);
    expect(liveAfter.single.isPartial, isTrue);
  });

  test('SteelCatalog has all 10 core categories with empty dropdowns (no meter length), clean Arabic formatting and legacy aliases', () {
    expect(SteelCatalog.categories.map((c) => c.name).toList(), [
      'رول',
      'لوح',
      'جسر H',
      'جسر عادي',
      'مجاري',
      'زوايا',
      'مبسط',
      'بروفايل',
      'بواري',
      'مبروم',
    ]);
    expect(
      SteelCatalog.allCategoryNames(const ['رول حديد', 'لوح حديد', 'جسر', 'بروفيل', 'شبك ملحوم']),
      ['رول', 'لوح', 'جسر H', 'جسر عادي', 'مجاري', 'زوايا', 'مبسط', 'بروفايل', 'بواري', 'مبروم', 'شبك ملحوم'],
    );

    // جميع القوائم المنسدلة فارغة افتراضياً مع زر (+)، والرول بدون طول، والأصناف الطولية تحتوي حقل الطول (م)
    for (final cat in SteelCatalog.categories) {
      for (final f in cat.fields) {
        expect(f.options, isEmpty);
        expect(f.allowCustomAdd, isTrue);
      }
      if (cat.name == 'رول') {
        expect(cat.fields.any((f) => f.key == 'len' || f.key == 'l'), isFalse);
      } else if (cat.name != 'لوح') {
        expect(cat.fields.any((f) => f.key == 'len'), isTrue);
      }
    }

    // التحقق من صيغة المواصفات النظيفة باللغة العربية + الأرقام الإنجليزية مع الطول
    expect(
      SteelCatalog.buildSpec(SteelCatalog.findCategory('مجاري')!, {'size': '14', 'len': '12', 'weight': '192'}),
      'قياس 14 · طول 12 م · وزن 192 كغ',
    );
    expect(
      SteelCatalog.buildSpec(SteelCatalog.findCategory('جسر H')!, {'size': 'H20', 'len': '12', 'weight': '360'}),
      'قياس H20 · طول 12 م · وزن 360 كغ',
    );
    expect(
      SteelCatalog.buildSpec(SteelCatalog.findCategory('بروفايل')!, {'type': 'مربع', 'size': '40×40', 'len': '6', 'weight': '25'}),
      'مربع · قياس 40×40 · طول 6 م · وزن 25 كغ',
    );
    expect(
      SteelCatalog.buildSpec(SteelCatalog.findCategory('بواري')!, {'type': 'أسود', 'd': '2 إنش', 'len': '6', 'weight': '30'}),
      'أسود · قطر 2 إنش · طول 6 م · وزن 30 كغ',
    );
    expect(
      SteelCatalog.buildSpec(SteelCatalog.findCategory('مبروم')!, {'d': '14', 'len': '6', 'weight': '7.3'}),
      'قطر 14 مم · طول 6 م · وزن 7.3 كغ',
    );

    // التسمية المختصرة الواضحة التي تدمج الشكل والنوع مباشرة
    expect(SteelCatalog.shortMaterialTitle('لوح حديد', 'محجّر · 2×125×250', stockClass: 'sheets'), 'لوح محجّر');
    expect(SteelCatalog.shortMaterialTitle('رول', 'زيات · 2×1250'), 'رول زيات');
    expect(SteelCatalog.shortMaterialTitle('رول حديد', 'مزيّت · 2×1250'), 'رول زيات');
    expect(
      SteelCatalog.shortMaterialTitle('رول', 'محجّر · 2×125×250', stockClass: 'sheets', isRolled: true),
      'لوح مدرفل محجّر',
    );
    expect(
      SteelCatalog.fullShortLabel('بروفايل', 'مربع · قياس 40×40 · وزن 25 كغ'),
      'بروفايل مربع · قياس 40×40 · وزن 25 كغ',
    );
    expect(
      SteelCatalog.fullShortLabel('مجاري', 'قياس 14 · وزن 192 كغ'),
      'مجاري · قياس 14 · وزن 192 كغ',
    );
    expect(
      SteelCatalog.fullShortLabel('لوح', 'محجّر · 2×125×250', stockClass: 'sheets'),
      'لوح محجّر · سماكة 2 مم × عرض 125 سم × طول 250 سم',
    );
    expect(
      SteelCatalog.fullShortLabel('رول', 'زيات · 2×1250'),
      'رول زيات · سماكة 2 مم × عرض 1250 مم',
    );

    // توحيد صيغة الأبعاد بين اللوح اليدوي والمدرفل
    final manualSheet = SteelCatalog.displaySpec('لوح حديد', '2×125×250', stockClass: 'sheets');
    final rolledSheet = SteelCatalog.displaySpec('رول حديد', '2×125×250', stockClass: 'sheets');
    final rolledSheetLegacyMm = SteelCatalog.displaySpec('لوح (رول حديد)', '2×1250×250', stockClass: 'sheets');
    expect(manualSheet, 'سماكة 2 مم × عرض 125 سم × طول 250 سم');
    expect(rolledSheet, manualSheet);
    expect(rolledSheetLegacyMm, manualSheet);
    expect(SteelCatalog.displaySpec('رول', '2×1250'), 'سماكة 2 مم × عرض 1250 مم');
  });

  test('InventoryMath and CoilStock exclude non-owned (trust) records and merge legacy aliases across all 10 categories', () {
    final legacyCoil = _mv(id: 'c-old', kind: 'import', weight: 5000, material: 'رول حديد', materialSpec: 'زيات · 2×1250');
    final newCoilExport = _mv(id: 'e-new', kind: 'export', weight: 1500, material: 'رول', materialSpec: 'زيات · 2×1250', sourceMovementId: 'c-old');
    final trustCoil = _mv(id: 't-1', kind: 'import', weight: 9000, material: 'رول', materialSpec: 'زيات · 2×1250', ownership: 'trust');

    // اختبار دمج المسميات القديمة مع الجديدة في المخزون (جسر ≡ جسر عادي، بروفيل ≡ بروفايل) + مبروم + مجاري
    final beamOld = _mv(id: 'b1', kind: 'import', weight: 2000, material: 'جسر', materialSpec: 'قياس 16 · وزن 215 كغ');
    final beamNewExp = _mv(id: 'b2', kind: 'export', weight: 500, material: 'جسر عادي', materialSpec: 'قياس 16 · وزن 215 كغ');
    final profOld = _mv(id: 'p1', kind: 'import', weight: 1000, material: 'بروفيل', materialSpec: 'مربع · قياس 40×40 · وزن 25 كغ');
    final profNewExp = _mv(id: 'p2', kind: 'export', weight: 250, material: 'بروفايل', materialSpec: 'مربع · قياس 40×40 · وزن 25 كغ');
    final chanImp = _mv(id: 'ch1', kind: 'import', weight: 1200, material: 'مجاري', materialSpec: 'قياس 14 · وزن 192 كغ');
    final roundImp = _mv(id: 'rd1', kind: 'import', weight: 800, material: 'مبروم', materialSpec: 'قطر 14 مم · وزن 7.3 كغ');

    final all = [legacyCoil, newCoilExport, trustCoil, beamOld, beamNewExp, profOld, profNewExp, chanImp, roundImp];
    final buckets = InventoryMath.groupInventory(all, warehouseId: 'wh-1');
    expect(buckets.length, 5);

    final byCat = {for (final b in buckets) b.category: b};
    expect(byCat['رول']!.balance, closeTo(3500, 0.001));
    expect(byCat['رول']!.displayLabel, 'رول زيات · سماكة 2 مم × عرض 1250 مم');
    expect(byCat['جسر عادي']!.balance, closeTo(1500, 0.001));
    expect(byCat['جسر عادي']!.displayLabel, 'جسر عادي · قياس 16 · وزن 215 كغ');
    expect(byCat['بروفايل']!.balance, closeTo(750, 0.001));
    expect(byCat['بروفايل']!.displayLabel, 'بروفايل مربع · قياس 40×40 · وزن 25 كغ');
    expect(byCat['مجاري']!.balance, closeTo(1200, 0.001));
    expect(byCat['مبروم']!.balance, closeTo(800, 0.001));

    final live = CoilStock.liveCoils(all, all, warehouseId: 'wh-1');
    expect(live.length, 1);
    expect(live.single.movement.id, 'c-old');
    expect(live.single.remaining, closeTo(3500, 0.001));
    expect(live.single.shortTitle, 'رول زيات');
  });
}
