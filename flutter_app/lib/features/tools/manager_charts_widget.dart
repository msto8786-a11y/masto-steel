import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/catalog/steel_catalog.dart';
import '../../core/inventory/movement_log.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_shell.dart';
import '../../data/local/app_database.dart' hide Material;

/// رسوم بيانية تفاعلية + تنبيهات نقص المخزون للوحة المدير (بدون أي مكتبات خارجية).
class ManagerChartsSection extends StatelessWidget {
  const ManagerChartsSection({
    super.key,
    required this.movements,
    this.lowStockThresholdKg = 5000,
  });

  final List<Movement> movements;
  final double lowStockThresholdKg;

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.##');
    final now = DateTime.now();

    // 1) بيانات آخر 7 أيام (وارد مقابل صادر تشغيلي فقط — دون الهالك والدرفلة)
    final days = List.generate(7, (i) {
      final d = DateTime(now.year, now.month, now.day).subtract(Duration(days: 6 - i));
      double imp = 0;
      double exp = 0;
      for (final m in movements) {
        if (!isOperationalMovement(m)) continue;
        final ld = m.createdAt.toLocal();
        if (ld.year == d.year && ld.month == d.month && ld.day == d.day) {
          if (m.kind == 'import') imp += m.weight;
          if (m.kind == 'export') exp += m.weight;
        }
      }
      return (label: DateFormat('dd/MM').format(d), imp: imp, exp: exp);
    });

    final maxVal = days.fold<double>(1, (mx, d) => math.max(mx, math.max(d.imp, d.exp)));

    // 2) توزيع المخزون حسب التصنيف + تنبيهات نقص المخزون
    final byCat = <String, double>{};
    for (final m in movements) {
      if (isScrapMovement(m)) continue;
      final cat = SteelCatalog.inventoryCategory(m.material, m.stockClass);
      byCat[cat] = (byCat[cat] ?? 0) + (m.kind == 'import' ? m.weight : -m.weight);
    }
    final positiveCats = byCat.entries.where((e) => e.value > 0.001).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final totalStock = positiveCats.fold<double>(0, (s, e) => s + e.value);
    final lowStockCats = positiveCats.where((e) => e.value < lowStockThresholdKg).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (lowStockCats.isNotEmpty) ...[
          MastoPanel(
            borderColor: MastoColors.returnAmber.withValues(alpha: 0.55),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: MastoColors.returnAmber, size: 18),
                    SizedBox(width: 6),
                    Text('تنبيه نقص مخزون (أقل من 5 طن)', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: MastoColors.returnAmber)),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: lowStockCats
                      .map((e) => Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: MastoColors.returnAmber.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${e.key}: ${fmt.format(e.value)} كغ',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: MastoColors.returnAmber),
                            ),
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        MastoPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('الوارد مقابل الصادر (آخر 7 أيام)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                  Row(
                    children: [
                      _LegendDot(color: MastoColors.primary, label: 'وارد'),
                      const SizedBox(width: 8),
                      _LegendDot(color: MastoColors.accent, label: 'صادر'),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 130,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: days.map((d) {
                    final impH = (d.imp / maxVal) * 95;
                    final expH = (d.exp / maxVal) * 95;
                    return Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 400),
                                width: 10,
                                height: math.max(3, impH),
                                decoration: BoxDecoration(
                                  color: MastoColors.primary,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              const SizedBox(width: 3),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 400),
                                width: 10,
                                height: math.max(3, expH),
                                decoration: BoxDecoration(
                                  color: MastoColors.accent,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(d.label, style: TextStyle(fontSize: 9, color: context.mastoMutedFg)),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
        if (positiveCats.isNotEmpty && totalStock > 0) ...[
          const SizedBox(height: 10),
          MastoPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('توزيع المخزون حسب التصنيف', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                const SizedBox(height: 10),
                for (final e in positiveCats.take(6)) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(e.key, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      Text(
                        '${fmt.format(e.value)} كغ (${((e.value / totalStock) * 100).toStringAsFixed(0)}%)',
                        style: TextStyle(fontSize: 11, color: context.mastoMutedFg, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (e.value / totalStock).clamp(0.0, 1.0),
                      minHeight: 7,
                      backgroundColor: context.mastoSecondary,
                      valueColor: const AlwaysStoppedAnimation(MastoColors.primary),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 10, color: context.mastoMutedFg)),
      ],
    );
  }
}
