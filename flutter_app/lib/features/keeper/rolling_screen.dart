import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_shell.dart';
import '../../core/widgets/movement_details_sheet.dart';
import '../../data/local/app_database.dart' hide Material;
import '../../data/sync/sync_engine.dart';

/// شاشة الدرفلة + سجل الدرفلة + سجل الهالك (مطابقة لـ `rolling.tsx`, `rolling-log.tsx`, `scrap-log.tsx`).
class RollingScreen extends StatefulWidget {
  const RollingScreen({
    super.key,
    required this.db,
    required this.syncEngine,
    required this.warehouseId,
  });

  final AppDatabase db;
  final SyncEngine syncEngine;
  final String warehouseId;

  @override
  State<RollingScreen> createState() => _RollingScreenState();
}

class _RollingScreenState extends State<RollingScreen> {
  String _tab = 'new'; // new | log | scrap
  Movement? _selectedCoil;
  final _sheetWeightCtrl = TextEditingController();
  final _sheetCountCtrl = TextEditingController(text: '1');
  final _sheetSpecCtrl = TextEditingController();
  final _scrapCtrl = TextEditingController(text: '0');
  final _notesCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _sheetWeightCtrl.dispose();
    _sheetCountCtrl.dispose();
    _sheetSpecCtrl.dispose();
    _scrapCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitRolling() async {
    final coil = _selectedCoil;
    final sheetsW = double.tryParse(_sheetWeightCtrl.text.trim()) ?? 0;
    final scrapW = double.tryParse(_scrapCtrl.text.trim()) ?? 0;
    final count = int.tryParse(_sheetCountCtrl.text.trim()) ?? 1;

    if (coil == null) {
      _toast('اختر الرول أولاً', MastoColors.danger);
      return;
    }
    if (sheetsW <= 0) {
      _toast('أدخل وزن الألواح الناتجة', MastoColors.danger);
      return;
    }
    final consumed = sheetsW + scrapW;
    if (consumed > coil.weight + 0.01) {
      _toast('المستهلك ($consumed كغ) يتجاوز وزن الرول (${coil.weight} كغ)', MastoColors.danger);
      return;
    }

    setState(() => _saving = true);
    try {
      await widget.syncEngine.enqueue(
        entityType: 'rolling_job',
        operation: 'rpc',
        rpcName: 'commit_rolling_job',
        payload: {
          'p_source_id': coil.id,
          'p_consumed_weight': consumed,
          'p_scrap_weight': scrapW,
          'p_sheets': [
            {
              'weight': sheetsW,
              'count': count,
              'spec': _sheetSpecCtrl.text.trim(),
            }
          ],
          'p_notes': _notesCtrl.text.trim(),
        },
      );
      _sheetWeightCtrl.clear();
      _sheetSpecCtrl.clear();
      _scrapCtrl.text = '0';
      _notesCtrl.clear();
      setState(() => _selectedCoil = null);
      _toast('تم حفظ أمر الدرفلة في طابور المزامنة', MastoColors.success);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _toast(String msg, Color bg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: bg));
  }

  @override
  Widget build(BuildContext context) {
    return MastoAppShell(
      title: 'الدرفلة (خاص بنا)',
      subtitle: 'تحويل رولات الشركة إلى ألواح وحساب الهالك',
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                for (final (k, l, icon) in [
                  ('new', 'عملية جديدة', Icons.layers_outlined),
                  ('log', 'سجل الدرفلة', Icons.history_rounded),
                  ('scrap', 'سجل الهالك', Icons.delete_sweep_outlined),
                ])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: ChoiceChip(
                        avatar: Icon(icon, size: 15),
                        label: Text(l, style: const TextStyle(fontSize: 11)),
                        selected: _tab == k,
                        onSelected: (_) => setState(() => _tab = k),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _tab == 'new'
                ? _buildNewForm()
                : _tab == 'scrap'
                    ? _buildScrapLog()
                    : _buildRollingLog(),
          ),
        ],
      ),
    );
  }

  Widget _buildNewForm() {
    final fmt = NumberFormat('#,##0.##');
    return StreamBuilder<List<Movement>>(
      stream: (widget.db.select(widget.db.movements)
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .watch(),
      builder: (_, snap) {
        final coils = (snap.data ?? [])
            .where((m) => m.kind == 'import' && m.stockClass != 'scrap' && m.weight > 0)
            .toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
          children: [
            MastoPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('اختيار الرول المصدر', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: coils.any((c) => c.id == _selectedCoil?.id) ? _selectedCoil?.id : null,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'الرول / الوارد *'),
                    items: coils
                        .map((c) => DropdownMenuItem(
                              value: c.id,
                              child: Text(
                                '${c.qrCode ?? '—'} · ${c.material} (${fmt.format(c.weight)} كغ)',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ))
                        .toList(),
                    onChanged: (id) => setState(() => _selectedCoil = coils.firstWhere((c) => c.id == id)),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _sheetWeightCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'وزن الألواح (كغ) *'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _sheetCountCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'عدد الألواح'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _sheetSpecCtrl,
                    decoration: const InputDecoration(labelText: 'مواصفة / مقاس اللوح'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _scrapCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'وزن الهالك (كغ)'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'ملاحظات'),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _saving ? null : _submitRolling,
                    icon: const Icon(Icons.check_circle_outline_rounded),
                    label: const Text('اعتماد الدرفلة (مزامنة تلقائية)'),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildRollingLog() {
    final fmt = NumberFormat('#,##0.##');
    return StreamBuilder<List<Movement>>(
      stream: widget.db.select(widget.db.movements).watch(),
      builder: (_, snap) {
        final rows = (snap.data ?? [])
            .where((m) => m.stockClass == 'sheet' || m.stockClass == 'rolled_sheet')
            .toList();
        if (rows.isEmpty) {
          return Center(child: Text('لا توجد عمليات درفلة مسجلة محلياً', style: TextStyle(color: context.mastoMutedFg)));
        }
        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: rows.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, i) {
            final m = rows[i];
            return MastoPanel(
              onTap: () => MastoMovementDetailsSheet.show(context, m),
              child: Row(
                children: [
                  const Icon(Icons.layers_outlined, color: MastoColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m.material, style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text(m.materialSpec ?? '—', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                      ],
                    ),
                  ),
                  Text('${fmt.format(m.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildScrapLog() {
    final fmt = NumberFormat('#,##0.##');
    return StreamBuilder<List<Movement>>(
      stream: widget.db.select(widget.db.movements).watch(),
      builder: (_, snap) {
        final rows = (snap.data ?? []).where((m) => m.stockClass == 'scrap').toList();
        final total = rows.fold<double>(0, (s, m) => s + m.weight);
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: MastoPanel(
                borderColor: MastoColors.danger.withValues(alpha: 0.4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('إجمالي الهالك المسجّل', style: TextStyle(fontWeight: FontWeight.w700)),
                    Text('${fmt.format(total)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.danger, fontSize: 16)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: rows.isEmpty
                  ? Center(child: Text('لا يوجد هالك مسجّل', style: TextStyle(color: context.mastoMutedFg)))
                  : ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: rows.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final m = rows[i];
                        return MastoPanel(
                          onTap: () => MastoMovementDetailsSheet.show(context, m),
                          child: Row(
                            children: [
                              const Icon(Icons.delete_sweep_outlined, color: MastoColors.danger),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text('${m.material} · ${DateFormat('dd/MM/yyyy').format(m.createdAt.toLocal())}', style: const TextStyle(fontWeight: FontWeight.w700)),
                              ),
                              Text('${fmt.format(m.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.danger)),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
