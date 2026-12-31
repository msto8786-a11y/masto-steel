import '../catalog/steel_catalog.dart';

/// مولّد ترقيم متسلسل موحّد يبدأ من 100 لكل نوع ببادئة مميّزة ومختلفة:
/// - وارد رول حديد: `R-100`, `R-101`, ...
/// - وارد ألواح حديد: `SH-100`, `SH-101`, ...
/// - وارد مواد أخرى: `IN-100`, `IN-101`, ...
/// - صادر: `OUT-100`, `OUT-101`, ...
/// - مرتجع: `RET-100`, `RET-101`, ...
/// - مذكرة إخراج (فاتورة): `INV-100`, `INV-101`, ...
/// - أمانة عميل (تفريد أمانات): `TR-100`, `TR-101`, ...
class CodeGenerator {
  CodeGenerator._();

  static const int defaultStart = 100;

  static const String coilPrefix = 'R';
  static const String sheetPrefix = 'SH';
  static const String importPrefix = 'IN';
  static const String exportPrefix = 'OUT';
  static const String returnPrefix = 'RET';
  static const String invoicePrefix = 'INV';
  static const String trustCoilPrefix = 'TR';

  /// يحدد البادئة المناسبة لكل حركة بحيث يختلف ترقيم الرول عن اللوح عن الصادر عن الفاتورة.
  static String prefixForMovement({
    required String kind,
    required String material,
    required String stockClass,
    String? returnOf,
  }) {
    if ((returnOf ?? '').trim().isNotEmpty) return returnPrefix;
    if (kind == 'export') return exportPrefix;
    if (SteelCatalog.isCoilCategory(material, stockClass)) return coilPrefix;
    if (SteelCatalog.isSheetCategory(material, stockClass)) return sheetPrefix;
    return importPrefix;
  }

  /// يعيد الرمز التالي المتسلسل بصيغة `<prefix>-<number>` بدءاً من `startAt` (افتراضياً 100).
  static String nextCode(
    String prefix,
    Iterable<String?> existingCodes, {
    int startAt = defaultStart,
  }) {
    final cleanPrefix = prefix.trim().toUpperCase();
    final pattern = RegExp('^${RegExp.escape(cleanPrefix)}-(\\d+)\$', caseSensitive: false);
    var maxNum = startAt - 1;
    for (final raw in existingCodes) {
      if (raw == null || raw.isEmpty) continue;
      final m = pattern.firstMatch(raw.trim());
      if (m == null) continue;
      final n = int.tryParse(m.group(1)!);
      if (n != null && n > maxNum) maxNum = n;
    }
    return '$cleanPrefix-${maxNum + 1}';
  }

  /// يزيد رقم رمز قائم بواحد (مفيد عند معالجة تعارض رمز فريد أثناء المزامنة).
  static String bumpCode(String currentCode, {int startAt = defaultStart}) {
    final m = RegExp(r'^([A-Za-z]+)-(\d+)$').firstMatch(currentCode.trim());
    if (m == null) return '$importPrefix-$startAt';
    final prefix = m.group(1)!.toUpperCase();
    final numVal = int.tryParse(m.group(2)!) ?? (startAt - 1);
    final next = numVal < startAt ? startAt : numVal + 1;
    return '$prefix-$next';
  }
}
