import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../printing/pdf_actions.dart';
import '../theme/masto_theme.dart';
import '../../data/local/app_database.dart' hide Material;
import 'masto_shell.dart';

/// نافذة تفاصيل الحركة الكاملة (مطابقة لـ `src/components/MovementDetails.tsx`).
/// تُفتح عند الضغط على أي حركة في السجل، المحاسب، المخزون، QR، المرتجعات، أو الدرفلة.
class MastoMovementDetailsSheet {
  MastoMovementDetailsSheet._();

  static Future<void> show(BuildContext context, Movement m) {
    final fmt = NumberFormat('#,##0.##');
    final isRet = m.returnOf != null && m.returnOf!.isNotEmpty;
    final isScrap = m.stockClass == 'scrap';
    final (badge, color) = isScrap
        ? ('هالك', MastoColors.danger)
        : isRet
            ? ('وارد مرتجع', MastoColors.returnAmber)
            : (m.kind == 'import' ? ('وارد', MastoColors.primary) : ('صادر', MastoColors.accent));

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: context.mastoBorder,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(badge, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 12)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        m.material,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: (m.verified ? MastoColors.success : context.mastoSecondary).withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        m.verified ? 'مؤكدة ✓' : 'غير مؤكدة',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: m.verified ? MastoColors.success : context.mastoMutedFg,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                MastoPanel(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _MetricCol(label: 'الوزن', value: '${fmt.format(m.weight)} كغ', color: MastoColors.primary),
                      if (m.itemCount > 0) _MetricCol(label: 'العدد', value: '${m.itemCount}', color: MastoColors.accent),
                      _MetricCol(
                        label: 'المزامنة',
                        value: m.syncStatus == 'synced' ? 'متزامن' : 'معلّق',
                        color: m.syncStatus == 'synced' ? MastoColors.success : MastoColors.returnAmber,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                MastoPanel(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Column(
                    children: [
                      if ((m.materialSpec ?? '').isNotEmpty) _DetailRow(label: 'المواصفات', value: m.materialSpec!),
                      if ((m.qrCode ?? '').isNotEmpty) _DetailRow(label: 'رمز QR', value: m.qrCode!, copyable: true),
                      _DetailRow(
                        label: m.kind == 'import' ? 'المورّد / الجهة' : 'العميل / المستلم',
                        value: (m.partyName ?? '').isEmpty ? '—' : m.partyName!,
                      ),
                      _DetailRow(label: 'اسم السائق', value: (m.driverName ?? '').isEmpty ? '—' : m.driverName!),
                      _DetailRow(label: 'رقم المركبة', value: (m.vehicleNumber ?? '').isEmpty ? '—' : m.vehicleNumber!),
                      if ((m.invoiceNumber ?? '').isNotEmpty) _DetailRow(label: 'رقم الفاتورة', value: m.invoiceNumber!),
                      if ((m.returnReason ?? '').isNotEmpty) _DetailRow(label: 'سبب المرتجع', value: m.returnReason!),
                      _DetailRow(
                        label: 'التاريخ والوقت',
                        value: DateFormat('dd/MM/yyyy - HH:mm').format(m.createdAt.toLocal()),
                      ),
                      if ((m.notes ?? '').isNotEmpty) _DetailRow(label: 'ملاحظات', value: m.notes!),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    if ((m.qrCode ?? '').isNotEmpty)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: m.qrCode!));
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(content: Text('تم نسخ رمز QR'), duration: Duration(seconds: 1)),
                            );
                          },
                          icon: const Icon(Icons.copy_rounded, size: 18),
                          label: const Text('نسخ QR'),
                        ),
                      ),
                    if ((m.qrCode ?? '').isNotEmpty) const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _printQr(m),
                        icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                        label: const Text('طباعة ملصق QR'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Future<void> _printQr(Movement m) async {
    final fmt = NumberFormat('#,##0.##');
    final safeCode = MastoPdfActions.sanitize(m.qrCode);
    final safeMaterial = MastoPdfActions.sanitize(m.material, fallback: '-');
    final safeSpec = MastoPdfActions.sanitize(m.materialSpec);
    final doc = await MastoPdfActions.createDocument(title: 'QR ${safeCode.isNotEmpty ? safeCode : m.id}');
    doc.addPage(
      pw.Page(
        pageFormat: const PdfPageFormat(100 * PdfPageFormat.mm, 70 * PdfPageFormat.mm, marginAll: 6 * PdfPageFormat.mm),
        textDirection: pw.TextDirection.rtl,
        build: (_) => pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.BarcodeWidget(
              barcode: pw.Barcode.qrCode(),
              data: safeCode.isNotEmpty ? safeCode : m.id,
              width: 90,
              height: 90,
            ),
            pw.SizedBox(width: 10),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                mainAxisAlignment: pw.MainAxisAlignment.center,
                children: [
                  pw.Text('مسطو ستيل', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                  if (safeCode.isNotEmpty)
                    pw.Text(safeCode, textDirection: pw.TextDirection.ltr, style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 4),
                  pw.Text(safeMaterial, style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                  if (safeSpec.isNotEmpty) pw.Text(safeSpec, style: const pw.TextStyle(fontSize: 9)),
                  pw.SizedBox(height: 4),
                  pw.Text('الوزن: ${MastoPdfActions.sanitize(fmt.format(m.weight))} كغ', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }
}

class _MetricCol extends StatelessWidget {
  const _MetricCol({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color)),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value, this.copyable = false});
  final String label;
  final String value;
  final bool copyable;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 108,
            child: Text(label, style: TextStyle(fontSize: 12, color: context.mastoMutedFg, fontWeight: FontWeight.w600)),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
            ),
          ),
          if (copyable)
            InkWell(
              onTap: () {
                Clipboard.setData(ClipboardData(text: value));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تم النسخ'), duration: Duration(seconds: 1)),
                );
              },
              child: const Padding(
                padding: EdgeInsets.only(right: 6),
                child: Icon(Icons.copy_rounded, size: 16, color: MastoColors.primary),
              ),
            ),
        ],
      ),
    );
  }
}
