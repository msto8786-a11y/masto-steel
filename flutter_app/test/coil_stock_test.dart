import 'package:flutter_test/flutter_test.dart';
import 'package:masto_steel_app/core/inventory/coil_stock.dart';
import 'package:masto_steel_app/core/inventory/movement_log.dart';
import 'package:masto_steel_app/data/local/app_database.dart';

Movement _mv({
  required String id,
  required String kind,
  required double weight,
  String material = 'رول حديد',
  String stockClass = 'standard',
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
    weight: weight,
    itemCount: 1,
    material: material,
    materialSpec: 'سماكة: 2 مم | عرض: 1250 مم',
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
    syncStatus: 'synced',
    createdAt: ts,
    updatedAt: ts,
  );
}

void main() {
  test('isOperationalMovement excludes scrap and rolling-linked movements from ledger', () {
    final normalImport = _mv(id: 'm1', kind: 'import', weight: 5000);
    final normalExport = _mv(id: 'm2', kind: 'export', weight: 1200);
    final sheetImport = _mv(id: 'm3', kind: 'import', weight: 2000, stockClass: 'sheets');
    final scrapFromRolling = _mv(id: 's1', kind: 'import', weight: 150, stockClass: 'scrap', rollingJobId: 'job-1');
    final scrapNoJob = _mv(id: 's2', kind: 'import', weight: 90, stockClass: 'scrap');
    final rolledSheet = _mv(id: 'r1', kind: 'import', weight: 3000, stockClass: 'sheets', rollingJobId: 'job-1');
    final rolledCoilConsume = _mv(id: 'r2', kind: 'export', weight: 3150, sourceMovementId: 'm1', rollingJobId: 'job-1');

    expect(isOperationalMovement(normalImport), isTrue);
    expect(isOperationalMovement(normalExport), isTrue);
    expect(isOperationalMovement(sheetImport), isTrue);
    expect(isOperationalMovement(scrapFromRolling), isFalse);
    expect(isOperationalMovement(scrapNoJob), isFalse);
    expect(isOperationalMovement(rolledSheet), isFalse);
    expect(isOperationalMovement(rolledCoilConsume), isFalse);
  });

  test('CoilStock.liveCoils computes full, partial, and hides depleted coils', () {
    final fullCoil = _mv(id: 'c1', kind: 'import', weight: 10000, qrCode: 'R-101');
    final partialCoil = _mv(id: 'c2', kind: 'import', weight: 8000, qrCode: 'R-102');
    final depletedCoil = _mv(id: 'c3', kind: 'import', weight: 5000, qrCode: 'R-103');
    final sheetImport = _mv(id: 's1', kind: 'import', weight: 2000, stockClass: 'sheets', qrCode: 'SH-1');
    final scrapImport = _mv(id: 'sc1', kind: 'import', weight: 150, stockClass: 'scrap', qrCode: 'SC-1');

    final partialUse = _mv(id: 'e1', kind: 'export', weight: 3200, sourceMovementId: 'c2');
    final fullUse = _mv(id: 'e2', kind: 'export', weight: 5000, sourceMovementId: 'c3');

    final all = [fullCoil, partialCoil, depletedCoil, sheetImport, scrapImport, partialUse, fullUse];
    final live = CoilStock.liveCoils(all, all);

    expect(live.length, 2);
    final byId = {for (final c in live) c.movement.id: c};

    expect(byId['c1']!.remaining, 10000);
    expect(byId['c1']!.isPartial, isFalse);
    expect(byId['c1']!.statusLabel, 'كاملة');

    expect(byId['c2']!.remaining, 4800);
    expect(byId['c2']!.consumed, 3200);
    expect(byId['c2']!.isPartial, isTrue);
    expect(byId['c2']!.statusLabel, 'مدرفلة جزئياً');
    expect(byId['c2']!.consumptions.length, 1);

    expect(byId.containsKey('c3'), isFalse);
    expect(byId.containsKey('s1'), isFalse);
    expect(byId.containsKey('sc1'), isFalse);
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
}
