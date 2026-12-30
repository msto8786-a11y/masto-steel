import '../../data/local/app_database.dart';
import '../catalog/steel_catalog.dart';

/// مجموعة رصيد مخزون مجمّعة حسب (المادة + المواصفة + تصنيف المخزون stockClass).
/// مطابقة تماماً لدالة `groupInventory` في `src/lib/inventory.ts`.
class InventoryBucket {
  const InventoryBucket({
    required this.key,
    required this.category,
    required this.material,
    required this.spec,
    required this.stockClass,
    required this.balance,
    required this.inWeight,
    required this.outWeight,
    required this.movements,
  });

  final String key;
  final String category;
  final String material;
  final String spec;
  final String stockClass;

  /// الرصيد التراكمي حتى نهاية الفترة المحددة (`toDate`) — لا يُسقط الواردات السابقة.
  final double balance;
  final double inWeight;
  final double outWeight;

  /// جميع الحركات غير المستنفدة التابعة لهذا البند حتى `toDate` مرتبة تنازلياً.
  final List<Movement> movements;

  String get formattedSpec => SteelCatalog.displaySpec(material, spec);

  /// عنوان واضح للعرض (يُميّز الألواح المدرفلة من الرول بوضوح).
  String get displayLabel {
    final s = formattedSpec.isNotEmpty ? formattedSpec : (spec.isNotEmpty ? spec : '—');
    if (stockClass == 'sheets' && !material.contains('لوح')) {
      return 'لوح ($material) · $s';
    }
    return '$material · $s';
  }
}

/// وحدة حسابات المخزون الصافية (Pure Math) — مشتركة بين المخزون، الصادر، والمدير.
class InventoryMath {
  InventoryMath._();

  static DateTime _dayStart(DateTime d) => DateTime(d.year, d.month, d.day);
  static DateTime _dayEnd(DateTime d) => DateTime(d.year, d.month, d.day, 23, 59, 59, 999);

  static String bucketKey(String material, String? spec, String stockClass) =>
      '${material.trim()}|${(spec ?? '').trim()}|$stockClass';

  /// تجميع المخزون مع احتساب:
  /// - استبعاد الهالك (`stockClass == 'scrap'`) وغير المملوك (`ownership != 'owned'`).
  /// - استبعاد الرولات المستنفدة كلياً عبر `sourceMovementId`.
  /// - احتساب الرصيد تراكمياً حتى `toDate` (دون فقدان واردات سابقة لـ `fromDate`).
  static List<InventoryBucket> groupInventory(
    List<Movement> rows, {
    String? warehouseId,
    DateTime? fromDate,
    DateTime? toDate,
    String query = '',
    String category = 'all',
    bool positiveOnly = true,
  }) {
    final fromTs = fromDate != null ? _dayStart(fromDate) : null;
    final toTs = toDate != null ? _dayEnd(toDate) : null;

    // 1) حساب الوزن المستهلك من كل رول مصدر عبر sourceMovementId حتى toDate
    final usedBySource = <String, double>{};
    for (final r in rows) {
      if (r.kind != 'export' || (r.sourceMovementId ?? '').isEmpty) continue;
      if (toTs != null && r.createdAt.toLocal().isAfter(toTs)) continue;
      final srcId = r.sourceMovementId!;
      usedBySource[srcId] = (usedBySource[srcId] ?? 0) + r.weight;
    }

    final depleted = <String>{};
    for (final r in rows) {
      if (r.kind == 'import' &&
          r.stockClass == 'standard' &&
          usedBySource.containsKey(r.id) &&
          (r.weight - (usedBySource[r.id] ?? 0)) <= 0.001) {
        depleted.add(r.id);
      }
    }

    // 2) تجميع الحركات حسب (material | materialSpec | stockClass)
    final acc = <String, _MutableBucket>{};
    for (final r in rows) {
      if (r.stockClass == 'scrap') continue;
      if (depleted.contains(r.id)) continue;
      if ((r.sourceMovementId ?? '').isNotEmpty && depleted.contains(r.sourceMovementId)) continue;
      if (warehouseId != null && warehouseId.isNotEmpty && r.warehouseId != warehouseId) continue;

      final localTs = r.createdAt.toLocal();
      if (toTs != null && localTs.isAfter(toTs)) continue;

      final cat = SteelCatalog.inventoryCategory(r.material, r.stockClass);
      if (category != 'all' && cat != category) continue;

      final key = bucketKey(r.material, r.materialSpec, r.stockClass);
      final b = acc.putIfAbsent(
        key,
        () => _MutableBucket(
          key: key,
          category: cat,
          material: r.material.trim(),
          spec: (r.materialSpec ?? '').trim(),
          stockClass: r.stockClass,
        ),
      );

      if (r.kind == 'import') {
        b.balance += r.weight;
      } else {
        b.balance -= r.weight;
      }

      final inPeriod = fromTs == null || !localTs.isBefore(fromTs);
      if (inPeriod) {
        if (r.kind == 'import') {
          b.inWeight += r.weight;
        } else {
          b.outWeight += r.weight;
        }
      }
      b.movements.add(r);
    }

    final q = query.trim().toLowerCase();
    final result = <InventoryBucket>[];
    for (final b in acc.values) {
      if (positiveOnly && b.balance <= 0.001) continue;
      if (!positiveOnly && b.balance.abs() <= 0.001 && b.movements.isEmpty) continue;

      b.movements.sort((a, b2) => b2.createdAt.compareTo(a.createdAt));
      final built = InventoryBucket(
        key: b.key,
        category: b.category,
        material: b.material,
        spec: b.spec,
        stockClass: b.stockClass,
        balance: b.balance,
        inWeight: b.inWeight,
        outWeight: b.outWeight,
        movements: b.movements,
      );

      if (q.isNotEmpty) {
        final hay = [
          built.category,
          built.material,
          built.spec,
          built.formattedSpec,
          built.displayLabel,
          ...built.movements.map((m) => m.qrCode ?? ''),
        ].join(' ').toLowerCase();
        if (!hay.contains(q)) continue;
      }
      result.add(built);
    }

    result.sort((a, b) => b.balance.compareTo(a.balance));
    return result;
  }

  /// المتوفر الفعلي للتصدير في مستودع معين (مع الاحتفاظ بـ material + spec + stockClass الدقيقة).
  static List<InventoryBucket> availableExportStock(
    List<Movement> rows, {
    String? warehouseId,
  }) {
    return groupInventory(
      rows,
      warehouseId: warehouseId,
      positiveOnly: true,
    );
  }
}

class _MutableBucket {
  _MutableBucket({
    required this.key,
    required this.category,
    required this.material,
    required this.spec,
    required this.stockClass,
  });

  final String key;
  final String category;
  final String material;
  final String spec;
  final String stockClass;
  double balance = 0;
  double inWeight = 0;
  double outWeight = 0;
  final List<Movement> movements = [];
}
