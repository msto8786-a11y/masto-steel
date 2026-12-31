import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../catalog/steel_catalog.dart';
import '../inventory/inventory_math.dart';
import '../printing/pdf_actions.dart';

/// حمولة QR خاصة بالأصناف التي تُدار بالوزن الإجمالي فقط (مجاري، جسور، بروفيل، أنابيب، زوايا، ألواح...).
/// تُرمّز بصيغة ASCII نقية (`MSPEC:<base64url>`) لتعمل بثبات تام مع جميع الطابعات والماسحات رغم النص العربي.
/// ملصق الـ QR يبقى صالحاً بشكل دائم على الرف/الربطة لأنه يعرّف الصنف والمواصفة فقط،
/// وعند الصادر يمسحه الأمين ويدخل الوزن الفعلي من القبان مباشرة (دون عدّ قضبان).
class SpecQrPayload {
  const SpecQrPayload({
    required this.material,
    required this.spec,
    required this.stockClass,
  });

  static const String prefix = 'MSPEC:';

  final String material;
  final String spec;
  final String stockClass;

  String get bucketKey => InventoryMath.bucketKey(material, spec, stockClass);
  String get category => SteelCatalog.inventoryCategory(material, stockClass);
  String get formattedSpec => SteelCatalog.displaySpec(material, spec, stockClass: stockClass);

  String get displayLabel => SteelCatalog.fullShortLabel(material, spec, stockClass: stockClass);

  /// تحويل الصنف والمواصفة إلى نص QR نقي (`MSPEC:...`).
  String encode() {
    final jsonStr = jsonEncode({
      'm': material.trim(),
      's': spec.trim(),
      'c': stockClass.trim().isEmpty ? 'standard' : stockClass.trim(),
    });
    final b64 = base64Url.encode(utf8.encode(jsonStr)).replaceAll('=', '');
    return '$prefix$b64';
  }

  /// إنشاء حمولة QR مباشرة من مجموعة مخزون (`InventoryBucket`).
  factory SpecQrPayload.fromBucket(InventoryBucket bucket) => SpecQrPayload(
        material: bucket.material,
        spec: bucket.spec,
        stockClass: bucket.stockClass,
      );

  /// فك ترميز نص ممسوح إن كان من نوع `MSPEC:...`، وإلا يعيد `null`.
  static SpecQrPayload? tryParse(String raw) {
    final trimmed = raw.trim();
    final idx = trimmed.indexOf(prefix);
    if (idx < 0) return null;
    var encoded = trimmed.substring(idx + prefix.length).trim();
    // إزالة أي نص إضافي بعد فراغ أو سطر جديد
    final ws = encoded.indexOf(RegExp(r'\s'));
    if (ws >= 0) encoded = encoded.substring(0, ws);
    if (encoded.isEmpty) return null;
    try {
      final padded = encoded.padRight((encoded.length + 3) & ~3, '=');
      final decoded = utf8.decode(base64Url.decode(padded));
      final map = jsonDecode(decoded);
      if (map is! Map) return null;
      final m = (map['m'] ?? '').toString().trim();
      if (m.isEmpty) return null;
      final s = (map['s'] ?? '').toString().trim();
      final c = (map['c'] ?? 'standard').toString().trim();
      return SpecQrPayload(
        material: m,
        spec: s,
        stockClass: c.isEmpty ? 'standard' : c,
      );
    } catch (_) {
      return null;
    }
  }
}

/// طباعة / حفظ / مشاركة ملصق QR خاص بصنف ومواصفة (تتبع بالوزن الإجمالي فقط — بدون عدّ قضبان).
class SpecQrPrinter {
  SpecQrPrinter._();

  static Future<void> printLabel(BuildContext context, InventoryBucket bucket) async {
    final payload = SpecQrPayload.fromBucket(bucket);
    final qrData = payload.encode();
    final safeMat = MastoPdfActions.sanitize(bucket.material, fallback: '-');
    final safeSpec = MastoPdfActions.sanitize(
      bucket.formattedSpec.isNotEmpty ? bucket.formattedSpec : bucket.spec,
    );
    final safeCat = MastoPdfActions.sanitize(bucket.category);
    final slug = '${bucket.category}_${bucket.material}'.replaceAll(RegExp(r'[^\w\u0600-\u06FF]+'), '_');

    await MastoPdfActions.showOptionsSheet(
      context: context,
      title: 'ملصق QR صنف — ${bucket.displayLabel}',
      fileName: 'spec_qr_$slug.pdf',
      buildBytes: () async {
        final doc = await MastoPdfActions.createDocument(title: 'QR $safeMat');
        doc.addPage(
          pw.Page(
            pageFormat: const PdfPageFormat(100 * PdfPageFormat.mm, 70 * PdfPageFormat.mm, marginAll: 6 * PdfPageFormat.mm),
            textDirection: pw.TextDirection.rtl,
            build: (_) => pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.BarcodeWidget(
                  barcode: pw.Barcode.qrCode(),
                  data: qrData,
                  width: 92,
                  height: 92,
                ),
                pw.SizedBox(width: 10),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    mainAxisAlignment: pw.MainAxisAlignment.center,
                    children: [
                      pw.Text('مسطو ستيل — بطاقة صنف', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                      pw.SizedBox(height: 4),
                      pw.Text(safeMat, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
                      if (safeCat.isNotEmpty && safeCat != safeMat)
                        pw.Text('التصنيف: $safeCat', style: const pw.TextStyle(fontSize: 9)),
                      if (safeSpec.isNotEmpty) ...[
                        pw.SizedBox(height: 3),
                        pw.Text(safeSpec, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                      ],
                      pw.SizedBox(height: 6),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(width: 0.7),
                          borderRadius: pw.BorderRadius.circular(4),
                        ),
                        child: pw.Text(
                          'التتبع بالوزن الإجمالي (كغ)',
                          style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        'امسح الرمز عند الصادر وأدخل وزن القبان',
                        style: const pw.TextStyle(fontSize: 7.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
        return doc.save();
      },
    );
  }
}
