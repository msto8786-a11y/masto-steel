import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../core/printing/pdf_actions.dart';
import '../../core/utils/arabic_tafqeet.dart';

/// مولّد نموذج فاتورة مسطو ستيل الرسمي (A4 PDF) مطابق 100% للصورة المرجعية:
/// - الشعار الرسمي عالي الدقة (`assets/images/invoice_logo.jpg`) على اليسار.
/// - التضلّعات الهندسية الفاتحة في خلفية الورقة (الزوايا فقط بدون علامة مائية بالوسط).
/// - الزخرفة المائلة بالزاوية اليمنى العلوية مع مسافة مريحة عن «شركة مسطو ستيل».
/// - أيقونة الميزان + تفقيط بالحروف العربية + تذييل كحلي مخصص لكل مستودع.
class MastoInvoicePdfBuilder {
  MastoInvoicePdfBuilder._();

  static const _navy = PdfColor.fromInt(0xFF0D2537);
  static const _copper = PdfColor.fromInt(0xFFC25A1A);
  static const _gray = PdfColor.fromInt(0xFFF1F3F5);
  static const _zebra = PdfColor.fromInt(0xFFF8FAFC);
  static const _border = PdfColor.fromInt(0xFFD5DCE2);
  static const _text = PdfColor.fromInt(0xFF162633);
  static const _muted = PdfColor.fromInt(0xFF526270);

  static const _cornerAccentSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 110 110">
  <polygon points="38,0 110,0 110,72" fill="#0D2537"/>
  <polygon points="8,0 24,0 110,86 110,102" fill="#C25A1A"/>
</svg>
''';

  /// تضلّعات هندسية فاتحة جداً في خلفية الورقة (أعلى اليسار + أسفل اليمين) مطابقة للصورة المرجعية.
  static const _bgTopLeftSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 240 240" fill="none">
  <g stroke="#E5EAEF" stroke-width="1.2">
    <polygon points="0,0 135,0 68,118 0,78"/>
    <polygon points="135,0 230,0 165,92 68,118"/>
    <polygon points="0,78 68,118 28,205 0,180"/>
    <line x1="68" y1="118" x2="185" y2="175"/>
    <line x1="28" y1="205" x2="140" y2="230"/>
    <line x1="0" y1="36" x2="165" y2="92"/>
  </g>
</svg>
''';

  static const _bgBottomRightSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 280 240" fill="none">
  <g stroke="#E5EAEF" stroke-width="1.2">
    <polygon points="280,240 130,240 205,120 280,155"/>
    <polygon points="130,240 20,240 95,155 205,120"/>
    <polygon points="280,155 205,120 245,30 280,55"/>
    <line x1="205" y1="120" x2="85" y2="65"/>
    <line x1="95" y1="155" x2="160" y2="40"/>
    <line x1="280" y1="200" x2="95" y2="155"/>
  </g>
</svg>
''';

  static const _scaleIconSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="#FFFFFF">
  <path d="M12 3a3 3 0 0 0-3 3h-1.2a2 2 0 0 0-1.95 1.56l-2.3 10.2A2.5 2.5 0 0 0 6 20.8h12a2.5 2.5 0 0 0 2.45-3.04l-2.3-10.2A2 2 0 0 0 16.2 6H15a3 3 0 0 0-3-3zm0 2a1 1 0 0 1 1 1h-2a1 1 0 0 1 1-1z"/>
</svg>
''';

  static Future<Uint8List> buildA4({
    required String invoiceNumber,
    required DateTime createdAt,
    required String customerName,
    required String driverName,
    required String vehicleNumber,
    required double totalWeight,
    String? totalInArabicWords,
    required List<({String material, String spec, String weight})> items,
    required String footerAddress,
    required List<String> footerPhones,
    String footerNote = '',
  }) async {
    pw.MemoryImage? logoImg;
    try {
      final data = await rootBundle.load('assets/images/invoice_logo.jpg');
      logoImg = pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      logoImg = null;
    }

    final safeInvoiceNo = MastoPdfActions.sanitize(invoiceNumber, fallback: '-');
    final safeCustomer = MastoPdfActions.sanitize(customerName, fallback: '-');
    final safeDriver = MastoPdfActions.sanitize(driverName, fallback: '-');
    final safeVehicle = MastoPdfActions.sanitize(vehicleNumber, fallback: '-');
    final safeAddress = MastoPdfActions.sanitize(footerAddress);
    final safePhones = footerPhones
        .map((p) => MastoPdfActions.sanitize(p))
        .where((p) => p.isNotEmpty)
        .toList();

    final rawTafqeet = (totalInArabicWords == null ||
            totalInArabicWords.trim().isEmpty ||
            RegExp(r'\d').hasMatch(totalInArabicWords))
        ? ArabicTafqeet.weightInArabicWords(totalWeight)
        : totalInArabicWords;
    final tafqeet = MastoPdfActions.sanitize(rawTafqeet);

    final contactLine = MastoPdfActions.sanitize(
      footerNote.trim().isNotEmpty
          ? footerNote.trim()
          : 'www.masto-steel.com   |   info@masto-steel.com   |   @mastosteelcompany',
    );

    final doc = await MastoPdfActions.createDocument(title: 'Invoice $safeInvoiceNo');

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        textDirection: pw.TextDirection.rtl,
        build: (ctx) => pw.Stack(
          children: [
            // التضلّعات الهندسية الفاتحة في خلفية الورقة (الزوايا فقط)
            pw.Positioned(
              top: 0,
              left: 0,
              child: pw.SvgImage(svg: _bgTopLeftSvg, width: 210, height: 210),
            ),
            pw.Positioned(
              bottom: 58,
              right: 0,
              child: pw.SvgImage(svg: _bgBottomRightSvg, width: 245, height: 210),
            ),
            // الزخرفة المائلة بالزاوية اليمنى العلوية
            pw.Positioned(
              top: 0,
              right: 0,
              child: pw.SvgImage(svg: _cornerAccentSvg, width: 82, height: 82),
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Expanded(
                  child: pw.Padding(
                    padding: const pw.EdgeInsets.fromLTRB(34, 42, 36, 18),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                      children: [
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: pw.CrossAxisAlignment.center,
                          children: [
                            // مسافة واضحة عن الزخرفة المائلة بالزاوية اليمنى العلوية
                            pw.Padding(
                              padding: const pw.EdgeInsets.only(right: 26, top: 6),
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Text('شركة مسطو ستيل', style: pw.TextStyle(fontSize: 23, fontWeight: pw.FontWeight.bold, color: _navy)),
                                  pw.Text('لتجارة المعادن', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: _navy)),
                                  pw.SizedBox(height: 2),
                                  pw.Text('MASTO STEEL', style: const pw.TextStyle(fontSize: 10.5, color: _muted, letterSpacing: 1.2)),
                                ],
                              ),
                            ),
                            if (logoImg != null)
                              pw.Image(logoImg, width: 122, height: 86, fit: pw.BoxFit.contain)
                            else
                              pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.center,
                                children: [
                                  pw.Text('MASTO STEEL', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _navy)),
                                  pw.Text('COMPANY', style: const pw.TextStyle(fontSize: 7.5, color: _muted, letterSpacing: 2.2)),
                                ],
                              ),
                          ],
                        ),
                        pw.SizedBox(height: 14),
                        pw.Container(height: 1.8, color: _copper),
                        pw.SizedBox(height: 14),
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text('مذكرة إخراج رقم: $safeInvoiceNo', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: _copper)),
                            pw.Text(
                              MastoPdfActions.sanitize(DateFormat('dd/MM/yyyy - HH:mm:ss').format(createdAt.toLocal())),
                              textDirection: pw.TextDirection.ltr,
                              style: const pw.TextStyle(fontSize: 11, color: _text),
                            ),
                          ],
                        ),
                        pw.SizedBox(height: 10),
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: pw.BoxDecoration(color: _gray, borderRadius: pw.BorderRadius.circular(5)),
                          child: pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('السيد: $safeCustomer', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: _text)),
                              pw.Text('السائق: $safeDriver', style: const pw.TextStyle(fontSize: 11, color: _text)),
                              pw.Text('رقم المركبة: $safeVehicle', style: const pw.TextStyle(fontSize: 11, color: _text)),
                            ],
                          ),
                        ),
                        pw.SizedBox(height: 18),
                        // ملاحظة RTL: pw.Table يرتّب الأعمدة من اليسار لليمين، لذا نضع (الوزن يساراً | المواصفات بالمنتصف | المادة يميناً)
                        pw.Table(
                          border: pw.TableBorder.all(color: _border, width: 0.7),
                          columnWidths: const {
                            0: pw.FlexColumnWidth(1.3),
                            1: pw.FlexColumnWidth(2.1),
                            2: pw.FlexColumnWidth(1.9),
                          },
                          children: [
                            pw.TableRow(
                              decoration: const pw.BoxDecoration(color: _navy),
                              children: ['الوزن (كغ)', 'المواصفات', 'المادة']
                                  .map((h) => pw.Padding(
                                        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                                        child: pw.Text(h, textAlign: pw.TextAlign.center, style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 11)),
                                      ))
                                  .toList(),
                            ),
                            ...items.asMap().entries.map(
                              (entry) {
                                final it = entry.value;
                                return pw.TableRow(
                                  decoration: entry.key.isOdd ? const pw.BoxDecoration(color: _zebra) : null,
                                  children: [
                                    pw.Padding(
                                      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                      child: pw.Text(MastoPdfActions.sanitize(it.weight, fallback: '0'), textDirection: pw.TextDirection.ltr, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11, color: _navy)),
                                    ),
                                    pw.Padding(
                                      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                      child: pw.Text(MastoPdfActions.sanitize(it.spec, fallback: '-'), textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 10.5, color: _text)),
                                    ),
                                    pw.Padding(
                                      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                      child: pw.Text(MastoPdfActions.sanitize(it.material, fallback: '-'), textAlign: pw.TextAlign.center, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11, color: _text)),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                        pw.SizedBox(height: 18),
                        pw.Align(
                          alignment: pw.Alignment.centerRight,
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Container(
                                padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                                decoration: pw.BoxDecoration(color: _navy, borderRadius: pw.BorderRadius.circular(4)),
                                child: pw.Row(
                                  mainAxisSize: pw.MainAxisSize.min,
                                  children: [
                                    pw.SvgImage(svg: _scaleIconSvg, width: 13, height: 13),
                                    pw.SizedBox(width: 6),
                                    pw.Text(
                                      'الوزن الإجمالي: ${NumberFormat('#,##0.##').format(totalWeight)} كغ',
                                      style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              pw.SizedBox(height: 6),
                              pw.Container(
                                padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                                decoration: pw.BoxDecoration(border: pw.Border.all(color: _border), borderRadius: pw.BorderRadius.circular(4), color: PdfColors.white),
                                child: pw.Text(tafqeet, style: const pw.TextStyle(fontSize: 10.5, color: _text)),
                              ),
                            ],
                          ),
                        ),
                        pw.Spacer(),
                        pw.Align(
                          alignment: pw.Alignment.centerLeft,
                          child: pw.SizedBox(
                            width: 140,
                            child: pw.Column(
                              children: [
                                pw.Container(height: 0.8, color: _border),
                                pw.SizedBox(height: 5),
                                pw.Text('توقيع المستودع', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: _text)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                pw.Container(height: 3.5, color: _copper),
                pw.Container(
                  color: _navy,
                  padding: const pw.EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: pw.Column(
                    children: [
                      pw.Text(safeAddress, style: pw.TextStyle(color: PdfColors.white, fontSize: 10, fontWeight: pw.FontWeight.bold)),
                      pw.SizedBox(height: 3),
                      pw.Text(safePhones.join('   |   '), textDirection: pw.TextDirection.ltr, style: const pw.TextStyle(color: PdfColors.white, fontSize: 9.5)),
                      pw.SizedBox(height: 3),
                      pw.Text(contactLine, textDirection: pw.TextDirection.ltr, style: const pw.TextStyle(color: PdfColors.grey300, fontSize: 8.5)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    return doc.save();
  }

  /// مولّد إيصال استلام / مذكرة إخراج أمانة (A4 PDF) مطابق لتصميم «مذكرة الإخراج» الرسمية:
  /// - يتغيّر العنوان تلقائياً: «مذكرة إخراج أمانة» عند التسليم، أو «إيصال استلام أمانة» قبل الإخراج.
  /// - يحوي جدولاً رسمياً بتفاصيل الأمانة أو الألواح المفردة والهالك + التفقيط العربي + رمز QR.
  /// - يحوي خانات التوقيع الثلاثية: أمين المستودع، السائق (استلام البضاعة)، وصاحب الأمانة/المستلم.
  static Future<Uint8List> buildTrustReceiptA4({
    required String orderCode,
    required String qrData,
    required DateTime createdAt,
    required String ownerName,
    required String statusLabel,
    required bool isDelivered,
    required double totalWeight,
    required double thickness,
    required double width,
    required List<({String item, String spec, String weight})> rows,
    String recipientName = '',
    String outputNotes = '',
    String notes = '',
    String footerAddress = 'سوريا - ريف دمشق - مدينة عدرا الصناعية',
    List<String> footerPhones = const ['+963 944 862 113', '+963 962 551 000', '+963 969 357 763'],
    String footerNote = '',
  }) async {
    pw.MemoryImage? logoImg;
    try {
      final data = await rootBundle.load('assets/images/invoice_logo.jpg');
      logoImg = pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      logoImg = null;
    }

    final safeCode = MastoPdfActions.sanitize(orderCode, fallback: 'محلي');
    final safeQr = MastoPdfActions.sanitize(qrData, fallback: safeCode);
    final safeOwner = MastoPdfActions.sanitize(ownerName, fallback: '-');
    final safeStatus = MastoPdfActions.sanitize(statusLabel, fallback: '-');
    final safeRecipient = MastoPdfActions.sanitize(recipientName, fallback: '-');
    final safeOutputNotes = MastoPdfActions.sanitize(outputNotes);
    final safeNotes = MastoPdfActions.sanitize(notes);
    final safeAddress = MastoPdfActions.sanitize(footerAddress);
    final safePhones = footerPhones
        .map((p) => MastoPdfActions.sanitize(p))
        .where((p) => p.isNotEmpty)
        .toList();

    final tafqeet = MastoPdfActions.sanitize(ArabicTafqeet.weightInArabicWords(totalWeight));
    final contactLine = MastoPdfActions.sanitize(
      footerNote.trim().isNotEmpty
          ? footerNote.trim()
          : 'www.masto-steel.com   |   info@masto-steel.com   |   @mastosteelcompany',
    );
    final docTitle = isDelivered ? 'مذكرة إخراج أمانة رقم: $safeCode' : 'إيصال استلام أمانة رقم: $safeCode';

    final doc = await MastoPdfActions.createDocument(title: 'Trust $safeCode');

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        textDirection: pw.TextDirection.rtl,
        build: (_) => pw.Stack(
          children: [
            pw.Positioned(
              top: 0,
              left: 0,
              child: pw.SvgImage(svg: _bgTopLeftSvg, width: 210, height: 210),
            ),
            pw.Positioned(
              bottom: 58,
              right: 0,
              child: pw.SvgImage(svg: _bgBottomRightSvg, width: 245, height: 210),
            ),
            pw.Positioned(
              top: 0,
              right: 0,
              child: pw.SvgImage(svg: _cornerAccentSvg, width: 82, height: 82),
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Expanded(
                  child: pw.Padding(
                    padding: const pw.EdgeInsets.fromLTRB(34, 42, 36, 18),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                      children: [
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: pw.CrossAxisAlignment.center,
                          children: [
                            pw.Padding(
                              padding: const pw.EdgeInsets.only(right: 26, top: 6),
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Text('شركة مسطو ستيل', style: pw.TextStyle(fontSize: 23, fontWeight: pw.FontWeight.bold, color: _navy)),
                                  pw.Text('لتجارة المعادن', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: _navy)),
                                  pw.SizedBox(height: 2),
                                  pw.Text('MASTO STEEL', style: const pw.TextStyle(fontSize: 10.5, color: _muted, letterSpacing: 1.2)),
                                ],
                              ),
                            ),
                            pw.Row(
                              crossAxisAlignment: pw.CrossAxisAlignment.center,
                              children: [
                                if (logoImg != null)
                                  pw.Image(logoImg, width: 108, height: 76, fit: pw.BoxFit.contain)
                                else
                                  pw.Column(
                                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                                    children: [
                                      pw.Text('MASTO STEEL', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _navy)),
                                      pw.Text('COMPANY', style: const pw.TextStyle(fontSize: 7.5, color: _muted, letterSpacing: 2.2)),
                                    ],
                                  ),
                                pw.SizedBox(width: 10),
                                pw.Container(
                                  padding: const pw.EdgeInsets.all(4),
                                  decoration: pw.BoxDecoration(
                                    color: PdfColors.white,
                                    border: pw.Border.all(color: _border, width: 0.7),
                                    borderRadius: pw.BorderRadius.circular(4),
                                  ),
                                  child: pw.BarcodeWidget(
                                    barcode: pw.Barcode.qrCode(),
                                    data: safeQr,
                                    width: 58,
                                    height: 58,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        pw.SizedBox(height: 14),
                        pw.Container(height: 1.8, color: _copper),
                        pw.SizedBox(height: 14),
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text(docTitle, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: _copper)),
                            pw.Text(
                              MastoPdfActions.sanitize(DateFormat('dd/MM/yyyy - HH:mm:ss').format(createdAt.toLocal())),
                              textDirection: pw.TextDirection.ltr,
                              style: const pw.TextStyle(fontSize: 11, color: _text),
                            ),
                          ],
                        ),
                        pw.SizedBox(height: 10),
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: pw.BoxDecoration(color: _gray, borderRadius: pw.BorderRadius.circular(5)),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                            children: [
                              pw.Row(
                                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                                children: [
                                  pw.Text('السيد: $safeOwner', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: _text)),
                                  pw.Text('الحالة: $safeStatus', style: const pw.TextStyle(fontSize: 10.5, color: _text)),
                                  pw.Text('المستلم: $safeRecipient', style: const pw.TextStyle(fontSize: 10.5, color: _text)),
                                ],
                              ),
                              pw.SizedBox(height: 4),
                              pw.Text(
                                MastoPdfActions.sanitize(
                                  'أمانة تفريد للغير (خارج مخزون الشركة) · الرول الأصلي: سماكة $thickness مم × عرض $width م',
                                ),
                                style: const pw.TextStyle(fontSize: 9.5, color: _muted),
                              ),
                            ],
                          ),
                        ),
                        pw.SizedBox(height: 16),
                        pw.Table(
                          border: pw.TableBorder.all(color: _border, width: 0.7),
                          columnWidths: const {
                            0: pw.FlexColumnWidth(1.3),
                            1: pw.FlexColumnWidth(2.2),
                            2: pw.FlexColumnWidth(1.8),
                          },
                          children: [
                            pw.TableRow(
                              decoration: const pw.BoxDecoration(color: _navy),
                              children: ['الوزن (كغ)', 'المواصفات / التفاصيل', 'المادة / البيان']
                                  .map((h) => pw.Padding(
                                        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                                        child: pw.Text(
                                          h,
                                          textAlign: pw.TextAlign.center,
                                          style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 11),
                                        ),
                                      ))
                                  .toList(),
                            ),
                            ...rows.asMap().entries.map((entry) {
                              final it = entry.value;
                              return pw.TableRow(
                                decoration: entry.key.isOdd ? const pw.BoxDecoration(color: _zebra) : null,
                                children: [
                                  pw.Padding(
                                    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                    child: pw.Text(
                                      MastoPdfActions.sanitize(it.weight, fallback: '0'),
                                      textDirection: pw.TextDirection.ltr,
                                      textAlign: pw.TextAlign.center,
                                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11, color: _navy),
                                    ),
                                  ),
                                  pw.Padding(
                                    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                    child: pw.Text(
                                      MastoPdfActions.sanitize(it.spec, fallback: '-'),
                                      textAlign: pw.TextAlign.center,
                                      style: const pw.TextStyle(fontSize: 10.5, color: _text),
                                    ),
                                  ),
                                  pw.Padding(
                                    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                    child: pw.Text(
                                      MastoPdfActions.sanitize(it.item, fallback: '-'),
                                      textAlign: pw.TextAlign.center,
                                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11, color: _text),
                                    ),
                                  ),
                                ],
                              );
                            }),
                          ],
                        ),
                        if (safeOutputNotes.isNotEmpty || safeNotes.isNotEmpty) ...[
                          pw.SizedBox(height: 12),
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: pw.BoxDecoration(
                              color: _zebra,
                              border: pw.Border.all(color: _border, width: 0.6),
                              borderRadius: pw.BorderRadius.circular(4),
                            ),
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                if (safeOutputNotes.isNotEmpty)
                                  pw.Text('تفاصيل الإخراج: $safeOutputNotes', style: const pw.TextStyle(fontSize: 10, color: _text)),
                                if (safeNotes.isNotEmpty)
                                  pw.Text('ملاحظات: $safeNotes', style: const pw.TextStyle(fontSize: 9.5, color: _muted)),
                              ],
                            ),
                          ),
                        ],
                        pw.SizedBox(height: 16),
                        pw.Align(
                          alignment: pw.Alignment.centerRight,
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Container(
                                padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                                decoration: pw.BoxDecoration(color: _navy, borderRadius: pw.BorderRadius.circular(4)),
                                child: pw.Row(
                                  mainAxisSize: pw.MainAxisSize.min,
                                  children: [
                                    pw.SvgImage(svg: _scaleIconSvg, width: 13, height: 13),
                                    pw.SizedBox(width: 6),
                                    pw.Text(
                                      'الوزن الإجمالي: ${NumberFormat('#,##0.##').format(totalWeight)} كغ',
                                      style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              pw.SizedBox(height: 6),
                              pw.Container(
                                padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                                decoration: pw.BoxDecoration(
                                  border: pw.Border.all(color: _border),
                                  borderRadius: pw.BorderRadius.circular(4),
                                  color: PdfColors.white,
                                ),
                                child: pw.Text(tafqeet, style: const pw.TextStyle(fontSize: 10.5, color: _text)),
                              ),
                            ],
                          ),
                        ),
                        pw.Spacer(),
                        // خانات التوقيع الثلاثية: صاحب الأمانة / السائق (استلام البضاعة) / أمين المستودع
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            for (final sigLabel in const [
                              'توقيع صاحب الأمانة / المستلم',
                              'توقيع السائق (استلام البضاعة)',
                              'توقيع أمين المستودع',
                            ])
                              pw.SizedBox(
                                width: 155,
                                child: pw.Column(
                                  children: [
                                    pw.Container(height: 0.8, color: _border),
                                    pw.SizedBox(height: 5),
                                    pw.Text(
                                      sigLabel,
                                      textAlign: pw.TextAlign.center,
                                      style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: _text),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                pw.Container(height: 3.5, color: _copper),
                pw.Container(
                  color: _navy,
                  padding: const pw.EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: pw.Column(
                    children: [
                      pw.Text(safeAddress, style: pw.TextStyle(color: PdfColors.white, fontSize: 10, fontWeight: pw.FontWeight.bold)),
                      pw.SizedBox(height: 3),
                      pw.Text(safePhones.join('   |   '), textDirection: pw.TextDirection.ltr, style: const pw.TextStyle(color: PdfColors.white, fontSize: 9.5)),
                      pw.SizedBox(height: 3),
                      pw.Text(contactLine, textDirection: pw.TextDirection.ltr, style: const pw.TextStyle(color: PdfColors.grey300, fontSize: 8.5)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    return doc.save();
  }

  /// توليد تقرير جدولي A4 PDF (يُستخدم لتقارير المساعد الذكي والتقارير اليومية).
  static Future<Uint8List> buildTableReport({
    required String title,
    required List<String> columns,
    required List<List<String>> rows,
    String? summary,
  }) async {
    final safeTitle = MastoPdfActions.sanitize(title, fallback: 'تقرير');
    final safeSummary = MastoPdfActions.sanitize(summary);
    final safeColumns = columns.map((c) => MastoPdfActions.sanitize(c, fallback: '-')).toList();
    final safeRows = rows.map((r) => r.map((cell) => MastoPdfActions.sanitize(cell, fallback: '-')).toList()).toList();
    final doc = await MastoPdfActions.createDocument(title: safeTitle);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        textDirection: pw.TextDirection.rtl,
        header: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('مسطو ستيل - $safeTitle', style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, color: _navy)),
                pw.Text(
                  MastoPdfActions.sanitize(DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())),
                  textDirection: pw.TextDirection.ltr,
                  style: const pw.TextStyle(fontSize: 9, color: _muted),
                ),
              ],
            ),
            pw.SizedBox(height: 6),
            pw.Container(height: 1.5, color: _copper),
            pw.SizedBox(height: 10),
          ],
        ),
        footer: (ctx) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('شركة مسطو ستيل لتجارة المعادن', style: const pw.TextStyle(fontSize: 8, color: _muted)),
            pw.Text('صفحة ${ctx.pageNumber} / ${ctx.pagesCount}', style: const pw.TextStyle(fontSize: 8, color: _muted)),
          ],
        ),
        build: (_) {
          // عكس الأعمدة للعرض RTL الحقيقي (العمود الأول على اليمين، والأخير على اليسار)
          final rtlColumns = safeColumns.reversed.toList();
          final colCount = safeColumns.length;
          return [
            if (safeSummary.isNotEmpty) ...[
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(color: _gray, borderRadius: pw.BorderRadius.circular(4)),
                child: pw.Text(safeSummary, style: const pw.TextStyle(fontSize: 10, color: _text)),
              ),
              pw.SizedBox(height: 12),
            ],
            pw.Table(
              border: pw.TableBorder.all(color: _border, width: 0.6),
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: _navy),
                  children: rtlColumns
                      .map((c) => pw.Padding(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 7),
                            child: pw.Text(c, textAlign: pw.TextAlign.center, style: pw.TextStyle(color: PdfColors.white, fontSize: 9, fontWeight: pw.FontWeight.bold)),
                          ))
                      .toList(),
                ),
                ...safeRows.asMap().entries.map(
                  (entry) {
                    final r = entry.value;
                    return pw.TableRow(
                      decoration: entry.key.isOdd ? const pw.BoxDecoration(color: _zebra) : null,
                      children: List.generate(
                        colCount,
                        (visualIdx) {
                          final logicalIdx = colCount - 1 - visualIdx;
                          final val = logicalIdx < r.length ? r[logicalIdx] : '-';
                          return pw.Padding(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 6),
                            child: pw.Text(
                              val,
                              textAlign: pw.TextAlign.center,
                              style: pw.TextStyle(
                                fontSize: 8.5,
                                fontWeight: logicalIdx == 0 ? pw.FontWeight.bold : pw.FontWeight.normal,
                                color: _text,
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              ],
            ),
          ];
        },
      ),
    );

    return doc.save();
  }

  /// توليد تقرير مخزون تفصيلي A4 PDF:
  /// - عند اختيار تصنيف محدد (مثل «مجاري»): يعرض تفاصيل كل مادة ومواصفة ضمن التصنيف (الحركات، الوارد، الصادر، الرصيد بالكغ والطن) مع الإجمالي.
  /// - عند اختيار «الكل»: يعرض المخزون كاملاً مقسّماً حسب التصنيفات مع إجمالي كل تصنيف والإجمالي العام.
  static Future<Uint8List> buildInventoryReport({
    required String selectedCategory,
    required List<
        ({
          String category,
          List<({String material, String spec, int movesCount, double importKg, double exportKg, double balanceKg})> items,
        })> groups,
    String searchQuery = '',
    String dateRangeLabel = '',
  }) async {
    final fmt = NumberFormat('#,##0.##');
    final isSingle = selectedCategory != 'all';
    final safeCategory = MastoPdfActions.sanitize(selectedCategory);
    final reportTitle = isSingle ? 'تقرير مخزون: $safeCategory' : 'تقرير المخزون الكامل';

    double grandImport = 0;
    double grandExport = 0;
    double grandBalance = 0;
    int grandItems = 0;
    for (final g in groups) {
      for (final it in g.items) {
        grandImport += it.importKg;
        grandExport += it.exportKg;
        grandBalance += it.balanceKg;
        grandItems++;
      }
    }

    final filterParts = <String>[
      if (isSingle) 'التصنيف: $safeCategory' else 'التصنيف: الكل (${groups.length} تصنيف)',
      if (dateRangeLabel.trim().isNotEmpty) 'الفترة: ${MastoPdfActions.sanitize(dateRangeLabel)}',
      if (searchQuery.trim().isNotEmpty) 'البحث: ${MastoPdfActions.sanitize(searchQuery)}',
    ];

    final doc = await MastoPdfActions.createDocument(title: reportTitle);

    pw.Widget buildTable(
      List<({String material, String spec, int movesCount, double importKg, double exportKg, double balanceKg})> items, {
      required double totalImport,
      required double totalExport,
      required double totalBalance,
      required String totalLabel,
    }) {
      // ترتيب مرئي من اليمين لليسار: المادة (يمين) | المواصفة | الحركات | وارد | صادر | الرصيد (كغ) | الرصيد (طن) (يسار)
      const rtlHeaders = ['الرصيد (طن)', 'الرصيد (كغ)', 'صادر (كغ)', 'وارد (كغ)', 'الحركات', 'المواصفة', 'المادة'];
      return pw.Table(
        border: pw.TableBorder.all(color: _border, width: 0.6),
        columnWidths: const {
          0: pw.FlexColumnWidth(1.0),
          1: pw.FlexColumnWidth(1.2),
          2: pw.FlexColumnWidth(1.1),
          3: pw.FlexColumnWidth(1.1),
          4: pw.FlexColumnWidth(0.8),
          5: pw.FlexColumnWidth(2.1),
          6: pw.FlexColumnWidth(1.6),
        },
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: _navy),
            children: rtlHeaders
                .map((h) => pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                      child: pw.Text(
                        h,
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(color: PdfColors.white, fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                      ),
                    ))
                .toList(),
          ),
          ...items.asMap().entries.map(
            (entry) {
              final it = entry.value;
              return pw.TableRow(
                decoration: entry.key.isOdd ? const pw.BoxDecoration(color: _zebra) : null,
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(5),
                    child: pw.Text(fmt.format(it.balanceKg / 1000), textDirection: pw.TextDirection.ltr, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 8, color: _muted)),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(5),
                    child: pw.Text(fmt.format(it.balanceKg), textDirection: pw.TextDirection.ltr, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: _navy)),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(5),
                    child: pw.Text(fmt.format(it.exportKg), textDirection: pw.TextDirection.ltr, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 8, color: _text)),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(5),
                    child: pw.Text(fmt.format(it.importKg), textDirection: pw.TextDirection.ltr, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 8, color: _text)),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(5),
                    child: pw.Text('${it.movesCount}', textDirection: pw.TextDirection.ltr, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 8, color: _muted)),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(5),
                    child: pw.Text(MastoPdfActions.sanitize(it.spec, fallback: '-'), textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 8.5, color: _text)),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(5),
                    child: pw.Text(MastoPdfActions.sanitize(it.material, fallback: '-'), textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: _text)),
                  ),
                ],
              );
            },
          ),
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: _gray),
            children: [
              pw.Padding(
                padding: const pw.EdgeInsets.all(6),
                child: pw.Text(fmt.format(totalBalance / 1000), textDirection: pw.TextDirection.ltr, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _copper)),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.all(6),
                child: pw.Text(fmt.format(totalBalance), textDirection: pw.TextDirection.ltr, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: _copper)),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.all(6),
                child: pw.Text(fmt.format(totalExport), textDirection: pw.TextDirection.ltr, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _text)),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.all(6),
                child: pw.Text(fmt.format(totalImport), textDirection: pw.TextDirection.ltr, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _text)),
              ),
              pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('-', textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 8))),
              pw.Padding(
                padding: const pw.EdgeInsets.all(6),
                child: pw.Text('${items.length} صنف', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _muted)),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.all(6),
                child: pw.Text(MastoPdfActions.sanitize(totalLabel), textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: _navy)),
              ),
            ],
          ),
        ],
      );
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(22),
        textDirection: pw.TextDirection.rtl,
        header: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('مسطو ستيل - $reportTitle', style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, color: _navy)),
                pw.Text(
                  MastoPdfActions.sanitize(DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())),
                  textDirection: pw.TextDirection.ltr,
                  style: const pw.TextStyle(fontSize: 9, color: _muted),
                ),
              ],
            ),
            pw.SizedBox(height: 5),
            pw.Container(height: 1.5, color: _copper),
            pw.SizedBox(height: 8),
          ],
        ),
        footer: (ctx) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('شركة مسطو ستيل لتجارة المعادن - الأوزان بالكيلوغرام والطن', style: const pw.TextStyle(fontSize: 8, color: _muted)),
            pw.Text('صفحة ${ctx.pageNumber} / ${ctx.pagesCount}', style: const pw.TextStyle(fontSize: 8, color: _muted)),
          ],
        ),
        build: (_) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(color: _gray, borderRadius: pw.BorderRadius.circular(5)),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(filterParts.join('  |  '), style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: _navy)),
                pw.SizedBox(height: 4),
                pw.Text(
                  MastoPdfActions.sanitize(
                    'إجمالي الأصناف: $grandItems  |  الرصيد الكلي: ${fmt.format(grandBalance)} كغ (${fmt.format(grandBalance / 1000)} طن)  |  وارد: ${fmt.format(grandImport)} كغ  |  صادر: ${fmt.format(grandExport)} كغ',
                  ),
                  style: const pw.TextStyle(fontSize: 9, color: _text),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          for (final g in groups) ...[
            if (!isSingle) ...[
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: pw.BoxDecoration(
                  color: _gray,
                  border: const pw.Border(right: pw.BorderSide(color: _copper, width: 3)),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      '${MastoPdfActions.sanitize(g.category)} (${g.items.length} صنف)',
                      style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: _navy),
                    ),
                    pw.Text(
                      '${fmt.format(g.items.fold<double>(0, (s, x) => s + x.balanceKg))} كغ',
                      style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: _copper),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 4),
            ],
            buildTable(
              g.items,
              totalImport: g.items.fold<double>(0, (s, x) => s + x.importKg),
              totalExport: g.items.fold<double>(0, (s, x) => s + x.exportKg),
              totalBalance: g.items.fold<double>(0, (s, x) => s + x.balanceKg),
              totalLabel: isSingle ? 'الإجمالي' : 'مجموع ${g.category}',
            ),
            pw.SizedBox(height: 12),
          ],
          if (!isSingle && groups.length > 1)
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(color: _navy, borderRadius: pw.BorderRadius.circular(4)),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('الإجمالي العام للمخزون ($grandItems صنف)', style: pw.TextStyle(color: PdfColors.white, fontSize: 10.5, fontWeight: pw.FontWeight.bold)),
                  pw.Text(
                    '${fmt.format(grandBalance)} كغ (${fmt.format(grandBalance / 1000)} طن)',
                    style: pw.TextStyle(color: PdfColors.white, fontSize: 10.5, fontWeight: pw.FontWeight.bold),
                  ),
                ],
              ),
            ),
        ],
      ),
    );

    return doc.save();
  }

  /// توليد ملف PDF لأي رد نصّي من المساعد الذكي.
  static Future<Uint8List> buildTextDocument({
    required String title,
    required String body,
  }) async {
    final safeTitle = MastoPdfActions.sanitize(title, fallback: 'تقرير المساعد الذكي');
    final safeBody = MastoPdfActions.sanitize(body, fallback: '-');
    final doc = await MastoPdfActions.createDocument(title: safeTitle);
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(26),
        textDirection: pw.TextDirection.rtl,
        header: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('مسطو ستيل - $safeTitle', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: _navy)),
                pw.Text(
                  MastoPdfActions.sanitize(DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())),
                  textDirection: pw.TextDirection.ltr,
                  style: const pw.TextStyle(fontSize: 9, color: _muted),
                ),
              ],
            ),
            pw.SizedBox(height: 6),
            pw.Container(height: 1.5, color: _copper),
            pw.SizedBox(height: 12),
          ],
        ),
        build: (_) => safeBody
            .split('\n')
            .map((line) => pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 5),
                  child: pw.Text(line.trim().isEmpty ? ' ' : line, style: const pw.TextStyle(fontSize: 11, color: _text, lineSpacing: 3)),
                ))
            .toList(),
      ),
    );
    return doc.save();
  }
}
