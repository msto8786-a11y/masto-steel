import '../../data/local/app_database.dart' hide Material;
import '../catalog/steel_catalog.dart';

/// رولة حيّة: وزنها الأصلي، المستهلك منها، والمتبقي فعلياً.
class LiveCoil {
  LiveCoil({
    required this.movement,
    required this.consumed,
    required this.consumptions,
  });

  final Movement movement;
  final double consumed;
  final List<Movement> consumptions;

  double get original => movement.weight;
  double get remaining => (original - consumed) < 0 ? 0 : original - consumed;
  bool get isPartial => consumed > 0.001;
  String get statusLabel => isPartial ? 'مدرفلة جزئياً' : 'كاملة';
}

class CoilStock {
  CoilStock._();

  static DateTime _dayEnd(DateTime d) => DateTime(d.year, d.month, d.day, 23, 59, 59, 999);

  /// يحسب الرولات الحيّة (المتبقي > 0.001) من قائمة حركات وارد مرشحة،
  /// مع احتساب الاستهلاك من حركات الصادر المرتبطة عبر sourceMovementId حتى toDate.
  /// الهالك والمرتجعات مستثناة؛ والأمانات معزولة أصلاً في جدول customer_coil_orders.
  static List<LiveCoil> liveCoils(
    Iterable<Movement> candidates,
    List<Movement> all, {
    DateTime? toDate,
  }) {
    final toTs = toDate != null ? _dayEnd(toDate) : null;
    final consumedBySource = <String, double>{};
    final consumptionsBySource = <String, List<Movement>>{};

    for (final m in all) {
      final src = m.sourceMovementId;
      if (m.kind != 'export' || src == null || src.isEmpty) continue;
      if (toTs != null && m.createdAt.toLocal().isAfter(toTs)) continue;
      consumedBySource[src] = (consumedBySource[src] ?? 0) + m.weight;
      consumptionsBySource.putIfAbsent(src, () => []).add(m);
    }

    final out = <LiveCoil>[];
    for (final m in candidates) {
      if (m.kind != 'import') continue;
      if (m.stockClass == 'scrap') continue;
      if ((m.returnOf ?? '').isNotEmpty) continue;
      if (SteelCatalog.inventoryCategory(m.material, m.stockClass) != 'رول حديد') continue;
      if (toTs != null && m.createdAt.toLocal().isAfter(toTs)) continue;

      final list = List<Movement>.from(consumptionsBySource[m.id] ?? const [])
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final c = LiveCoil(
        movement: m,
        consumed: consumedBySource[m.id] ?? 0,
        consumptions: list,
      );
      if (c.remaining > 0.001) out.add(c);
    }

    out.sort((a, b) => b.movement.createdAt.compareTo(a.movement.createdAt));
    return out;
  }
}
