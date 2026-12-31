import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/sync/connectivity_service.dart';
import '../../core/inventory/movement_log.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_shell.dart';
import '../../data/local/app_database.dart' hide Material;
import '../../data/sync/sync_engine.dart';

/// واجهة المعدّل / التصحيحات (مطابقة لـ `src/routes/_authenticated/modifier.tsx`).
/// ترسل التعديلات عبر `correct_record` RPC مع سبب تعديل إلزامي وتدقيق كامل.
class ModifierScreen extends StatefulWidget {
  const ModifierScreen({
    super.key,
    required this.db,
    required this.syncEngine,
    required this.syncState,
    required this.pendingCount,
    required this.onSyncTap,
    required this.onToggleTheme,
    required this.onLogout,
  });

  final AppDatabase db;
  final SyncEngine syncEngine;
  final NetworkSyncState syncState;
  final int pendingCount;
  final VoidCallback onSyncTap;
  final VoidCallback onToggleTheme;
  final VoidCallback onLogout;

  @override
  State<ModifierScreen> createState() => _ModifierScreenState();
}

class _ModifierScreenState extends State<ModifierScreen> {
  String _query = '';

  Future<void> _correctMovementDialog(Movement m) async {
    final weightCtrl = TextEditingController(text: m.weight.toString());
    final partyCtrl = TextEditingController(text: m.partyName ?? '');
    final driverCtrl = TextEditingController(text: m.driverName ?? '');
    final vehicleCtrl = TextEditingController(text: m.vehicleNumber ?? '');
    final notesCtrl = TextEditingController(text: m.notes ?? '');
    final reasonCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تصحيح حركة ${m.qrCode ?? m.material}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: weightCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'الوزن (كغ) *'),
              ),
              const SizedBox(height: 10),
              TextField(controller: partyCtrl, decoration: const InputDecoration(labelText: 'العميل / المورّد')),
              const SizedBox(height: 10),
              TextField(controller: driverCtrl, decoration: const InputDecoration(labelText: 'اسم السائق')),
              const SizedBox(height: 10),
              TextField(controller: vehicleCtrl, decoration: const InputDecoration(labelText: 'رقم المركبة')),
              const SizedBox(height: 10),
              TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'ملاحظات')),
              const SizedBox(height: 10),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(labelText: 'سبب التصحيح *'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              final w = double.tryParse(weightCtrl.text.trim());
              if (reasonCtrl.text.trim().isEmpty || w == null || w <= 0) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('حفظ التصحيح'),
          ),
        ],
      ),
    );

    if (ok == true) {
      final newWeight = double.tryParse(weightCtrl.text.trim()) ?? m.weight;
      final newParty = partyCtrl.text.trim();
      final newDriver = driverCtrl.text.trim();
      final newVehicle = vehicleCtrl.text.trim();
      final newNotes = notesCtrl.text.trim();

      // تحديث فوري محلياً لينعكس في المخزون والسجل مباشرة قبل المزامنة
      await (widget.db.update(widget.db.movements)..where((t) => t.id.equals(m.id))).write(
        MovementsCompanion(
          weight: Value(newWeight),
          partyName: Value(newParty.isEmpty ? null : newParty),
          driverName: Value(newDriver.isEmpty ? null : newDriver),
          vehicleNumber: Value(newVehicle.isEmpty ? null : newVehicle),
          notes: Value(newNotes.isEmpty ? null : newNotes),
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );

      await widget.syncEngine.enqueue(
        entityType: 'correct_record',
        operation: 'rpc',
        rpcName: 'correct_record',
        payload: {
          'p_table': 'movements',
          'p_id': m.id,
          'p_expected_updated_at': m.updatedAt.toUtc().toIso8601String(),
          'p_reason': reasonCtrl.text.trim(),
          'p_patch': {
            'weight': newWeight,
            'party_name': newParty,
            'driver_name': newDriver,
            'vehicle_number': newVehicle,
            'notes': newNotes,
          },
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم تطبيق التصحيح وتحديث المخزون وإدراجه للمزامنة'),
            backgroundColor: MastoColors.success,
          ),
        );
      }
    }

    weightCtrl.dispose();
    partyCtrl.dispose();
    driverCtrl.dispose();
    vehicleCtrl.dispose();
    notesCtrl.dispose();
    reasonCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.##');
    return MastoAppShell(
      title: 'واجهة التصحيحات',
      subtitle: 'تعديل السجلات مع سجل تدقيق إلزامي',
      syncState: widget.syncState,
      pendingCount: widget.pendingCount,
      onSyncTap: widget.onSyncTap,
      onToggleTheme: widget.onToggleTheme,
      onLogout: widget.onLogout,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'بحث بالمادة، QR، العميل، السائق، المركبة...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Movement>>(
              stream: (widget.db.select(widget.db.movements)
                    ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
                  .watch(),
              builder: (_, snap) {
                final q = _query.trim().toLowerCase();
                final rows = (snap.data ?? []).where((m) {
                  if (!isOperationalMovement(m)) return false;
                  if (q.isEmpty) return true;
                  return [m.material, m.qrCode, m.partyName, m.driverName, m.vehicleNumber]
                      .whereType<String>()
                      .any((s) => s.toLowerCase().contains(q));
                }).toList();

                if (rows.isEmpty) {
                  return Center(
                    child: Text('لا توجد حركات مطابقة', style: TextStyle(color: context.mastoMutedFg)),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final m = rows[i];
                    return MastoPanel(
                      onTap: () => _correctMovementDialog(m),
                      child: Row(
                        children: [
                          const Icon(Icons.edit_note_rounded, color: MastoColors.primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${m.material} · ${fmt.format(m.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w800)),
                                Text('${m.partyName ?? '—'} · ${m.driverName ?? '—'} / ${m.vehicleNumber ?? '—'}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_left_rounded),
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
