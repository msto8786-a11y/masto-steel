import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../core/catalog/steel_catalog.dart';
import '../../core/export/excel_exporter.dart';
import '../../core/network/dio_client.dart';
import '../../core/numbering/code_generator.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/date_range_filter.dart';
import '../../core/widgets/masto_shell.dart';
import '../../core/widgets/movement_details_sheet.dart';
import '../../data/local/app_database.dart' hide Material;
import '../../data/sync/sync_engine.dart';

const _reasons = {
  'damaged': 'تلف / عيب',
  'wrong_size': 'مقاس خاطئ',
  'surplus': 'فائض',
  'spec_rejected': 'رفض مواصفة',
};

/// شاشة المرتجعات (Offline-First) بتنسيق واضح بدون أي تداخل نصوص:
/// - تقرأ حركات الصادر والمرتجعات محلياً، وتسجّل أي مرتجع جديد في Drift + SyncQueue (`record_return`).
class ReturnsScreen extends StatefulWidget {
  const ReturnsScreen({
    super.key,
    required this.db,
    required this.syncEngine,
    required this.warehouseId,
    required this.canRecord,
    this.dio,
    this.currentUserId,
    this.currentRole,
  });

  final AppDatabase db;
  final SyncEngine syncEngine;
  final String warehouseId;
  final bool canRecord;
  final DioClient? dio;
  final String? currentUserId;
  final String? currentRole;

  @override
  State<ReturnsScreen> createState() => _ReturnsScreenState();
}

class _ReturnsScreenState extends State<ReturnsScreen> {
  final _searchCtrl = TextEditingController();
  final _uuid = const Uuid();
  String _query = '';
  MastoDateRange _dateRange = const MastoDateRange();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _recordReturnDialog(Movement exp, double alreadyReturned) async {
    final remaining = (exp.weight - alreadyReturned).clamp(0.0, double.infinity);
    if (remaining <= 0.001) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إرجاع كامل وزن هذا الصادر مسبقاً'), backgroundColor: MastoColors.returnAmber),
      );
      return;
    }
    final weightCtrl = TextEditingController(text: remaining.toString());
    final notesCtrl = TextEditingController();
    String reason = 'surplus';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('إرجاع صادر ${exp.qrCode ?? ''}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${exp.material} · ${exp.partyName ?? '—'}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  'الوزن الصادر: ${NumberFormat('#,##0.##').format(exp.weight)} كغ · المتبقي للإرجاع: ${NumberFormat('#,##0.##').format(remaining)} كغ',
                  style: TextStyle(fontSize: 12, color: context.mastoMutedFg),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: weightCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'الوزن المرتجع (كغ) *'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: reason,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'سبب الإرجاع *'),
                  items: _reasons.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
                  onChanged: (v) => setDlg(() => reason = v ?? 'surplus'),
                ),
                const SizedBox(height: 10),
                TextField(controller: notesCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'ملاحظات')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ المرتجع')),
          ],
        ),
      ),
    );
    if (ok == true) {
      final w = double.tryParse(weightCtrl.text.trim()) ?? 0;
      if (w <= 0 || w > remaining + 0.001) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('الوزن المرتجع يجب أن يكون أكبر من 0 ولا يتجاوز المتبقي (${NumberFormat('#,##0.##').format(remaining)} كغ)'),
              backgroundColor: MastoColors.danger,
            ),
          );
        }
      } else {
        final id = _uuid.v4();
        final existingCodes = (await widget.db.select(widget.db.movements).get()).map((m) => m.qrCode);
        final retCode = CodeGenerator.nextCode(CodeGenerator.returnPrefix, existingCodes);
        await widget.db.into(widget.db.movements).insert(
              MovementsCompanion.insert(
                id: id,
                qrCode: Value(retCode),
                kind: 'import',
                stockClass: Value(exp.stockClass),
                weight: w,
                material: exp.material,
                materialSpec: Value(exp.materialSpec),
                partyName: Value(exp.partyName),
                driverName: Value(exp.driverName),
                vehicleNumber: Value(exp.vehicleNumber),
                returnOf: Value(exp.id),
                returnReason: Value(reason),
                notes: Value(notesCtrl.text.trim()),
                warehouseId: Value(exp.warehouseId ?? widget.warehouseId),
                syncStatus: const Value('pending'),
              ),
            );
        await widget.syncEngine.enqueue(
          id: id,
          entityType: 'return',
          operation: 'rpc',
          rpcName: 'record_return',
          payload: {'p_source': exp.id, 'p_weight': w, 'p_reason': reason, 'p_notes': notesCtrl.text.trim()},
        );
        widget.syncEngine.syncNow(force: true);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم تسجيل المرتجع وإعادته للمخزون بنجاح'), backgroundColor: MastoColors.success),
          );
        }
      }
    }
    weightCtrl.dispose();
    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.##');
    return MastoAppShell(
      title: 'المرتجعات',
      subtitle: widget.canRecord ? 'تسجيل مرتجع جديد وسجل الوارد المرتجع' : 'سجل الوارد المرتجع',
      extraActions: [
        IconButton(
          tooltip: 'تصدير Excel',
          onPressed: () async {
            final all = await widget.db.select(widget.db.movements).get();
            final whFilter = widget.warehouseId.trim();
            final rets = all
                .where((m) =>
                    m.ownership == 'owned' &&
                    (whFilter.isEmpty || m.warehouseId == whFilter) &&
                    (m.returnOf ?? '').isNotEmpty &&
                    _dateRange.contains(m.createdAt))
                .toList();
            if (rets.isEmpty) return;
            final dateFmt = DateFormat('dd/MM/yyyy HH:mm');
            await MastoExcelExporter.exportAndShare(
              fileName: 'returns.xlsx',
              sheetName: 'المرتجعات',
              headers: ['المادة', 'المواصفة', 'الوزن (كغ)', 'العميل', 'السبب', 'التاريخ'],
              rows: rets
                  .map((m) => [
                        SteelCatalog.shortMaterialTitle(m.material, m.materialSpec, stockClass: m.stockClass),
                        SteelCatalog.dimensionsOnlySpec(m.material, m.materialSpec, stockClass: m.stockClass),
                        m.weight,
                        m.partyName ?? '',
                        _reasons[m.returnReason] ?? m.returnReason ?? '',
                        dateFmt.format(m.createdAt.toLocal()),
                      ])
                  .toList(),
            );
          },
          icon: const Icon(Icons.download_rounded, color: MastoColors.primary),
        ),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(hintText: 'بحث بالعميل، المادة أو QR...', prefixIcon: Icon(Icons.search_rounded)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: MastoDateRangeBar(range: _dateRange, onChanged: (r) => setState(() => _dateRange = r)),
          ),
          Expanded(
            child: StreamBuilder<List<Movement>>(
              stream: (widget.db.select(widget.db.movements)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
              builder: (_, snap) {
                final whFilter = widget.warehouseId.trim();
                final all = (snap.data ?? [])
                    .where((m) => m.ownership == 'owned' && (whFilter.isEmpty || m.warehouseId == whFilter))
                    .toList();
                final q = _query.trim().toLowerCase();
                final returns = all.where((m) => (m.returnOf?.isNotEmpty ?? false) && _dateRange.contains(m.createdAt)).where((m) {
                  if (q.isEmpty) return true;
                  return [m.material, m.partyName, m.qrCode, m.materialSpec].whereType<String>().any((v) => v.toLowerCase().contains(q));
                }).toList();
                final returnedByExport = <String, double>{};
                for (final m in all) {
                  if ((m.returnOf ?? '').isNotEmpty) {
                    returnedByExport[m.returnOf!] = (returnedByExport[m.returnOf!] ?? 0) + m.weight;
                  }
                }
                final exports = all
                    .where((m) =>
                        m.kind == 'export' &&
                        m.stockClass != 'scrap' &&
                        (m.rollingJobId ?? '').isEmpty &&
                        _dateRange.contains(m.createdAt))
                    .where((m) {
                  if (q.isEmpty) return true;
                  return [m.material, m.partyName, m.qrCode, m.materialSpec].whereType<String>().any((v) => v.toLowerCase().contains(q));
                }).take(25).toList();

                return ListView(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
                  children: [
                    if (widget.canRecord) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text('اختر حركة صادر لتسجيل مرتجع:', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                      ),
                      if (exports.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text('لا توجد حركات صادر مطابقة', style: TextStyle(color: context.mastoMutedFg)),
                        ),
                      for (final e in exports)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: MastoPanel(
                            onTap: () => MastoMovementDetailsSheet.show(
                              context,
                              e,
                              db: widget.db,
                              dio: widget.dio,
                              currentUserId: widget.currentUserId,
                              currentRole: widget.currentRole,
                            ),
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            e.partyName?.isNotEmpty == true ? e.partyName! : 'بدون عميل',
                                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${e.material}${SteelCatalog.displaySpec(e.material, e.materialSpec).isNotEmpty ? ' · ${SteelCatalog.displaySpec(e.material, e.materialSpec)}' : ''}',
                                            style: TextStyle(fontSize: 12, color: context.mastoFg),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${fmt.format(e.weight)} كغ',
                                      style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${e.qrCode ?? 'محلي'} · ${DateFormat('dd/MM/yyyy').format(e.createdAt.toLocal())}${(returnedByExport[e.id] ?? 0) > 0 ? ' · أُرجع ${fmt.format(returnedByExport[e.id]!)} كغ' : ''}',
                                        style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    SizedBox(
                                      height: 34,
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(horizontal: 12),
                                          minimumSize: Size.zero,
                                        ),
                                        onPressed: (e.weight - (returnedByExport[e.id] ?? 0)) <= 0.001
                                            ? null
                                            : () => _recordReturnDialog(e, returnedByExport[e.id] ?? 0),
                                        icon: const Icon(Icons.undo_rounded, size: 15),
                                        label: Text(
                                          (e.weight - (returnedByExport[e.id] ?? 0)) <= 0.001 ? 'مُرجَع بالكامل' : 'تسجيل إرجاع',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      const Divider(height: 24),
                    ],
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('سجل الوارد المرتجع:', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                          Text('${returns.length} حركة', style: TextStyle(fontSize: 12, color: context.mastoMutedFg)),
                        ],
                      ),
                    ),
                    if (returns.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Center(child: Text('لا توجد مرتجعات في هذه الفترة', style: TextStyle(color: context.mastoMutedFg))),
                      ),
                    for (final r in returns)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: MastoPanel(
                          onTap: () => MastoMovementDetailsSheet.show(
                            context,
                            r,
                            db: widget.db,
                            dio: widget.dio,
                            currentUserId: widget.currentUserId,
                            currentRole: widget.currentRole,
                          ),
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(top: 2),
                                    child: Icon(Icons.undo_rounded, color: MastoColors.returnAmber, size: 18),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          r.partyName?.isNotEmpty == true ? r.partyName! : '—',
                                          style: const TextStyle(fontWeight: FontWeight.w800),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          '${r.material}${SteelCatalog.displaySpec(r.material, r.materialSpec).isNotEmpty ? ' · ${SteelCatalog.displaySpec(r.material, r.materialSpec)}' : ''}',
                                          style: const TextStyle(fontSize: 12),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${fmt.format(r.weight)} كغ',
                                    style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.returnAmber),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: MastoColors.returnAmber.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      _reasons[r.returnReason] ?? r.returnReason ?? 'مرتجع',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: MastoColors.returnAmber),
                                    ),
                                  ),
                                  Text(
                                    DateFormat('dd/MM/yyyy HH:mm').format(r.createdAt.toLocal()),
                                    style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
