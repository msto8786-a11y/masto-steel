import '../../data/local/app_database.dart' hide Material;

/// الحركات التشغيلية (وارد / صادر فعلي) فقط — مطابقة لقواعد الموقع (`src/lib/movement-log.ts`).
/// تستبعد الهالك (`stockClass == 'scrap'`) وحركات الدرفلة الداخلية المرتبطة بـ `rollingJobId`
/// (استهلاك الرول والألواح الناتجة عن الدرفلة)، لأن للهالك والدرفلة سجلاتهما المستقلة.
bool isOperationalMovement(Movement m) {
  if ((m.rollingJobId ?? '').isNotEmpty) return false;
  if (m.stockClass == 'scrap') return false;
  return m.kind == 'import' || m.kind == 'export';
}
