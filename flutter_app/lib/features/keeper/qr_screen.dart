import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../core/catalog/steel_catalog.dart';
import '../../core/network/dio_client.dart';
import '../../core/printing/pdf_actions.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_shell.dart';
import '../../core/widgets/movement_details_sheet.dart';
import '../../data/local/app_database.dart' hide Material;

/// شاشة إدارة ومسح وطباعة بطاقات QR (مطابقة لـ `src/routes/_authenticated/qr.tsx`):
/// - قارئ كاميرا مضبوط مع MobileScannerController، تحكم بالفلاش، تبديل الكاميرا، ومعالجة الأذونات والأخطاء.
/// - تطبيع الكود المقروء (سواء كود مباشر أو رابط أو رمز أوفلاين) والبحث محلياً وسحابياً.
/// - طباعة / حفظ / مشاركة ملصق QR بخط Cairo TTF الآمن.
class QrScreen extends StatefulWidget {
  const QrScreen({
    super.key,
    required this.db,
    this.dio,
    this.currentUserId,
    this.currentRole,
  });

  final AppDatabase db;
  final DioClient? dio;
  final String? currentUserId;
  final String? currentRole;

  @override
  State<QrScreen> createState() => _QrScreenState();
}

class _QrScreenState extends State<QrScreen> {
  final _searchCtrl = TextEditingController();
  MobileScannerController? _scannerCtrl;
  bool _scanning = false;
  bool _torchOn = false;
  String _query = '';
  bool _remoteSearching = false;

  @override
  void dispose() {
    _scannerCtrl?.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _toggleScanner() {
    if (_scanning) {
      _scannerCtrl?.stop();
      _scannerCtrl?.dispose();
      _scannerCtrl = null;
      setState(() {
        _scanning = false;
        _torchOn = false;
      });
    } else {
      _scannerCtrl = MobileScannerController(
        detectionSpeed: DetectionSpeed.noDuplicates,
        formats: const [BarcodeFormat.qrCode, BarcodeFormat.code128, BarcodeFormat.code39, BarcodeFormat.ean13],
      );
      setState(() => _scanning = true);
    }
  }

  /// استخراج رمز QR نظيف من أي صيغة (نص مباشر أو رابط أو JSON).
  String _normalizeScannedCode(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final uri = Uri.tryParse(trimmed);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      final qp = uri.queryParameters['code'] ?? uri.queryParameters['qr'] ?? uri.queryParameters['id'];
      if (qp != null && qp.trim().isNotEmpty) return qp.trim().toUpperCase();
      if (uri.pathSegments.isNotEmpty) return uri.pathSegments.last.trim().toUpperCase();
    }
    final mastoMatch = RegExp(r'(M\d+|T\d+|OFF-[A-Z0-9-]+|TR-[A-Z0-9-]+)', caseSensitive: false).firstMatch(trimmed);
    if (mastoMatch != null) return mastoMatch.group(0)!.toUpperCase();
    return trimmed;
  }

  Future<void> _onBarcodeDetected(BarcodeCapture capture) async {
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw != null && raw.trim().isNotEmpty) {
        final code = _normalizeScannedCode(raw);
        if (code.isEmpty) continue;
        _toggleScanner();
        setState(() {
          _query = code;
          _searchCtrl.text = code;
        });
        await _lookupAndOpen(code);
        break;
      }
    }
  }

  Future<void> _lookupAndOpen(String code) async {
    final lower = code.toLowerCase();
    final all = await widget.db.select(widget.db.movements).get();
    final exact = all.where((m) => (m.qrCode ?? '').toLowerCase() == lower).toList();
    if (exact.isNotEmpty) {
      if (mounted) {
        MastoMovementDetailsSheet.show(
          context,
          exact.first,
          db: widget.db,
          dio: widget.dio,
          currentUserId: widget.currentUserId,
          currentRole: widget.currentRole,
        );
      }
      return;
    }

    // بحث احتياطي على السيرفر إذا لم يكن الكود موجوداً في الكاش المحلي
    if (widget.dio != null) {
      setState(() => _remoteSearching = true);
      try {
        String lookupCode = code;
        try {
          final aliasRes = await widget.dio!.rpc('resolve_offline_code', {'p_code': code});
          if (aliasRes.data is Map && aliasRes.data['official_code'] != null) {
            lookupCode = aliasRes.data['official_code'].toString();
            if (mounted) {
              setState(() {
                _query = lookupCode;
                _searchCtrl.text = lookupCode;
              });
            }
          }
        } catch (_) {}

        final res = await widget.dio!.getTable(
          'movements',
          query: {'qr_code': 'ilike.$lookupCode', 'limit': 1},
        );
        final rows = (res.data as List?) ?? [];
        if (rows.isNotEmpty && mounted) {
          final m = rows.first as Map<String, dynamic>;
          final mv = Movement(
            id: m['id'].toString(),
            qrCode: m['qr_code']?.toString(),
            kind: m['kind']?.toString() ?? 'import',
            stockClass: m['stock_class']?.toString() ?? 'standard',
            weight: (m['weight'] as num?)?.toDouble() ?? 0,
            itemCount: (m['item_count'] as num?)?.toInt() ?? 0,
            material: m['material']?.toString() ?? '',
            materialSpec: m['material_spec']?.toString(),
            partyName: m['party_name']?.toString(),
            driverName: m['driver_name']?.toString(),
            vehicleNumber: m['vehicle_number']?.toString(),
            notes: m['notes']?.toString(),
            warehouseId: m['warehouse_id']?.toString(),
            returnOf: m['return_of']?.toString(),
            returnReason: m['return_reason']?.toString(),
            transferId: m['transfer_id']?.toString(),
            invoiceNumber: m['invoice_number']?.toString(),
            rollingJobId: m['rolling_job_id']?.toString(),
            sourceMovementId: m['source_movement_id']?.toString(),
            createdBy: m['created_by']?.toString(),
            createdByName: m['created_by_name']?.toString(),
            imageUrl: m['image_url']?.toString(),
            localImagePath: null,
            verified: m['verified'] == true,
            syncStatus: 'synced',
            createdAt: DateTime.tryParse(m['created_at']?.toString() ?? '') ?? DateTime.now(),
            updatedAt: DateTime.tryParse(m['created_at']?.toString() ?? '') ?? DateTime.now(),
          );
          MastoMovementDetailsSheet.show(
            context,
            mv,
            db: widget.db,
            dio: widget.dio,
            currentUserId: widget.currentUserId,
            currentRole: widget.currentRole,
          );
        }
      } catch (_) {
        // أوفلاين
      } finally {
        if (mounted) setState(() => _remoteSearching = false);
      }
    }
  }

  Future<void> _printQrLabel(Movement m) async {
    final fmt = NumberFormat('#,##0.##');
    await MastoPdfActions.showOptionsSheet(
      context: context,
      title: 'ملصق QR — ${m.qrCode ?? m.material}',
      fileName: 'qr_${m.qrCode ?? m.id.substring(0, 6)}.pdf',
      buildBytes: () async {
        final font = await MastoPdfActions.loadArabicFont();
        final doc = pw.Document(theme: pw.ThemeData.withFont(base: font, bold: font));
        final spec = SteelCatalog.displaySpec(m.material, m.materialSpec);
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
                      if (spec.isNotEmpty) pw.Text(spec, style: const pw.TextStyle(fontSize: 9)),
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
        return doc.save();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.##');
    return MastoAppShell(
      title: 'إدارة ومسح QR',
      subtitle: 'مسح بالكاميرا، بحث فوري، وطباعة/حفظ الملصق',
      extraActions: [
        IconButton(
          tooltip: _scanning ? 'إغلاق الكاميرا' : 'مسح QR بالكاميرا',
          icon: Icon(_scanning ? Icons.close_rounded : Icons.qr_code_scanner_rounded, color: MastoColors.primary),
          onPressed: _toggleScanner,
        ),
      ],
      body: Column(
        children: [
          if (_scanning && _scannerCtrl != null)
            Container(
              height: 250,
              margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: MastoColors.primary, width: 2),
              ),
              child: Stack(
                children: [
                  MobileScanner(
                    controller: _scannerCtrl!,
                    onDetect: _onBarcodeDetected,
                    errorBuilder: (_, error, __) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.videocam_off_rounded, color: MastoColors.danger, size: 36),
                            const SizedBox(height: 8),
                            Text(
                              'تعذّر تشغيل الكاميرا (${error.errorCode.name})\nتأكد من منح صلاحية الكاميرا للتطبيق من إعدادات الهاتف',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 12),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton(
                              onPressed: () {
                                _toggleScanner();
                                _toggleScanner();
                              },
                              child: const Text('إعادة المحاولة'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Container(
                      width: 170,
                      height: 170,
                      decoration: BoxDecoration(
                        border: Border.all(color: MastoColors.primary, width: 2.5),
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 8,
                    left: 8,
                    right: 8,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton.filled(
                          style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white),
                          tooltip: 'الفلاش',
                          onPressed: () async {
                            await _scannerCtrl?.toggleTorch();
                            if (mounted) setState(() => _torchOn = !_torchOn);
                          },
                          icon: Icon(_torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded),
                        ),
                        IconButton.filled(
                          style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white),
                          tooltip: 'تبديل الكاميرا',
                          onPressed: () => _scannerCtrl?.switchCamera(),
                          icon: const Icon(Icons.cameraswitch_rounded),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v),
                    onSubmitted: (v) {
                      if (v.trim().isNotEmpty) _lookupAndOpen(_normalizeScannedCode(v));
                    },
                    decoration: InputDecoration(
                      hintText: 'ابحث برمز QR أو اسم المادة أو المورّد...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _query = '');
                              },
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: MastoColors.primary, foregroundColor: const Color(0xFF14161A)),
                  tooltip: 'مسح باركود / QR',
                  icon: Icon(_scanning ? Icons.close_rounded : Icons.qr_code_scanner_rounded),
                  onPressed: _toggleScanner,
                ),
              ],
            ),
          ),
          if (_remoteSearching) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: StreamBuilder<List<Movement>>(
              stream: widget.db.select(widget.db.movements).watch(),
              builder: (_, snap) {
                final q = _query.trim().toLowerCase();
                final rows = (snap.data ?? []).where((m) {
                  if (m.qrCode == null || m.qrCode!.isEmpty) return false;
                  if (q.isEmpty) return true;
                  return [m.qrCode, m.material, m.materialSpec, m.partyName, m.driverName, m.vehicleNumber]
                      .whereType<String>()
                      .any((v) => v.toLowerCase().contains(q));
                }).toList()
                  ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

                if (rows.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('لا توجد بطاقات QR مطابقة', style: TextStyle(color: context.mastoMutedFg)),
                        if (q.isNotEmpty && widget.dio != null) ...[
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () => _lookupAndOpen(_normalizeScannedCode(_query)),
                            icon: const Icon(Icons.cloud_download_outlined, size: 16),
                            label: const Text('بحث مباشر في السيرفر'),
                          ),
                        ],
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final m = rows[i];
                    final spec = SteelCatalog.displaySpec(m.material, m.materialSpec);
                    return MastoPanel(
                      onTap: () => MastoMovementDetailsSheet.show(
                        context,
                        m,
                        db: widget.db,
                        dio: widget.dio,
                        currentUserId: widget.currentUserId,
                        currentRole: widget.currentRole,
                      ),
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
                                Text(
                                  '${m.material}${spec.isNotEmpty ? ' · $spec' : ''}',
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  '${fmt.format(m.weight)} كغ · ${m.partyName ?? '—'}',
                                  style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'طباعة / حفظ ملصق QR',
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
