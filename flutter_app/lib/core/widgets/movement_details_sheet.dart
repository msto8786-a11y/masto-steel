import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../catalog/steel_catalog.dart';
import '../network/dio_client.dart';
import '../printing/pdf_actions.dart';
import '../theme/masto_theme.dart';
import '../../data/local/app_database.dart' hide Material;
import 'masto_shell.dart';

const _keeperEditWindowMinutes = 30;

/// نافذة تفاصيل الحركة الكاملة (مطابقة لـ `src/components/MovementDetails.tsx`):
/// - تعرض تفاصيل الحركة، المواصفات المنسّقة، وصورة الوزن مع فتح بالحجم الكامل.
/// - تدعم طباعة/حفظ/مشاركة ملصق QR بخط Cairo TTF الآمن (`MastoPdfActions`).
/// - تتيح لأمين المستودع تعديل إدخالاته خلال مهلة 30 دقيقة فقط من وقت الإنشاء (مع التحقق السيرفري).
class MastoMovementDetailsSheet {
  MastoMovementDetailsSheet._();

  static Future<void> show(
    BuildContext context,
    Movement m, {
    AppDatabase? db,
    DioClient? dio,
    String? currentUserId,
    String? currentRole,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _MovementDetailsBody(
        initial: m,
        db: db,
        dio: dio,
        currentUserId: currentUserId,
        currentRole: currentRole,
      ),
    );
  }
}

class _MovementDetailsBody extends StatefulWidget {
  const _MovementDetailsBody({
    required this.initial,
    this.db,
    this.dio,
    this.currentUserId,
    this.currentRole,
  });

  final Movement initial;
  final AppDatabase? db;
  final DioClient? dio;
  final String? currentUserId;
  final String? currentRole;

  @override
  State<_MovementDetailsBody> createState() => _MovementDetailsBodyState();
}

class _MovementDetailsBodyState extends State<_MovementDetailsBody> {
  late Movement _m;
  Future<String?>? _signedPhotoFuture;

  @override
  void initState() {
    super.initState();
    _m = widget.initial;
    if ((_m.localImagePath == null || !File(_m.localImagePath!).existsSync()) &&
        (_m.imageUrl ?? '').isNotEmpty &&
        widget.dio != null) {
      _signedPhotoFuture = widget.dio!.createSignedUrl(_m.imageUrl!);
    }
  }

  bool get _isImmutable =>
      _m.verified ||
      (_m.invoiceNumber ?? '').isNotEmpty ||
      (_m.rollingJobId ?? '').isNotEmpty ||
      _m.stockClass == 'scrap';

  int get _remainingMinutes {
    final diffSec = DateTime.now().toUtc().difference(_m.createdAt.toUtc()).inSeconds;
    final remSec = (_keeperEditWindowMinutes * 60) - diffSec;
    if (remSec <= 0) return 0;
    return (remSec / 60).ceil();
  }

  bool get _isOwner =>
      widget.currentUserId != null &&
      widget.currentUserId!.isNotEmpty &&
      _m.createdBy == widget.currentUserId;

  bool get _canEdit {
    if (_isImmutable || widget.db == null) return false;
    if (widget.currentRole == 'admin') return true;
    if (widget.currentRole == 'keeper' && _isOwner && _remainingMinutes > 0) return true;
    return false;
  }

  bool get _showExpiredBanner =>
      !_isImmutable &&
      widget.currentRole == 'keeper' &&
      _isOwner &&
      _remainingMinutes == 0;

  void _openFullImage({File? file, String? url}) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.7,
                maxScale: 5,
                child: file != null
                    ? Image.file(file, fit: BoxFit.contain)
                    : Image.network(url!, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 40,
              right: 16,
              child: IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openEditDialog() async {
    final weightCtrl = TextEditingController(text: _m.weight.toString());
    final materialCtrl = TextEditingController(text: _m.material);
    final specCtrl = TextEditingController(text: _m.materialSpec ?? '');
    final partyCtrl = TextEditingController(text: _m.partyName ?? '');
    final driverCtrl = TextEditingController(text: _m.driverName ?? '');
    final vehicleCtrl = TextEditingController(text: _m.vehicleNumber ?? '');
    final notesCtrl = TextEditingController(text: _m.notes ?? '');
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.currentRole == 'keeper'
                      ? 'تعديل بيانات الحركة (متبقي $_remainingMinutes دقيقة)'
                      : 'تعديل بيانات الحركة',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: weightCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'الوزن (كغ) *'),
                ),
                const SizedBox(height: 10),
                TextField(controller: materialCtrl, decoration: const InputDecoration(labelText: 'المادة *')),
                const SizedBox(height: 10),
                TextField(controller: specCtrl, decoration: const InputDecoration(labelText: 'المواصفة')),
                const SizedBox(height: 10),
                TextField(
                  controller: partyCtrl,
                  decoration: InputDecoration(labelText: _m.kind == 'import' ? 'اسم المورّد' : 'اسم العميل'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: driverCtrl, decoration: const InputDecoration(labelText: 'السائق'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: vehicleCtrl, decoration: const InputDecoration(labelText: 'المركبة'))),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(controller: notesCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'ملاحظات')),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: saving
                      ? null
                      : () async {
                          final newWeight = double.tryParse(weightCtrl.text.trim()) ?? 0;
                          final newMat = materialCtrl.text.trim();
                          if (newWeight <= 0 || newMat.isEmpty) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(content: Text('أدخل وزناً ومادة صحيحين'), backgroundColor: MastoColors.danger),
                            );
                            return;
                          }
                          if (widget.currentRole == 'keeper' && _remainingMinutes <= 0) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(content: Text('انتهت مهلة التعديل (30 دقيقة)'), backgroundColor: MastoColors.danger),
                            );
                            return;
                          }

                          setSheet(() => saving = true);
                          try {
                            final newSpec = specCtrl.text.trim().isEmpty ? null : specCtrl.text.trim();
                            final newParty = partyCtrl.text.trim().isEmpty ? null : partyCtrl.text.trim();
                            final newDriver = driverCtrl.text.trim().isEmpty ? null : driverCtrl.text.trim();
                            final newVehicle = vehicleCtrl.text.trim().isEmpty ? null : vehicleCtrl.text.trim();
                            final newNotes = notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim();

                            if (_m.syncStatus == 'synced') {
                              if (widget.dio == null) throw Exception('لا يوجد اتصال بالسيرفر لتعديل حركة مزامنة');
                              final res = await widget.dio!.webPost('/api/mobile/keeper-edit-movement', {
                                'id': _m.id,
                                'weight': newWeight,
                                'material': newMat,
                                'material_spec': newSpec,
                                'party_name': newParty,
                                'driver_name': newDriver,
                                'vehicle_number': newVehicle,
                                'notes': newNotes,
                              });
                              if (res.data is Map && res.data['ok'] == false) {
                                throw Exception(res.data['error']?.toString() ?? 'تعذر التعديل');
                              }
                            } else {
                              // حركة محلية لم تُرفع بعد: نحدّث payload في طابور المزامنة أيضاً
                              final qRow = await (widget.db!.select(widget.db!.syncQueue)
                                    ..where((t) => t.id.equals(_m.id)))
                                  .getSingleOrNull();
                              if (qRow != null) {
                                final payload = Map<String, dynamic>.from(jsonDecode(qRow.payloadJson) as Map);
                                payload['weight'] = newWeight;
                                payload['material'] = newMat;
                                payload['material_spec'] = newSpec;
                                payload['party_name'] = newParty;
                                payload['driver_name'] = newDriver;
                                payload['vehicle_number'] = newVehicle;
                                payload['notes'] = newNotes;
                                await (widget.db!.update(widget.db!.syncQueue)..where((t) => t.id.equals(_m.id))).write(
                                  SyncQueueCompanion(
                                    payloadJson: Value(jsonEncode(payload)),
                                    updatedAt: Value(DateTime.now().toUtc()),
                                  ),
                                );
                              }
                            }

                            await (widget.db!.update(widget.db!.movements)..where((t) => t.id.equals(_m.id))).write(
                              MovementsCompanion(
                                weight: Value(newWeight),
                                material: Value(newMat),
                                materialSpec: Value(newSpec),
                                partyName: Value(newParty),
                                driverName: Value(newDriver),
                                vehicleNumber: Value(newVehicle),
                                notes: Value(newNotes),
                                updatedAt: Value(DateTime.now().toUtc()),
                              ),
                            );

                            final updated = await (widget.db!.select(widget.db!.movements)
                                  ..where((t) => t.id.equals(_m.id)))
                                .getSingleOrNull();
                            if (updated != null && mounted) {
                              setState(() => _m = updated);
                            }
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('تم تعديل بيانات الحركة بنجاح'), backgroundColor: MastoColors.success),
                              );
                            }
                          } catch (e) {
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(content: Text(DioClient.formatError(e)), backgroundColor: MastoColors.danger),
                              );
                            }
                          } finally {
                            if (ctx.mounted) setSheet(() => saving = false);
                          }
                        },
                  icon: saving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.save_rounded),
                  label: const Text('حفظ التعديل'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    weightCtrl.dispose();
    materialCtrl.dispose();
    specCtrl.dispose();
    partyCtrl.dispose();
    driverCtrl.dispose();
    vehicleCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _printQr() async {
    final fmt = NumberFormat('#,##0.##');
    final safeCode = MastoPdfActions.sanitize(_m.qrCode);
    final shortTitle = SteelCatalog.shortMaterialTitle(
      _m.material,
      _m.materialSpec,
      stockClass: _m.stockClass,
      isRolled: (_m.rollingJobId ?? '').isNotEmpty,
    );
    final safeMaterial = MastoPdfActions.sanitize(shortTitle, fallback: '-');
    final safeSpec = MastoPdfActions.sanitize(
      SteelCatalog.dimensionsOnlySpec(_m.material, _m.materialSpec, stockClass: _m.stockClass),
    );
    await MastoPdfActions.showOptionsSheet(
      context: context,
      title: 'ملصق QR — ${_m.qrCode ?? shortTitle}',
      fileName: 'qr_${_m.qrCode ?? _m.id.substring(0, 6)}.pdf',
      buildBytes: () async {
        final doc = await MastoPdfActions.createDocument(title: 'QR ${safeCode.isNotEmpty ? safeCode : _m.id}');
        doc.addPage(
          pw.Page(
            pageFormat: const PdfPageFormat(100 * PdfPageFormat.mm, 70 * PdfPageFormat.mm, marginAll: 6 * PdfPageFormat.mm),
            textDirection: pw.TextDirection.rtl,
            build: (_) => pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.BarcodeWidget(
                  barcode: pw.Barcode.qrCode(),
                  data: safeCode.isNotEmpty ? safeCode : _m.id,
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
                      pw.Text('الوزن: ${MastoPdfActions.sanitize(fmt.format(_m.weight))} كغ', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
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

  Widget _buildWeightPhotoSection() {
    final localFile = (_m.localImagePath ?? '').isNotEmpty && File(_m.localImagePath!).existsSync()
        ? File(_m.localImagePath!)
        : null;
    if (localFile != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: MastoPanel(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('صورة الوزن (اضغط للتكبير)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: () => _openFullImage(file: localFile),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.file(localFile, height: 150, width: double.infinity, fit: BoxFit.cover),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_signedPhotoFuture != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: FutureBuilder<String?>(
          future: _signedPhotoFuture,
          builder: (_, snap) {
            final url = snap.data;
            if (snap.connectionState == ConnectionState.waiting) {
              return const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator(strokeWidth: 2)));
            }
            if (url == null || url.isEmpty) return const SizedBox.shrink();
            return MastoPanel(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('صورة الوزن (اضغط للتكبير)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: () => _openFullImage(url: url),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.network(url, height: 150, width: double.infinity, fit: BoxFit.cover),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    }
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.##');
    final isRet = _m.returnOf != null && _m.returnOf!.isNotEmpty;
    final isScrap = _m.stockClass == 'scrap';
    final (badge, color) = isScrap
        ? ('هالك', MastoColors.danger)
        : isRet
            ? ('وارد مرتجع', MastoColors.returnAmber)
            : (_m.kind == 'import' ? ('وارد', MastoColors.primary) : ('صادر', MastoColors.accent));
    final shortTitle = SteelCatalog.shortMaterialTitle(
      _m.material,
      _m.materialSpec,
      stockClass: _m.stockClass,
      isRolled: (_m.rollingJobId ?? '').isNotEmpty,
    );
    final formattedSpec = SteelCatalog.dimensionsOnlySpec(_m.material, _m.materialSpec, stockClass: _m.stockClass);

    return SafeArea(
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
                  decoration: BoxDecoration(color: context.mastoBorder, borderRadius: BorderRadius.circular(4)),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)),
                    child: Text(badge, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 12)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(shortTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900), overflow: TextOverflow.ellipsis),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: (_m.verified ? MastoColors.success : context.mastoSecondary).withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _m.verified ? 'مؤكدة ✓' : 'غير مؤكدة',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: _m.verified ? MastoColors.success : context.mastoMutedFg,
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
                    _MetricCol(label: 'الوزن', value: '${fmt.format(_m.weight)} كغ', color: MastoColors.primary),
                    if (_m.itemCount > 0) _MetricCol(label: 'العدد', value: '${_m.itemCount}', color: MastoColors.accent),
                    _MetricCol(
                      label: 'المزامنة',
                      value: _m.syncStatus == 'synced' ? 'متزامن' : 'معلّق',
                      color: _m.syncStatus == 'synced' ? MastoColors.success : MastoColors.returnAmber,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              MastoPanel(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Column(
                  children: [
                    if (formattedSpec.isNotEmpty) _DetailRow(label: 'المواصفات', value: formattedSpec),
                    if ((_m.qrCode ?? '').isNotEmpty) _DetailRow(label: 'رمز QR', value: _m.qrCode!, copyable: true),
                    _DetailRow(
                      label: _m.kind == 'import' ? 'المورّد / الجهة' : 'العميل / المستلم',
                      value: (_m.partyName ?? '').isEmpty ? '—' : _m.partyName!,
                    ),
                    _DetailRow(label: 'اسم السائق', value: (_m.driverName ?? '').isEmpty ? '—' : _m.driverName!),
                    _DetailRow(label: 'رقم المركبة', value: (_m.vehicleNumber ?? '').isEmpty ? '—' : _m.vehicleNumber!),
                    if ((_m.invoiceNumber ?? '').isNotEmpty) _DetailRow(label: 'رقم الفاتورة', value: _m.invoiceNumber!),
                    if ((_m.returnReason ?? '').isNotEmpty) _DetailRow(label: 'سبب المرتجع', value: _m.returnReason!),
                    if ((_m.createdByName ?? '').isNotEmpty) _DetailRow(label: 'مسجل الحركة', value: _m.createdByName!),
                    _DetailRow(
                      label: 'التاريخ والوقت',
                      value: DateFormat('dd/MM/yyyy - HH:mm').format(_m.createdAt.toLocal()),
                    ),
                    if ((_m.notes ?? '').isNotEmpty) _DetailRow(label: 'ملاحظات', value: _m.notes!),
                  ],
                ),
              ),
              _buildWeightPhotoSection(),
              if (_canEdit) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: MastoColors.primary,
                    side: const BorderSide(color: MastoColors.primary),
                  ),
                  onPressed: _openEditDialog,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(
                    widget.currentRole == 'keeper'
                        ? 'تعديل البيانات (متبقي $_remainingMinutes دقيقة)'
                        : 'تعديل بيانات الحركة',
                  ),
                ),
              ] else if (_showExpiredBanner) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: context.mastoSecondary.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.lock_clock_outlined, size: 16, color: context.mastoMutedFg),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'انتهت مهلة التعديل (30 دقيقة) — لتعديل هذه الحركة راجع المعدّل أو الإدارة.',
                          style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  if ((_m.qrCode ?? '').isNotEmpty)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: _m.qrCode!));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('تم نسخ رمز QR'), duration: Duration(seconds: 1)),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: const Text('نسخ QR'),
                      ),
                    ),
                  if ((_m.qrCode ?? '').isNotEmpty) const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _printQr,
                      icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                      label: const Text('طباعة / حفظ QR'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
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
            child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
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
