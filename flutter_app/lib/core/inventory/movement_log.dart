import '../../data/local/app_database.dart' hide Material;

/// يحدد بدقة هل الحركة تمثل «هالك» (سواء عبر `stockClass == 'scrap'` أو اسم المادة).
bool isScrapMovement(Movement m) {
  final cls = m.stockClass.trim().toLowerCase();
  if (cls == 'scrap') return true;
  final mat = m.material.trim().toLowerCase();
  if (mat == 'هالك' || mat.startsWith('هالك ') || mat == 'scrap') return true;
  return false;
}

/// الحركات التشغيلية (وارد / صادر فعلي) فقط — مطابقة لقواعد الموقع (`src/lib/movement-log.ts`).
/// تستبعد الهالك (`isScrapMovement`) وحركات الدرفلة الداخلية المرتبطة بـ `rollingJobId`
/// (استهلاك الرول والألواح الناتجة عن الدرفلة)، لأن للهالك والدرفلة سجلاتهما المستقلة.
bool isOperationalMovement(Movement m) {
  if ((m.rollingJobId ?? '').trim().isNotEmpty) return false;
  if (isScrapMovement(m)) return false;
  return m.kind == 'import' || m.kind == 'export';
}
