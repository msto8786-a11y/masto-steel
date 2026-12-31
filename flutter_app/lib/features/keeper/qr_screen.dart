import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../core/catalog/steel_catalog.dart';
import '../../core/inventory/inventory_math.dart';
import '../../core/inventory/movement_log.dart';
import '../../core/network/dio_client.dart';
import '../../core/printing/pdf_actions.dart';
import '../../core/qr/spec_qr.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_qr_scanner.dart';
import '../../core/widgets/masto_shell.dart';
import '../../core/widgets/movement_details_sheet.dart';
import '../../data/local/app_database.dart' hide Material;

/// شاشة إدارة ومسح وطباعة بطاقات QR:
/// 1) تبويب «QR الأصناف (بالوزن الإجمالي)»: لطباعة ملصق QR ثابت للمجاري والجسور والبروفيل والأنابيب والألواح وغيرها
///    يعرّف الصنف والمواصفة فقط، وعند المسح يعرض الرصيد المتوفر بالكيلوغرام (بدون عدّ قضبان).
/// 2) تبويب «بطاقات الرولات والحركات»: لطباعة ومسح بطاقات الرولات والحركات الفردية (`R-100`, `IN-100`, ...).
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
  bool _scanning = false;
  String _query = '';
  bool _remoteSearching = false;
  String _tab = 'specs'; // specs (الأصناف بالوزن الإجمالي) | movements (الرولات والحركات)

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _toggleScanner() {
    setState(() => _scanning = !_scanning);
  }

  /// استخراج رمز QR نظيف من أي صيغة (Spec QR، كود مباشر، أو رابط).
  String _normalizeScannedCode(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final specQr = SpecQrPayload.tryParse(trimmed);
    if (specQr != null) return specQr.encode();

    final uri = Uri.tryParse(trimmed);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      final qp = uri.queryParameters['code'] ?? uri.queryParameters['qr'] ?? uri.queryParameters['id'];
      if (qp != null && qp.trim().isNotEmpty) return qp.trim().toUpperCase();
      if (uri.pathSegments.isNotEmpty) return uri.pathSegments.last.trim().toUpperCase();
    }
    final mastoMatch = RegExp(
      r'(R-\d+|SH-\d+|IN-\d+|OUT-\d+|RET-\d+|TR-[A-Z0-9-]+|M\d+|T\d+|OFF-[A-Z0-9-]+)',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (mastoMatch != null) return mastoMatch.group(0)!.toUpperCase();
    return trimmed;
  }

  Future<void> _onRawCodeDetected(String raw) async {
    final code = _normalizeScannedCode(raw);
    if (code.isEmpty) return;
    final specQr = SpecQrPayload.tryParse(code);
    setState(() {
      _scanning = false;
      if (specQr != null) {
        _tab = 'specs';
        _query = specQr.material;
        _searchCtrl.text = specQr.material;
      } else {
        _query = code;
        _searchCtrl.text = code;
      }
    });
    await _lookupAndOpen(code);
  }

  void _showSpecBalanceSheet(SpecQrPayload specQr, List<Movement> allMovements) {
    final fmt = NumberFormat('#,##0.##');
    final buckets = InventoryMath.groupInventory(allMovements, positiveOnly: false);
    final match = buckets.where((b) => b.key == specQr.bucketKey).firstOrNull;
    final balanceKg = match != null && match.balance > 0 ? match.balance : 0.0;
    final printableBucket = match ??
        InventoryBucket(
          key: specQr.bucketKey,
          category: specQr.category,
          material: specQr.material,
          spec: specQr.spec,
          stockClass: specQr.stockClass,
          balance: balanceKg,
          inWeight: 0,
          outWeight: 0,
          movements: const [],
        );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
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
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(specQr.category, style: TextStyle(fontSize: 11, color: context.mastoMutedFg, fontWeight: FontWeight.w700)),
                        Text(specQr.displayLabel, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: MastoColors.primary)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              MastoPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('الرصيد الإجمالي المتوفر حالياً:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                        Text(
                          '${fmt.format(balanceKg)} كغ',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: balanceKg > 0 ? MastoColors.primary : MastoColors.danger,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'هذا الرمز خاص بالصنف والمواصفة بالوزن الإجمالي فقط (بدون عدّ قضبان). عند الصادر امسحه وأدخل الوزن الفعلي من القبان.',
                      style: TextStyle(fontSize: 11.5, color: context.mastoMutedFg),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  SpecQrPrinter.printLabel(context, printableBucket);
                },
                icon: const Icon(Icons.print_outlined),
                label: const Text('طباعة / حفظ ملصق QR الصنف'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _lookupAndOpen(String code) async {
    final all = await widget.db.select(widget.db.movements).get();

    // 1) إذا كان الرمز من نوع QR الأصناف (مجاري، جسور، بروفيل، ألواح...)
    final specQr = SpecQrPayload.tryParse(code);
    if (specQr != null) {
      if (mounted) _showSpecBalanceSheet(specQr, all);
      return;
    }

    // 2) البحث في بطاقات الرولات والحركات الفردية محلياً
    final lower = code.toLowerCase();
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

    // 3) بحث احتياطي على السيرفر إذا لم يكن الكود موجوداً في الكاش المحلي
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
            ownership: m['ownership']?.toString() ?? 'owned',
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
            verifiedAt: DateTime.tryParse(m['verified_at']?.toString() ?? ''),
            verifiedByName: m['verified_by_name']?.toString(),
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
        final safeCode = MastoPdfActions.sanitize(m.qrCode);
        final safeMaterial = MastoPdfActions.sanitize(m.material, fallback: '-');
        final spec = MastoPdfActions.sanitize(SteelCatalog.displaySpec(m.material, m.materialSpec, stockClass: m.stockClass));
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
                      if (spec.isNotEmpty) pw.Text(spec, style: const pw.TextStyle(fontSize: 9)),
                      pw.SizedBox(height: 4),
                      pw.Text('الوزن: ${MastoPdfActions.sanitize(fmt.format(m.weight))} كغ', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                      pw.Text(
                        MastoPdfActions.sanitize(DateFormat('dd/MM/yyyy').format(m.createdAt.toLocal())),
                        textDirection: pw.TextDirection.ltr,
                        style: const pw.TextStyle(fontSize: 8),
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

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.##');
    return MastoAppShell(
      title: 'إدارة ومسح QR',
      subtitle: 'QR الأصناف (بالوزن الإجمالي) + بطاقات الرولات',
      extraActions: [
        IconButton(
          tooltip: _scanning ? 'إغلاق الكاميرا' : 'مسح QR بالكاميرا',
          icon: Icon(_scanning ? Icons.close_rounded : Icons.qr_code_scanner_rounded, color: MastoColors.primary),
          onPressed: _toggleScanner,
        ),
      ],
      body: Column(
        children: [
          if (_scanning)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: MastoQrScannerView(
                height: 250,
                onDetect: _onRawCodeDetected,
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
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
                      hintText: _tab == 'specs'
                          ? 'ابحث بالصنف أو المواصفة (مجاري، جسور، بروفيل...)'
                          : 'ابحث برمز QR أو اسم المادة أو المورّد...',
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
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('QR الأصناف (بالوزن)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800))),
                    selected: _tab == 'specs',
                    onSelected: (_) => setState(() => _tab = 'specs'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('بطاقات الرولات والحركات', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800))),
                    selected: _tab == 'movements',
                    onSelected: (_) => setState(() => _tab = 'movements'),
                  ),
                ),
              ],
            ),
          ),
          if (_remoteSearching) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: StreamBuilder<List<Movement>>(
              stream: widget.db.select(widget.db.movements).watch(),
              builder: (_, snap) {
                final allMoves = snap.data ?? const <Movement>[];
                final q = _query.trim().toLowerCase();

                if (_tab == 'specs') {
                  final specBuckets = InventoryMath.groupInventory(
                    allMoves,
                    query: _query,
                    positiveOnly: true,
                  ).where((b) => b.category != SteelCatalog.coilCategory).toList();

                  if (specBuckets.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          'لا توجد أصناف (مجاري، جسور، بروفيل، ألواح...) متوفرة لطباعة QR الصنف',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: context.mastoMutedFg),
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                    itemCount: specBuckets.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final b = specBuckets[i];
                      return MastoPanel(
                        onTap: () => _showSpecBalanceSheet(SpecQrPayload.fromBucket(b), allMoves),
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
                                  Text(
                                    b.category,
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: MastoColors.primary),
                                  ),
                                  Text(
                                    b.displayLabel,
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    'الإجمالي المتوفر: ${fmt.format(b.balance)} كغ (بالوزن فقط)',
                                    style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'طباعة / حفظ QR الصنف',
                              onPressed: () => SpecQrPrinter.printLabel(context, b),
                              icon: const Icon(Icons.print_outlined, color: MastoColors.primary),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                }

                final rows = allMoves.where((m) {
                  if (isScrapMovement(m)) return false;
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
                    final spec = SteelCatalog.displaySpec(m.material, m.materialSpec, stockClass: m.stockClass);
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
