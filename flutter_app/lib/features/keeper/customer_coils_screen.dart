import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_shell.dart';
import '../../data/local/app_database.dart' hide Material;
import '../../data/sync/sync_engine.dart';

/// شاشة أمانات التفريد للعملاء (Offline-First).
class CustomerCoilsScreen extends StatefulWidget {
  const CustomerCoilsScreen({
    super.key,
    required this.db,
    required this.syncEngine,
    required this.warehouseId,
  });

  final AppDatabase db;
  final SyncEngine syncEngine;
  final String warehouseId;

  @override
  State<CustomerCoilsScreen> createState() => _CustomerCoilsScreenState();
}

class _CustomerCoilsScreenState extends State<CustomerCoilsScreen> {
  final _ownerCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _thickCtrl = TextEditingController();
  final _widthCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _uuid = const Uuid();

  @override
  void dispose() {
    _ownerCtrl.dispose();
    _phoneCtrl.dispose();
    _weightCtrl.dispose();
    _thickCtrl.dispose();
    _widthCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _receive() async {
    final w = double.tryParse(_weightCtrl.text.trim()) ?? 0;
    final t = double.tryParse(_thickCtrl.text.trim()) ?? 0;
    final wd = double.tryParse(_widthCtrl.text.trim()) ?? 0;
    if (_ownerCtrl.text.trim().isEmpty || w <= 0 || t <= 0 || wd <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أكمل اسم العميل والوزن والسماكة والعرض')));
      return;
    }
    final id = _uuid.v4();
    await widget.db.into(widget.db.customerCoilOrders).insert(
          CustomerCoilOrdersCompanion.insert(
            id: id,
            warehouseId: widget.warehouseId,
            ownerName: _ownerCtrl.text.trim(),
            phone: Value(_phoneCtrl.text.trim()),
            weight: w,
            thickness: t,
            width: wd,
            notes: Value(_notesCtrl.text.trim()),
            syncStatus: const Value('pending'),
          ),
        );
    await widget.syncEngine.enqueue(
      id: id,
      entityType: 'customer_coil',
      operation: 'rpc',
      rpcName: 'customer_coil_action',
      payload: {
        '_action': 'receive',
        '_data': {
          'warehouse_id': widget.warehouseId,
          'owner_name': _ownerCtrl.text.trim(),
          'phone': _phoneCtrl.text.trim(),
          'weight': w,
          'thickness': t,
          'width': wd,
          'notes': _notesCtrl.text.trim(),
        },
      },
    );
    _ownerCtrl.clear();
    _phoneCtrl.clear();
    _weightCtrl.clear();
    _thickCtrl.clear();
    _widthCtrl.clear();
    _notesCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم استلام أمانة التفريد محلياً وسيتم رفعها تلقائياً'), backgroundColor: MastoColors.success),
      );
    }
  }

  void _showCoilDetails(CustomerCoilOrder o) {
    final fmt = NumberFormat('#,##0.##');
    final statusLabel = o.status == 'received' ? 'مستلمة' : (o.status == 'ready' ? 'جاهزة للتسليم' : 'مسلّمة');
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('تفاصيل تفريد أمانة — ${o.ownerName}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary)),
              const SizedBox(height: 12),
              MastoPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الكود: ${o.code ?? 'محلي'}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text('الهاتف: ${o.phone.isEmpty ? '—' : o.phone}'),
                    Text('الوزن: ${fmt.format(o.weight)} كغ'),
                    Text('السماكة × العرض: ${o.thickness} × ${o.width}'),
                    Text('الحالة: $statusLabel'),
                    Text('التاريخ: ${DateFormat('dd/MM/yyyy HH:mm').format(o.createdAt.toLocal())}'),
                    if (o.notes.isNotEmpty) Text('ملاحظات: ${o.notes}'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MastoAppShell(
      title: 'تفريد أمانات',
      subtitle: 'استلام وتفريد وتسليم رولات العملاء',
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('استلام رول عميل للتفريد', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  TextField(controller: _ownerCtrl, decoration: const InputDecoration(labelText: 'اسم صاحب الأمانة *')),
                  const SizedBox(height: 8),
                  TextField(controller: _phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقم الهاتف')),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: _weightCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'الوزن (كغ) *'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: _thickCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'السماكة *'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: _widthCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'العرض *'))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: _notesCtrl, decoration: const InputDecoration(labelText: 'ملاحظات')),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(onPressed: _receive, icon: const Icon(Icons.layers_outlined), label: const Text('حفظ الأمانة محلياً')),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          StreamBuilder<List<CustomerCoilOrder>>(
            stream: (widget.db.select(widget.db.customerCoilOrders)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
            builder: (_, snap) {
              final list = snap.data ?? [];
              if (list.isEmpty) return const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('لا توجد أمانات مسجلة')));
              return Column(
                children: list
                    .map(
                      (o) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: MastoPanel(
                          onTap: () => _showCoilDetails(o),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${o.ownerName} · ${NumberFormat('#,##0.##').format(o.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w800)),
                                    Text(
                                      'سماكة ${o.thickness} × عرض ${o.width} · ${o.status == 'received' ? 'مستلمة' : (o.status == 'ready' ? 'جاهزة' : 'مسلّمة')}',
                                      style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                                    ),
                                  ],
                                ),
                              ),
                              Text(o.syncStatus == 'synced' ? 'مزامَن ✓' : 'محلي', style: const TextStyle(fontSize: 11)),
                              const SizedBox(width: 4),
                              Icon(Icons.chevron_left_rounded, size: 18, color: context.mastoMutedFg),
                            ],
                          ),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
