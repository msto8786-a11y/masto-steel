import '../../data/local/app_database.dart' hide Material;
import '../catalog/steel_catalog.dart';
import 'inventory_math.dart';
import 'movement_log.dart';

/// أبعاد الرول المستخلصة من نص المواصفة (السماكة والعرض).
class CoilDimensions {
  const CoilDimensions({this.thickness, this.width, this.widthNum});

  final String? thickness;
  final String? width;
  final double? widthNum;
}

/// رولة حيّة: وزنها الأصلي، المستهلك منها (درفلة أو صادر)، والمتبقي فعلياً.
class LiveCoil {
  LiveCoil({
    required this.movement,
    required this.consumed,
    required this.consumptions,
    required this.dimensions,
  });

  final Movement movement;
  final double consumed;
  final List<Movement> consumptions;
  final CoilDimensions dimensions;

  double get original => movement.weight;
  double get remaining => (original - consumed) < 0 ? 0 : original - consumed;
  bool get isPartial => consumed > 0.001;
  String get statusLabel => isPartial ? 'مدرفلة جزئياً' : 'كاملة';
  String get shortTitle => SteelCatalog.shortMaterialTitle(movement.material, movement.materialSpec, stockClass: movement.stockClass);
  String get formattedSpec => SteelCatalog.dimensionsOnlySpec(movement.material, movement.materialSpec, stockClass: movement.stockClass);
  String get fullLabel => SteelCatalog.fullShortLabel(movement.material, movement.materialSpec, stockClass: movement.stockClass);
}

class CoilStock {
  CoilStock._();

  static DateTime _dayEnd(DateTime d) => DateTime(d.year, d.month, d.day, 23, 59, 59, 999);

  static String _normalizeDigits(String input) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';
    final buf = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      final ai = arabic.indexOf(ch);
      if (ai >= 0) {
        buf.write(ai);
        continue;
      }
      final pi = persian.indexOf(ch);
      if (pi >= 0) {
        buf.write(pi);
        continue;
      }
      if (ch == '٫' || ch == ',') {
        buf.write('.');
        continue;
      }
      buf.write(ch);
    }
    return buf.toString();
  }

  static String _cleanNum(String raw) {
    final n = double.tryParse(_normalizeDigits(raw).trim());
    if (n == null) return raw.trim();
    return n == n.roundToDouble() ? n.round().toString() : n.toString();
  }

  /// استخراج السماكة والعرض من أي صيغة لمواصفة الرول:
  /// - `2×1250` أو `2x125`
  /// - `سماكة: 2 مم | عرض: 1250 مم`
  /// - `thickness=2|width=1250`
  static CoilDimensions parseCoilDimensions(String? rawSpec) {
    final s = _normalizeDigits((rawSpec ?? '').trim());
    if (s.isEmpty) return const CoilDimensions();

    String? thickness;
    String? width;

    final pairMatch = RegExp(r'(\d+(?:\.\d+)?)\s*[×xX*]\s*(\d+(?:\.\d+)?)').firstMatch(s);
    if (pairMatch != null) {
      thickness = _cleanNum(pairMatch.group(1)!);
      width = _cleanNum(pairMatch.group(2)!);
    }

    final tMatch = RegExp(r'(?:سماكة|السماكة|سمك|thickness)\s*[:=]?\s*(\d+(?:\.\d+)?)', caseSensitive: false).firstMatch(s);
    if (tMatch != null) thickness = _cleanNum(tMatch.group(1)!);

    final wMatch = RegExp(r'(?:عرض|العرض|width)\s*[:=]?\s*(\d+(?:\.\d+)?)', caseSensitive: false).firstMatch(s);
    if (wMatch != null) width = _cleanNum(wMatch.group(1)!);

    return CoilDimensions(
      thickness: thickness,
      width: width,
      widthNum: width != null ? double.tryParse(width) : null,
    );
  }

  /// مطابقة عرض الرول مع القيمة التي أدخلها المستخدم (مطابقة عددية دقيقة أو نصية).
  static bool widthMatches(LiveCoil coil, String widthInput) {
    final clean = _normalizeDigits(widthInput).trim();
    if (clean.isEmpty) return true;
    final wantedNum = double.tryParse(clean);
    if (wantedNum != null && coil.dimensions.widthNum != null) {
      if ((coil.dimensions.widthNum! - wantedNum).abs() <= 0.001) return true;
    }
    final wStr = coil.dimensions.width ?? '';
    if (wStr.isNotEmpty && wStr == _cleanNum(clean)) return true;
    final specNorm = _normalizeDigits('${coil.movement.materialSpec ?? ''} ${coil.formattedSpec}').toLowerCase();
    return specNorm.contains(clean.toLowerCase());
  }

  /// قائمة العروض المتوفرة حالياً في الرولات الحيّة مرتبة تصاعدياً.
  static List<String> availableWidths(List<LiveCoil> coils) {
    final set = <String>{};
    for (final c in coils) {
      final w = c.dimensions.width;
      if (w != null && w.isNotEmpty) set.add(w);
    }
    final list = set.toList()
      ..sort((a, b) {
        final na = double.tryParse(a);
        final nb = double.tryParse(b);
        if (na != null && nb != null) return na.compareTo(nb);
        return a.compareTo(b);
      });
    return list;
  }

  /// يحسب الرولات الحيّة (المتبقي > 0.001) المملوكة للشركة فقط (`ownership == 'owned'`):
  static List<LiveCoil> liveCoils(
    Iterable<Movement> candidates,
    List<Movement> all, {
    String? warehouseId,
    DateTime? toDate,
  }) {
    final toTs = toDate != null ? _dayEnd(toDate) : null;
    final ownedAll = all.where((m) => m.ownership.trim().toLowerCase() == 'owned').toList();

    // 1) المرتجعات على كل حركة صادر حتى toDate
    final returnedByExport = <String, double>{};
    for (final m in ownedAll) {
      if (m.kind != 'import' || (m.returnOf ?? '').isEmpty) continue;
      if (toTs != null && m.createdAt.toLocal().isAfter(toTs)) continue;
      final expId = m.returnOf!;
      returnedByExport[expId] = (returnedByExport[expId] ?? 0) + m.weight;
    }

    // 2) الصادرات المرتبطة بـ sourceMovementId + الصادرات غير المرتبطة لنفس الرولات
    final consumedBySource = <String, double>{};
    final consumptionsBySource = <String, List<Movement>>{};
    final unlinkedExportsByBucket = <String, List<(Movement, double)>>{};

    for (final m in ownedAll) {
      if (m.kind != 'export' || isScrapMovement(m)) continue;
      if (toTs != null && m.createdAt.toLocal().isAfter(toTs)) continue;
      if (warehouseId != null && warehouseId.isNotEmpty && m.warehouseId != warehouseId) continue;

      final netWeight = (m.weight - (returnedByExport[m.id] ?? 0)).clamp(0.0, double.infinity);
      if (netWeight <= 0.001) continue;

      final src = m.sourceMovementId;
      if (src != null && src.isNotEmpty) {
        consumedBySource[src] = (consumedBySource[src] ?? 0) + netWeight;
        consumptionsBySource.putIfAbsent(src, () => []).add(m);
      } else if (SteelCatalog.isCoilCategory(m.material, m.stockClass)) {
        final bKey = '${m.warehouseId ?? ''}|${InventoryMath.bucketKey(m.material, m.materialSpec, m.stockClass)}';
        unlinkedExportsByBucket.putIfAbsent(bKey, () => []).add((m, netWeight));
      }
    }

    // 3) تجهيز جميع الرولات المرشحة مرتبة تصاعدياً لتوزيع أي صادر غير مرتبط FIFO
    final baseCoils = <Movement>[];
    for (final m in candidates) {
      if (m.kind != 'import') continue;
      if (m.ownership.trim().toLowerCase() != 'owned') continue;
      if (isScrapMovement(m)) continue;
      if ((m.returnOf ?? '').isNotEmpty) continue;
      if (warehouseId != null && warehouseId.isNotEmpty && m.warehouseId != warehouseId) continue;
      if (!SteelCatalog.isCoilCategory(m.material, m.stockClass)) continue;
      if (toTs != null && m.createdAt.toLocal().isAfter(toTs)) continue;
      baseCoils.add(m);
    }
    baseCoils.sort((a, b) => a.createdAt.compareTo(b.createdAt));

    // استهلاك متراكم لكل رولة (المرتبط + غير المرتبط FIFO)
    final totalConsumed = <String, double>{};
    final totalConsumptions = <String, List<Movement>>{};
    for (final m in baseCoils) {
      totalConsumed[m.id] = consumedBySource[m.id] ?? 0;
      totalConsumptions[m.id] = List<Movement>.from(consumptionsBySource[m.id] ?? const []);
    }

    for (final entry in unlinkedExportsByBucket.entries) {
      final bucketCoils = baseCoils.where((m) {
        final k = '${m.warehouseId ?? ''}|${InventoryMath.bucketKey(m.material, m.materialSpec, m.stockClass)}';
        return k == entry.key;
      }).toList();
      if (bucketCoils.isEmpty) continue;

      for (final (expMove, expWeight) in entry.value) {
        var leftToDeduct = expWeight;
        for (final c in bucketCoils) {
          if (leftToDeduct <= 0.001) break;
          final rem = (c.weight - (totalConsumed[c.id] ?? 0)).clamp(0.0, double.infinity);
          if (rem <= 0.001) continue;
          final take = leftToDeduct < rem ? leftToDeduct : rem;
          totalConsumed[c.id] = (totalConsumed[c.id] ?? 0) + take;
          totalConsumptions[c.id]!.add(expMove);
          leftToDeduct -= take;
        }
      }
    }

    final out = <LiveCoil>[];
    for (final m in baseCoils) {
      final list = totalConsumptions[m.id]!..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final c = LiveCoil(
        movement: m,
        consumed: totalConsumed[m.id] ?? 0,
        consumptions: list,
        dimensions: parseCoilDimensions(m.materialSpec),
      );
      if (c.remaining > 0.001) out.add(c);
    }

    out.sort((a, b) => b.movement.createdAt.compareTo(a.movement.createdAt));
    return out;
  }

  /// المتاح الفعلي لرولة معينة للدرفلة (يخصم الدرفلات السابقة + الصادرات المباشرة للرول).
  static double availableForCoil(
    Movement coil,
    List<Movement> allMovements,
    List<RollingJob> jobs, {
    Set<String> excludeJobIds = const {},
  }) {
    final jobsConsumed = jobs
        .where((j) =>
            !excludeJobIds.contains(j.id) &&
            (j.movementId == coil.id || (coil.qrCode != null && coil.qrCode!.isNotEmpty && j.qrCode == coil.qrCode)))
        .fold<double>(0, (s, j) => s + j.consumedWeight);

    final returnedByExport = <String, double>{};
    for (final m in allMovements) {
      if (m.kind == 'import' && (m.returnOf ?? '').isNotEmpty) {
        returnedByExport[m.returnOf!] = (returnedByExport[m.returnOf!] ?? 0) + m.weight;
      }
    }

    double directExportConsumed = 0;
    double allLinkedConsumed = 0;
    for (final m in allMovements) {
      if (m.kind != 'export' || isScrapMovement(m) || m.sourceMovementId != coil.id) continue;
      final net = (m.weight - (returnedByExport[m.id] ?? 0)).clamp(0.0, double.infinity);
      allLinkedConsumed += net;
      if ((m.rollingJobId ?? '').trim().isEmpty) {
        directExportConsumed += net;
      }
    }

    final effectiveConsumed = (jobsConsumed + directExportConsumed) > allLinkedConsumed
        ? (jobsConsumed + directExportConsumed)
        : allLinkedConsumed;
    final rem = coil.weight - effectiveConsumed;
    return rem < 0 ? 0 : rem;
  }
}
