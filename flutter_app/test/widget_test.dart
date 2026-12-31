import 'package:flutter_test/flutter_test.dart';
import 'package:masto_steel_app/core/catalog/steel_catalog.dart';
import 'package:masto_steel_app/core/inventory/inventory_math.dart';
import 'package:masto_steel_app/core/theme/masto_theme.dart';
import 'package:masto_steel_app/data/local/app_database.dart';

Movement _mkMove({
  required String id,
  required String kind,
  required String material,
  String? spec,
  String stockClass = 'standard',
  required double weight,
  String warehouseId = 'w1',
  String? sourceMovementId,
  String? returnOf,
  DateTime? createdAt,
}) {
  final ts = createdAt ?? DateTime.utc(2026, 12, 20, 10, 0);
  return Movement(
    id: id,
    qrCode: 'QR-$id',
    kind: kind,
    stockClass: stockClass,
    ownership: 'owned',
    weight: weight,
    itemCount: 0,
    material: material,
    materialSpec: spec,
    partyName: 'عميل/مورد',
    driverName: 'سائق',
    vehicleNumber: '1234',
    notes: null,
    warehouseId: warehouseId,
    returnOf: returnOf,
    returnReason: returnOf != null ? 'surplus' : null,
    transferId: null,
    invoiceNumber: null,
    rollingJobId: null,
    sourceMovementId: sourceMovementId,
    createdBy: 'u1',
    createdByName: 'أمين',
    imageUrl: null,
    localImagePath: null,
    verified: false,
    verifiedAt: null,
    verifiedByName: null,
    syncStatus: 'synced',
    createdAt: ts,
    updatedAt: ts,
  );
}

void main() {
  test('Masto Steel theme initializes with industrial primary & accent colors', () {
    final light = MastoTheme.light();
    final dark = MastoTheme.dark();
    expect(light.colorScheme.primary, MastoColors.primary);
    expect(light.colorScheme.secondary, MastoColors.accent);
    expect(dark.colorScheme.primary, MastoColors.primary);
  });

  test('SteelCatalog.displaySpec formats sheet and coil specs clearly', () {
    expect(
      SteelCatalog.displaySpec('لوح حديد', '3×150×600'),
      'سماكة 3 مم × عرض 150 سم × طول 600 سم',
    );
    expect(
      SteelCatalog.displaySpec('رول حديد', '2.5×125'),
      'سماكة 2.5 مم × عرض 125 سم',
    );
    expect(SteelCatalog.displaySpec('جسر H', 'H30 · 12م · 240كغ'), 'H30 · 12م · 240كغ');
  });

  test('InventoryMath deducts rolled sheet exports and restores returns accurately', () {
    final rows = [
      // رول مستورد استُنفد بالكامل بالدرفلة
      _mkMove(id: 'c1', kind: 'import', material: 'رول حديد', spec: '3×125', stockClass: 'standard', weight: 1000),
      _mkMove(id: 'c1-use', kind: 'export', material: 'رول حديد', spec: '3×125', stockClass: 'standard', weight: 1000, sourceMovementId: 'c1'),
      // ألواح ناتجة عن الدرفلة (commit_rolling يحفظها باسم رول حديد + stockClass=sheets)
      _mkMove(id: 's1', kind: 'import', material: 'رول حديد', spec: '3×125×250', stockClass: 'sheets', weight: 950),
      // هالك يجب استبعاده من المخزون
      _mkMove(id: 'sc1', kind: 'import', material: 'رول حديد', spec: '3×125', stockClass: 'scrap', weight: 50),
      // تصدير 400 كغ من الألواح بنفس stockClass=sheets
      _mkMove(id: 'e1', kind: 'export', material: 'رول حديد', spec: '3×125×250', stockClass: 'sheets', weight: 400),
      // مرتجع 150 كغ من الصادر e1 بنفس stockClass=sheets
      _mkMove(id: 'r1', kind: 'import', material: 'رول حديد', spec: '3×125×250', stockClass: 'sheets', weight: 150, returnOf: 'e1'),
    ];

    final stock = InventoryMath.availableExportStock(rows, warehouseId: 'w1');
    expect(stock.length, 1);
    expect(stock.first.category, 'لوح');
    expect(stock.first.stockClass, 'sheets');
    expect(stock.first.balance, closeTo(700, 0.001)); // 950 - 400 + 150 = 700
  });

  test('InventoryMath keeps cumulative balance when fromDate filters period', () {
    final rows = [
      _mkMove(
        id: 'old-imp',
        kind: 'import',
        material: 'لوح حديد',
        spec: '2×100×200',
        stockClass: 'sheets',
        weight: 500,
        createdAt: DateTime(2026, 12, 10, 9, 0),
      ),
      _mkMove(
        id: 'today-exp',
        kind: 'export',
        material: 'لوح حديد',
        spec: '2×100×200',
        stockClass: 'sheets',
        weight: 200,
        createdAt: DateTime(2026, 12, 29, 14, 0),
      ),
    ];

    final stock = InventoryMath.groupInventory(
      rows,
      warehouseId: 'w1',
      fromDate: DateTime(2026, 12, 29),
      toDate: DateTime(2026, 12, 29),
    );
    expect(stock.length, 1);
    expect(stock.first.balance, closeTo(300, 0.001));
    expect(stock.first.outWeight, closeTo(200, 0.001));
  });
}
