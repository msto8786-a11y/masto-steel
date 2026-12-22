import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../core/printing/pdf_actions.dart';

/// مولّد نموذج فاتورة مسطو ستيل الرسمي (A4 PDF) والتقارير العربية:
/// - يستخدم خط Cairo TTF العربي المضمّن لتفادي أخطاء خطوط OTF عند الطباعة أو الحفظ.
/// - كحلي داكن #0D2537 + نحاسي #C25A1A + اتجاه RTL + تذييل مخصص لكل مستودع.
class MastoInvoicePdfBuilder {
  MastoInvoicePdfBuilder._();

  static const _navy = PdfColor.fromInt(0xFF0D2537);
  static const _copper = PdfColor.fromInt(0xFFC25A1A);
  static const _gray = PdfColor.fromInt(0xFFF1F3F5);
  static const _border = PdfColor.fromInt(0xFFD5DCE2);
  static const _text = PdfColor.fromInt(0xFF162633);
  static const _muted = PdfColor.fromInt(0xFF526270);

  static Future<Uint8List> buildA4({
    required String invoiceNumber,
    required DateTime createdAt,
    required String customerName,
    required String driverName,
    required String vehicleNumber,
    required double totalWeight,
    required String totalInArabicWords,
    required List<({String material, String spec, String weight})> items,
    required String footerAddress,
    required List<String> footerPhones,
    String footerNote = '',
  }) async {
    final font = await MastoPdfActions.loadArabicFont();

    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: font, bold: font),
    );

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        textDirection: pw.TextDirection.rtl,
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Expanded(
              child: pw.Padding(
                padding: const pw.EdgeInsets.fromLTRB(28, 28, 28, 16),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text('شركة مسطو ستيل', style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: _navy)),
                            pw.Text('لتجارة المعادن', style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, color: _navy)),
                            pw.Text('MASTO STEEL', style: const pw.TextStyle(fontSize: 10, color: _muted)),
                          ],
                        ),
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.center,
                          children: [
                            pw.Text('MASTO STEEL', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: _navy)),
                            pw.Text('COMPANY', style: const pw.TextStyle(fontSize: 8, color: _muted)),
                          ],
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 12),
                    pw.Container(height: 2, color: _copper),
                    pw.SizedBox(height: 14),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('فاتورة رقم: $invoiceNumber', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: _copper)),
                        pw.Text(DateFormat('dd/MM/yyyy - HH:mm:ss').format(createdAt.toLocal()), style: const pw.TextStyle(fontSize: 11, color: _text)),
                      ],
                    ),
                    pw.SizedBox(height: 10),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: pw.BoxDecoration(color: _gray, borderRadius: pw.BorderRadius.circular(5)),
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text('العميل السيد: $customerName', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: _text)),
                          pw.Text('السائق: ${driverName.isEmpty ? '—' : driverName}', style: const pw.TextStyle(fontSize: 11, color: _text)),
                          pw.Text('رقم المركبة: ${vehicleNumber.isEmpty ? '—' : vehicleNumber}', style: const pw.TextStyle(fontSize: 11, color: _text)),
                        ],
                      ),
                    ),
                    pw.SizedBox(height: 18),
                    pw.Table(
                      border: pw.TableBorder.all(color: _border, width: 0.7),
                      columnWidths: {
                        0: const pw.FlexColumnWidth(2),
                        1: const pw.FlexColumnWidth(2),
                        2: const pw.FlexColumnWidth(1.3),
                      },
                      children: [
                        pw.TableRow(
                          decoration: const pw.BoxDecoration(color: _navy),
                          children: ['المادة', 'المواصفات', 'الوزن (كغ)']
                              .map((h) => pw.Padding(
                                    padding: const pw.EdgeInsets.all(10),
                                    child: pw.Text(h, textAlign: pw.TextAlign.center, style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 11)),
                                  ))
                              .toList(),
                        ),
                        ...items.map(
                          (it) => pw.TableRow(
                            children: [
                              pw.Padding(padding: const pw.EdgeInsets.all(9), child: pw.Text(it.material, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11))),
                              pw.Padding(padding: const pw.EdgeInsets.all(9), child: pw.Text(it.spec.isEmpty ? '—' : it.spec, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 11))),
                              pw.Padding(padding: const pw.EdgeInsets.all(9), child: pw.Text(it.weight, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11))),
                            ],
                          ),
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
                            child: pw.Text(
                              'الوزن الإجمالي: ${NumberFormat('#,##0.##').format(totalWeight)} كغ',
                              style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 12),
                            ),
                          ),
                          pw.SizedBox(height: 6),
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                            decoration: pw.BoxDecoration(border: pw.Border.all(color: _border), borderRadius: pw.BorderRadius.circular(4)),
                            child: pw.Text(totalInArabicWords, style: const pw.TextStyle(fontSize: 10, color: _text)),
                          ),
                        ],
                      ),
                    ),
                    pw.Spacer(),
                    pw.Align(
                      alignment: pw.Alignment.centerLeft,
                      child: pw.SizedBox(
                        width: 130,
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
                  pw.Text(footerAddress, style: pw.TextStyle(color: PdfColors.white, fontSize: 10, fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 2),
                  pw.Text(footerPhones.join('  |  '), textDirection: pw.TextDirection.ltr, style: const pw.TextStyle(color: PdfColors.white, fontSize: 9)),
                  if (footerNote.isNotEmpty) ...[
                    pw.SizedBox(height: 2),
                    pw.Text(footerNote, style: const pw.TextStyle(color: PdfColors.grey300, fontSize: 8.5)),
                  ],
                ],
              ),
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
    final font = await MastoPdfActions.loadArabicFont();
    final doc = pw.Document(theme: pw.ThemeData.withFont(base: font, bold: font));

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
                pw.Text('مسطو ستيل — $title', style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, color: _navy)),
                pw.Text(DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now()), style: const pw.TextStyle(fontSize: 9, color: _muted)),
              ],
            ),
            pw.SizedBox(height: 6),
            pw.Container(height: 1.5, color: _copper),
            pw.SizedBox(height: 10),
          ],
        ),
        build: (_) => [
          if (summary != null && summary.trim().isNotEmpty) ...[
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(color: _gray, borderRadius: pw.BorderRadius.circular(4)),
              child: pw.Text(summary, style: const pw.TextStyle(fontSize: 10, color: _text)),
            ),
            pw.SizedBox(height: 12),
          ],
          pw.Table(
            border: pw.TableBorder.all(color: _border, width: 0.6),
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: _navy),
                children: columns
                    .map((c) => pw.Padding(
                          padding: const pw.EdgeInsets.all(6),
                          child: pw.Text(c, textAlign: pw.TextAlign.center, style: pw.TextStyle(color: PdfColors.white, fontSize: 9, fontWeight: pw.FontWeight.bold)),
                        ))
                    .toList(),
              ),
              ...rows.map(
                (r) => pw.TableRow(
                  children: List.generate(
                    columns.length,
                    (idx) => pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Text(idx < r.length ? r[idx] : '', textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 8.5, color: _text)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return doc.save();
  }
}
