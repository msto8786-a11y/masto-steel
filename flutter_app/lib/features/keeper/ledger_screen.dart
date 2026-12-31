import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../core/catalog/steel_catalog.dart';
import '../../core/export/excel_exporter.dart';
import '../../core/network/dio_client.dart';
import '../../core/inventory/movement_log.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/date_range_filter.dart';
import '../../core/widgets/masto_shell.dart';
import '../../core/widgets/movement_details_sheet.dart';
import '../../data/local/app_database.dart';
import '../../data/repositories/masto_repositories.dart';

/// شاشة سجل الحركات (Offline-First) + ميزة «إرفاق» الصور للواردات.
/// تقرأ من قاعدة بيانات Drift المحلية فوراً وتدعم البحث، الفلترة، وتحديد الحركات.
class LedgerScreen extends StatefulWidget {
  const LedgerScreen({
    super.key,
    required this.warehouseId,
    required this.movementRepo,
    required this.attachmentRepo,
    this.onCreateInvoiceFromExports,
    this.dio,
    this.currentUserId,
    this.currentRole,
  });

  final String warehouseId;
  final MovementRepository movementRepo;
  final AttachmentRepository attachmentRepo;
  final void Function(List<Movement> selectedExports)? onCreateInvoiceFromExports;
  final DioClient? dio;
  final String? currentUserId;
  final String? currentRole;

  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends State<LedgerScreen> {
  final _searchCtrl = TextEditingController();
  final _picker = ImagePicker();
  String _typeFilter = 'all'; // all | import | export | return
  String _categoryFilter = 'all';
  String _verifyFilter = 'all'; // all | verified | unverified
  MastoDateRange _dateRange = const MastoDateRange();
  String _query = '';
  final Set<String> _pickedIds = {};
  String? _pickMode; // import | export

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _clearPick() {
    setState(() {
      _pickedIds.clear();
      _pickMode = null;
    });
  }

  void _togglePick(Movement m) {
    final isExp = m.kind == 'export';
    final canInvoice = isExp && (m.invoiceNumber == null || m.invoiceNumber!.isEmpty);
    final mode = canInvoice ? 'export' : (m.kind == 'import' ? 'import' : null);
    if (mode == null) {
      _toast(m.invoiceNumber != null ? 'هذه الحركة لها فاتورة ${m.invoiceNumber}' : 'لا يمكن تحديد هذه الحركة');
      return;
    }
    setState(() {
      if (_pickedIds.contains(m.id)) {
        _pickedIds.remove(m.id);
        if (_pickedIds.isEmpty) _pickMode = null;
        return;
      }
      if (_pickMode != null && _pickMode != mode) {
        _toast('لا يمكن دمج وارد مع صادر في عملية واحدة');
        return;
      }
      _pickMode = mode;
      _pickedIds.add(m.id);
    });
  }

  void _toast(String msg, {Color? bg}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: bg));
  }

  Future<String> _persistImageLocally(XFile file) async {
    final dir = await getApplicationDocumentsDirectory();
    final attachDir = Directory(p.join(dir.path, 'pending_attachments'));
    if (!await attachDir.exists()) await attachDir.create(recursive: true);
    final target = p.join(attachDir.path, '${DateTime.now().microsecondsSinceEpoch}_${p.basename(file.path)}');
    await File(file.path).copy(target);
    return target;
  }

  Future<void> _openAttachDialog(List<Movement> selectedImports) async {
    final driverCtrl = TextEditingController(
      text: selectedImports.map((m) => m.driverName ?? '').firstWhere((s) => s.trim().isNotEmpty, orElse: () => ''),
    );
    final vehicleCtrl = TextEditingController(
      text: selectedImports.map((m) => m.vehicleNumber ?? '').firstWhere((s) => s.trim().isNotEmpty, orElse: () => ''),
    );
    final notesCtrl = TextEditingController();
    final localPaths = <String>[];
    final totalWeight = selectedImports.fold<double>(0, (s, m) => s + m.weight);

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'إرفاق مستندات الوارد (${selectedImports.length} حركة · ${NumberFormat('#,##0.##').format(totalWeight)} كغ)',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                TextField(controller: driverCtrl, decoration: const InputDecoration(labelText: 'اسم السائق')),
                const SizedBox(height: 10),
                TextField(controller: vehicleCtrl, decoration: const InputDecoration(labelText: 'رقم المركبة')),
                const SizedBox(height: 10),
                TextField(controller: notesCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'ملاحظات (اختياري)')),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final img = await _picker.pickImage(source: ImageSource.camera, imageQuality: 80);
                          if (img != null) {
                            final saved = await _persistImageLocally(img);
                            setSheetState(() => localPaths.add(saved));
                          }
                        },
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: const Text('تصوير بالكاميرا'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final imgs = await _picker.pickMultiImage(imageQuality: 80);
                          for (final img in imgs) {
                            final saved = await _persistImageLocally(img);
                            setSheetState(() => localPaths.add(saved));
                          }
                        },
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('من المعرض'),
                      ),
                    ),
                  ],
                ),
                if (localPaths.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: localPaths
                        .asMap()
                        .entries
                        .map(
                          (e) => Chip(
                            label: Text('صورة ${e.key + 1}'),
                            onDeleted: () => setSheetState(() => localPaths.removeAt(e.key)),
                          ),
                        )
                        .toList(),
                  ),
                ],
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: localPaths.isEmpty ? null : () => Navigator.pop(ctx, true),
                  icon: const Icon(Icons.cloud_upload_outlined),
                  label: const Text('حفظ وإرسال للمحاسب'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (confirmed == true && localPaths.isNotEmpty) {
      await widget.attachmentRepo.queueBatch(
        warehouseId: widget.warehouseId,
        movementIds: selectedImports.map((m) => m.id).toList(),
        localImagePaths: localPaths,
        totalWeight: totalWeight,
        driverName: driverCtrl.text.trim(),
        vehicleNumber: vehicleCtrl.text.trim(),
        notes: notesCtrl.text.trim(),
      );
      _clearPick();
      if (mounted) {
        _toast('تم حفظ المرفقات محلياً وسيتم رفعها تلقائياً عند توفر الإنترنت', bg: MastoColors.success);
      }
    }
    driverCtrl.dispose();
    vehicleCtrl.dispose();
    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Movement>>(
      stream: widget.movementRepo.watchRecent(
        limit: 500,
        warehouseId: widget.warehouseId,
        operationalOnly: true,
      ),
      builder: (context, snap) {
        final all = (snap.data ?? []).where(isOperationalMovement).toList();
        final q = _query.trim().toLowerCase();
        final filtered = all.where((m) {
          if (!_dateRange.contains(m.createdAt)) return false;
          final isRet = m.returnOf != null && m.returnOf!.isNotEmpty;
          if (_typeFilter == 'import' && (m.kind != 'import' || isRet)) return false;
          if (_typeFilter == 'export' && m.kind != 'export') return false;
          if (_typeFilter == 'return' && !isRet) return false;
          if (_verifyFilter == 'verified' && !m.verified) return false;
          if (_verifyFilter == 'unverified' && m.verified) return false;
          if (_categoryFilter != 'all' && SteelCatalog.inventoryCategory(m.material, m.stockClass) != _categoryFilter) {
            return false;
          }
          if (q.isEmpty) return true;
          return [m.material, m.materialSpec, m.partyName, m.driverName, m.vehicleNumber, m.qrCode, m.invoiceNumber]
              .whereType<String>()
              .any((v) => v.toLowerCase().contains(q));
        }).toList();

        final totalImportKg = filtered.where((m) => m.kind == 'import').fold<double>(0, (s, m) => s + m.weight);
        final totalExportKg = filtered.where((m) => m.kind == 'export').fold<double>(0, (s, m) => s + m.weight);
        final fmt = NumberFormat('#,##0.##');
        final selectedRows = all.where((m) => _pickedIds.contains(m.id)).toList();

        return Scaffold(
          appBar: AppBar(
            title: const Text('سجل الحركات'),
            actions: [
              IconButton(
                tooltip: 'تصدير Excel',
                onPressed: filtered.isEmpty
                    ? null
                    : () {
                        final fmt = DateFormat('dd/MM/yyyy HH:mm');
                        MastoExcelExporter.exportAndShare(
                          fileName: 'ledger.xlsx',
                          sheetName: 'سجل الحركات',
                          headers: ['النوع', 'المادة', 'المواصفة', 'الوزن (كغ)', 'الطرف', 'السائق', 'المركبة', 'QR', 'التاريخ'],
                          rows: filtered.map((m) {
                            final isRet = m.returnOf != null && m.returnOf!.isNotEmpty;
                            final kind = isRet ? 'وارد مرتجع' : (m.kind == 'import' ? 'وارد' : 'صادر');
                            return [kind, m.material, m.materialSpec ?? '', m.weight, m.partyName ?? '', m.driverName ?? '', m.vehicleNumber ?? '', m.qrCode ?? '', fmt.format(m.createdAt.toLocal())];
                          }).toList(),
                        );
                      },
                icon: const Icon(Icons.download_rounded, color: MastoColors.primary),
              ),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'بحث بالمادة، المورّد/العميل، السائق، المركبة أو QR...',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                child: MastoDateRangeBar(
                  range: _dateRange,
                  onChanged: (r) => setState(() => _dateRange = r),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    for (final (key, label) in [
                      ('all', 'الكل'),
                      ('import', 'وارد'),
                      ('export', 'صادر'),
                      ('return', 'وارد مرتجع'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: _typeFilter == key,
                          onSelected: (_) => setState(() => _typeFilter = key),
                        ),
                      ),
                    for (final (key, label) in [('verified', 'مؤكدة'), ('unverified', 'غير مؤكدة')])
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: FilterChip(
                          label: Text(label),
                          selected: _verifyFilter == key,
                          onSelected: (v) => setState(() => _verifyFilter = v ? key : 'all'),
                        ),
                      ),
                  ],
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ChoiceChip(
                        label: const Text('كل الأصناف'),
                        selected: _categoryFilter == 'all',
                        onSelected: (_) => setState(() => _categoryFilter = 'all'),
                      ),
                    ),
                    for (final catName in <String>{
                      ...SteelCatalog.categories.map((c) => c.name),
                      ...all.map((m) => SteelCatalog.inventoryCategory(m.material, m.stockClass)),
                    })
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          label: Text(catName),
                          selected: _categoryFilter == catName,
                          onSelected: (_) => setState(() => _categoryFilter = catName),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                child: MastoPanel(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('الحركات: ${filtered.length}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                      Text('وارد: ${fmt.format(totalImportKg)} كغ', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: MastoColors.primary)),
                      Text('صادر: ${fmt.format(totalExportKg)} كغ', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: MastoColors.accent)),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? const Center(child: Text('لا توجد حركات مطابقة محلياً'))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
                        itemCount: filtered.length,
                        itemBuilder: (_, i) {
                          final m = filtered[i];
                          final isRet = m.returnOf != null && m.returnOf!.isNotEmpty;
                          final picked = _pickedIds.contains(m.id);
                          final badgeText = isRet ? 'وارد مرتجع' : (m.kind == 'import' ? 'وارد' : 'صادر');
                          final badgeColor = isRet
                              ? MastoColors.returnAmber
                              : (m.kind == 'import' ? MastoColors.navy : MastoColors.copper);
                          return Card(
                            color: picked ? MastoColors.copper.withValues(alpha: 0.08) : null,
                            child: ListTile(
                              onTap: () => MastoMovementDetailsSheet.show(
                                context,
                                m,
                                db: widget.movementRepo.db,
                                dio: widget.dio,
                                currentUserId: widget.currentUserId,
                                currentRole: widget.currentRole,
                              ),
                              leading: Checkbox(
                                value: picked,
                                onChanged: (_) => _togglePick(m),
                              ),
                              title: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: badgeColor.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(badgeText, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: badgeColor)),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      SteelCatalog.shortMaterialTitle(
                                        m.material,
                                        m.materialSpec,
                                        stockClass: m.stockClass,
                                        isRolled: (m.rollingJobId ?? '').isNotEmpty,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  Text('${NumberFormat('#,##0.##').format(m.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w800)),
                                ],
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  '${(m.qrCode ?? '').isNotEmpty ? '${m.qrCode} · ' : ''}${m.partyName ?? '—'} · ${m.driverName ?? '—'} / ${m.vehicleNumber ?? '—'}\n${DateFormat('dd/MM/yyyy HH:mm').format(m.createdAt.toLocal())} · ${m.syncStatus == 'synced' ? 'مزامَن ✓' : 'محلي (بانتظار الرفع)'}',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
          bottomSheet: selectedRows.isEmpty
              ? null
              : SafeArea(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      border: const Border(top: BorderSide(color: MastoColors.copper, width: 2)),
                    ),
                    child: Row(
                      children: [
                        IconButton(onPressed: _clearPick, icon: const Icon(Icons.close)),
                        Expanded(
                          child: Text(
                            '${selectedRows.length} محدد (${NumberFormat('#,##0.##').format(selectedRows.fold<double>(0, (s, r) => s + r.weight))} كغ)',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        if (_pickMode == 'import')
                          ElevatedButton.icon(
                            onPressed: () => _openAttachDialog(selectedRows),
                            icon: const Icon(Icons.attach_file),
                            label: const Text('إرفاق'),
                            style: ElevatedButton.styleFrom(minimumSize: const Size(110, 44)),
                          )
                        else
                          ElevatedButton.icon(
                            onPressed: () => widget.onCreateInvoiceFromExports?.call(selectedRows),
                            icon: const Icon(Icons.receipt_long),
                            label: const Text('إنشاء فاتورة'),
                            style: ElevatedButton.styleFrom(minimumSize: const Size(130, 44)),
                          ),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }
}
