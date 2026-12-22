import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../core/export/excel_exporter.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/movement_details_sheet.dart';
import '../../data/local/app_database.dart';
import '../../data/sync/sync_engine.dart';

const _reasons = {
  'damaged': 'تلف / عيب',
  'wrong_size': 'مقاس خاطئ',
  'surplus': 'فائض',
  'spec_rejected': 'رفض مواصفة',
};

/// شاشة المرتجعات (Offline-First):
/// تقرأ حركات الصادر والمرتجعات محلياً، وتسجّل أي مرتجع جديد في Drift + SyncQueue (`record_return`).
class ReturnsScreen extends StatefulWidget {
  const ReturnsScreen({
    super.key,
    required this.db,
    required this.syncEngine,
    required this.warehouseId,
    required this.canRecord,
  });

  final AppDatabase db;
  final SyncEngine syncEngine;
  final String warehouseId;
  final bool canRecord;

  @override
  State<ReturnsScreen> createState() => _ReturnsScreenState();
}

class _ReturnsScreenState extends State<ReturnsScreen> {
  final _searchCtrl = TextEditingController();
  final _uuid = const Uuid();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _recordReturnDialog(Movement exp) async {
    final weightCtrl = TextEditingController(text: exp.weight.toString());
    final notesCtrl = TextEditingController();
    String reason = 'surplus';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('إرجاع صادر ${exp.qrCode ?? ''}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${exp.material} · ${exp.partyName ?? '—'}'),
                const SizedBox(height: 10),
                TextField(
                  controller: weightCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'الوزن المرتجع (كغ) *'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: reason,
                  decoration: const InputDecoration(labelText: 'سبب الإرجاع *'),
                  items: _reasons.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
                  onChanged: (v) => setDlg(() => reason = v ?? 'surplus'),
                ),
                const SizedBox(height: 10),
                TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'ملاحظات')),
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
      if (w > 0 && w <= exp.weight + 0.001) {
        final id = _uuid.v4();
        await widget.db.into(widget.db.movements).insert(
              MovementsCompanion.insert(
                id: id,
                kind: 'import',
                weight: w,
                material: exp.material,
                materialSpec: Value(exp.materialSpec),
                partyName: Value(exp.partyName),
                returnOf: Value(exp.id),
                returnReason: Value(reason),
                notes: Value(notesCtrl.text.trim()),
                warehouseId: Value(widget.warehouseId),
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
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم تسجيل الوارد المرتجع محلياً وسيُزامن تلقائياً'), backgroundColor: MastoColors.success),
          );
        }
      }
    }
    weightCtrl.dispose();
    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('المرتجعات'),
        actions: [
          IconButton(
            tooltip: 'تصدير Excel',
            onPressed: () async {
              final all = await widget.db.select(widget.db.movements).get();
              final rets = all.where((m) => (m.returnOf ?? '').isNotEmpty).toList();
              if (rets.isEmpty) return;
              final fmt = DateFormat('dd/MM/yyyy HH:mm');
              await MastoExcelExporter.exportAndShare(
                fileName: 'returns.xlsx',
                sheetName: 'المرتجعات',
                headers: ['المادة', 'المواصفة', 'الوزن (كغ)', 'العميل', 'السبب', 'التاريخ'],
                rows: rets
                    .map((m) => [m.material, m.materialSpec ?? '', m.weight, m.partyName ?? '', _reasons[m.returnReason] ?? m.returnReason ?? '', fmt.format(m.createdAt.toLocal())])
                    .toList(),
              );
            },
            icon: const Icon(Icons.download_rounded, color: MastoColors.primary),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(hintText: 'بحث بالعميل، المادة أو QR...', prefixIcon: Icon(Icons.search)),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Movement>>(
              stream: (widget.db.select(widget.db.movements)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
              builder: (_, snap) {
                final all = snap.data ?? [];
                final q = _query.trim().toLowerCase();
                final returns = all.where((m) => (m.returnOf?.isNotEmpty ?? false)).where((m) {
                  if (q.isEmpty) return true;
                  return [m.material, m.partyName, m.qrCode].whereType<String>().any((v) => v.toLowerCase().contains(q));
                }).toList();
                final exports = all.where((m) => m.kind == 'export').where((m) {
                  if (q.isEmpty) return true;
                  return [m.material, m.partyName, m.qrCode].whereType<String>().any((v) => v.toLowerCase().contains(q));
                }).take(20).toList();

                return ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    if (widget.canRecord) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text('اختر حركة صادر لتسجيل مرتجع:', style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                      ...exports.map(
                        (e) => Card(
                          child: ListTile(
                            onTap: () => MastoMovementDetailsSheet.show(context, e),
                            title: Text('${e.partyName ?? '—'} · ${e.material}', style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text('${e.qrCode ?? 'محلي'} · ${NumberFormat('#,##0.##').format(e.weight)} كغ'),
                            trailing: OutlinedButton(onPressed: () => _recordReturnDialog(e), child: const Text('إرجاع')),
                          ),
                        ),
                      ),
                      const Divider(height: 24),
                    ],
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Text('سجل الوارد المرتجع:', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    if (returns.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Center(child: Text('لا توجد مرتجعات'))),
                    ...returns.map(
                      (r) => Card(
                        child: ListTile(
                          onTap: () => MastoMovementDetailsSheet.show(context, r),
                          leading: const Icon(Icons.undo_rounded, color: MastoColors.returnAmber),
                          title: Text('${r.partyName ?? '—'} · ${r.material}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text('${_reasons[r.returnReason] ?? r.returnReason ?? ''} · ${DateFormat('dd/MM/yyyy HH:mm').format(r.createdAt.toLocal())}'),
                          trailing: Text('${NumberFormat('#,##0.##').format(r.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w800, color: MastoColors.returnAmber)),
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
