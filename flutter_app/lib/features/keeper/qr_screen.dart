import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_shell.dart';
import '../../core/widgets/movement_details_sheet.dart';
import '../../data/local/app_database.dart' hide Material;

/// شاشة إدارة ومسح وطباعة بطاقات QR (مطابقة لـ `src/routes/_authenticated/qr.tsx`).
class QrScreen extends StatefulWidget {
  const QrScreen({super.key, required this.db});
  final AppDatabase db;

  @override
  State<QrScreen> createState() => _QrScreenState();
}

class _QrScreenState extends State<QrScreen> {
  final _searchCtrl = TextEditingController();
  bool _scanning = false;
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _printQrLabel(Movement m) async {
    final regularData = await rootBundle.load('assets/fonts/thmanyah-sans-Regular.otf');
    final boldData = await rootBundle.load('assets/fonts/thmanyah-sans-Bold.otf');
    final font = pw.Font.ttf(regularData);
    final fontBold = pw.Font.ttf(boldData);
    final fmt = NumberFormat('#,##0.##');

    final doc = pw.Document(theme: pw.ThemeData.withFont(base: font, bold: fontBold));
    doc.addPage(
      pw.Page(
        pageFormat: const PdfPageFormat(100 * PdfPageFormat.mm, 70 * PdfPageFormat.mm, marginAll: 6 * PdfPageFormat.mm),
        textDirection: pw.TextDirection.rtl,
        build: (_) => pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.BarcodeWidget(
              barcode: pw.Barcode.qrCode(),
              data: m.qrCode ?? m.id,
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
                  pw.Text(m.qrCode ?? '', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 4),
                  pw.Text(m.material, style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                  if ((m.materialSpec ?? '').isNotEmpty) pw.Text(m.materialSpec!, style: const pw.TextStyle(fontSize: 9)),
                  pw.SizedBox(height: 4),
                  pw.Text('الوزن: ${fmt.format(m.weight)} كغ', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                  pw.Text(DateFormat('dd/MM/yyyy').format(m.createdAt.toLocal()), style: const pw.TextStyle(fontSize: 8)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.##');
    return MastoAppShell(
      title: 'إدارة ومسح QR',
      subtitle: 'بحث فوري، مسح بالكاميرا، وطباعة الملصق',
      extraActions: [
        IconButton(
          tooltip: _scanning ? 'إغلاق الكاميرا' : 'مسح QR بالكاميرا',
          icon: Icon(_scanning ? Icons.close_rounded : Icons.qr_code_scanner_rounded, color: MastoColors.primary),
          onPressed: () => setState(() => _scanning = !_scanning),
        ),
      ],
      body: Column(
        children: [
          if (_scanning)
            SizedBox(
              height: 220,
              child: MobileScanner(
                onDetect: (capture) {
                  final code = capture.barcodes.firstOrNull?.rawValue;
                  if (code != null && code.isNotEmpty) {
                    setState(() {
                      _query = code;
                      _searchCtrl.text = code;
                      _scanning = false;
                    });
                  }
                },
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'ابحث برمز QR أو اسم المادة أو المورّد...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.qr_code_scanner_rounded, color: MastoColors.primary),
                  onPressed: () => setState(() => _scanning = !_scanning),
                ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Movement>>(
              stream: widget.db.select(widget.db.movements).watch(),
              builder: (_, snap) {
                final q = _query.trim().toLowerCase();
                final rows = (snap.data ?? []).where((m) {
                  if (m.qrCode == null || m.qrCode!.isEmpty) return false;
                  if (q.isEmpty) return true;
                  return [m.qrCode, m.material, m.partyName, m.driverName, m.vehicleNumber]
                      .whereType<String>()
                      .any((v) => v.toLowerCase().contains(q));
                }).toList();

                if (rows.isEmpty) {
                  return Center(child: Text('لا توجد بطاقات QR مطابقة', style: TextStyle(color: context.mastoMutedFg)));
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final m = rows[i];
                    return MastoPanel(
                      onTap: () => MastoMovementDetailsSheet.show(context, m),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: MastoColors.primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.qr_code_2_rounded, color: MastoColors.primary, size: 26),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(m.qrCode ?? '', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
                                Text('${m.material} · ${m.materialSpec ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                Text('${fmt.format(m.weight)} كغ · ${m.partyName ?? '—'}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'طباعة ملصق QR',
                            onPressed: () => _printQrLabel(m),
                            icon: const Icon(Icons.print_outlined, color: MastoColors.primary),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
