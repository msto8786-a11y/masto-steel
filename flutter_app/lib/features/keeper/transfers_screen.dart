import 'dart:convert';
import 'package:flutter/material.dart' hide Material;
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../core/export/excel_exporter.dart';
import '../../core/network/dio_client.dart';
import '../../core/theme/masto_theme.dart';
import '../../data/local/app_database.dart';
import '../../data/repositories/masto_repositories.dart';

/// شاشة المناقلة بين المستودعات مع رمز تحقق (OTP) من 6 أرقام.
class TransfersScreen extends StatefulWidget {
  const TransfersScreen({
    super.key,
    required this.db,
    required this.dio,
    required this.directoryRepo,
    required this.materialsRepo,
    required this.currentWarehouseId,
    required this.isAdmin,
  });

  final AppDatabase db;
  final DioClient dio;
  final DirectoryRepository directoryRepo;
  final MaterialsRepository materialsRepo;
  final String currentWarehouseId;
  final bool isAdmin;

  @override
  State<TransfersScreen> createState() => _TransfersScreenState();
}

class _TransfersScreenState extends State<TransfersScreen> {
  final _formKey = GlobalKey<FormState>();
  final _weightCtrl = TextEditingController();
  final _specCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();

  String? _destWarehouseId;
  String? _material;
  String? _driver;
  String? _vehicle;
  String _statusFilter = 'all';
  String _query = '';
  String? _generatedOtp;
  String? _generatedCode;
  bool _submitting = false;

  @override
  void dispose() {
    _weightCtrl.dispose();
    _specCtrl.dispose();
    _notesCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _toast(String msg, {Color? bg}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: bg));
  }

  Future<void> _createTransfer() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      final res = await widget.dio.rpc('create_warehouse_transfer', {
        'p_dest': _destWarehouseId,
        'p_items': [
          {
            'material': _material,
            'material_spec': _specCtrl.text.trim().isEmpty ? null : _specCtrl.text.trim(),
            'stock_class': 'standard',
            'weight': double.parse(_weightCtrl.text.trim()),
          }
        ],
        'p_driver': _driver ?? '',
        'p_vehicle': _vehicle ?? '',
        'p_notes': _notesCtrl.text.trim(),
        'p_source': widget.isAdmin ? widget.currentWarehouseId : null,
      });
      final data = res.data as Map<String, dynamic>;
      setState(() {
        _generatedOtp = data['verification_code']?.toString();
        _generatedCode = data['transfer_code']?.toString();
      });
      _weightCtrl.clear();
      _specCtrl.clear();
      _notesCtrl.clear();
      _toast('تم إنشاء طلب المناقلة ${_generatedCode ?? ''}', bg: MastoColors.success);
    } catch (e) {
      _toast('تعذر إنشاء المناقلة: $e', bg: MastoColors.danger);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _confirmWithOtp(WarehouseTransfer t) async {
    final otpCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تأكيد استلام ${t.transferCode ?? ''}'),
        content: TextField(
          controller: otpCtrl,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          decoration: const InputDecoration(
            labelText: 'رمز التحقق (6 أرقام)',
            hintText: '123456',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('تأكيد الاستلام')),
        ],
      ),
    );
    if (ok == true && otpCtrl.text.trim().isNotEmpty) {
      try {
        await widget.dio.rpc('confirm_warehouse_transfer', {
          'p_id': t.id,
          'p_code': otpCtrl.text.trim(),
        });
        _toast('تم تأكيد الاستلام وتحديث أرصدة المستودعين', bg: MastoColors.success);
      } catch (e) {
        _toast('رمز التحقق غير صحيح أو تعذر التأكيد', bg: MastoColors.danger);
      }
    }
    otpCtrl.dispose();
  }

  Future<void> _revealCode(WarehouseTransfer t) async {
    try {
      final res = await widget.dio.rpc('get_transfer_verification_code', {'p_id': t.id});
      final code = res.data?.toString();
      if (code != null && code.isNotEmpty) {
        setState(() {
          _generatedOtp = code;
          _generatedCode = t.transferCode;
        });
      }
    } catch (_) {
      _toast('رمز التحقق متاح للمستودع المصدر أو الإدارة فقط', bg: MastoColors.returnAmber);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('المناقلة بين المستودعات'),
        actions: [
          IconButton(
            tooltip: 'تصدير Excel',
            onPressed: () async {
              final all = await widget.db.select(widget.db.warehouseTransfers).get();
              if (all.isEmpty) return;
              final fmt = DateFormat('dd/MM/yyyy HH:mm');
              await MastoExcelExporter.exportAndShare(
                fileName: 'transfers.xlsx',
                sheetName: 'المناقلات',
                headers: ['الكود', 'الوزن الإجمالي (كغ)', 'السائق', 'المركبة', 'الحالة', 'التاريخ'],
                rows: all
                    .map((t) => [t.transferCode ?? '', t.totalWeight, t.driverName, t.vehicleNumber, t.status, fmt.format(t.createdAt.toLocal())])
                    .toList(),
              );
            },
            icon: const Icon(Icons.download_rounded, color: MastoColors.primary),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          if (_generatedOtp != null) ...[
            Card(
              color: MastoColors.copper.withValues(alpha: 0.12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(
                      'رمز التحقق للمناقلة ${_generatedCode ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.w800, color: MastoColors.copper),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _generatedOtp!,
                          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 6),
                        ),
                        IconButton(
                          icon: const Icon(Icons.copy),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: _generatedOtp!));
                            _toast('تم نسخ رمز التحقق');
                          },
                        ),
                      ],
                    ),
                    const Text(
                      'لا تُحدَّث الأرصدة إلا بعد إدخال هذا الرمز في مستودع الوجهة.',
                      style: TextStyle(fontSize: 11),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('طلب مناقلة جديد', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    StreamBuilder<List<Warehouse>>(
                      stream: widget.db.select(widget.db.warehouses).watch(),
                      builder: (_, snap) {
                        final list = (snap.data ?? []).where((w) => w.active && w.id != widget.currentWarehouseId).toList();
                        return DropdownButtonFormField<String>(
                          initialValue: list.any((w) => w.id == _destWarehouseId) ? _destWarehouseId : null,
                          decoration: const InputDecoration(labelText: 'المستودع الوجهة *'),
                          items: list.map((w) => DropdownMenuItem(value: w.id, child: Text(w.name))).toList(),
                          onChanged: (v) => setState(() => _destWarehouseId = v),
                          validator: (v) => (v == null || v.isEmpty) ? 'اختر المستودع الوجهة' : null,
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    StreamBuilder<List<Material>>(
                      stream: widget.materialsRepo.watchMaterials(),
                      builder: (_, snap) {
                        final mats = snap.data ?? [];
                        return DropdownButtonFormField<String>(
                          initialValue: _material,
                          decoration: const InputDecoration(labelText: 'نوع المادة *'),
                          items: mats.map((m) => DropdownMenuItem(value: m.name, child: Text(m.name))).toList(),
                          onChanged: (v) => setState(() => _material = v),
                          validator: (v) => (v == null || v.isEmpty) ? 'اختر المادة' : null,
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _specCtrl,
                            decoration: const InputDecoration(labelText: 'المواصفة'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _weightCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'الوزن (كغ) *'),
                            validator: (v) {
                              final n = double.tryParse(v?.trim() ?? '');
                              return (n == null || n <= 0) ? 'وزن غير صالح' : null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    StreamBuilder<List<DirectoryEntry>>(
                      stream: widget.directoryRepo.watchByKind('driver'),
                      builder: (_, snap) {
                        final list = snap.data ?? [];
                        return DropdownButtonFormField<String>(
                          initialValue: list.any((e) => e.name == _driver) ? _driver : null,
                          decoration: const InputDecoration(labelText: 'اسم السائق'),
                          items: list.map((e) => DropdownMenuItem(value: e.name, child: Text(e.name))).toList(),
                          onChanged: (v) => setState(() => _driver = v),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    StreamBuilder<List<DirectoryEntry>>(
                      stream: widget.directoryRepo.watchByKind('vehicle'),
                      builder: (_, snap) {
                        final list = snap.data ?? [];
                        return DropdownButtonFormField<String>(
                          initialValue: list.any((e) => e.name == _vehicle) ? _vehicle : null,
                          decoration: const InputDecoration(labelText: 'رقم المركبة'),
                          items: list.map((e) => DropdownMenuItem(value: e.name, child: Text(e.name))).toList(),
                          onChanged: (v) => setState(() => _vehicle = v),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _notesCtrl,
                      decoration: const InputDecoration(labelText: 'ملاحظات'),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      onPressed: _submitting ? null : _createTransfer,
                      icon: const Icon(Icons.swap_horiz_rounded),
                      label: const Text('إنشاء المناقلة وتوليد رمز التحقق'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _query = v),
            decoration: const InputDecoration(
              hintText: 'بحث برمز المناقلة أو السائق أو المركبة...',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (key, label) in [
                  ('all', 'الكل'),
                  ('pending', 'بانتظار الاستلام'),
                  ('completed', 'مكتملة'),
                  ('cancelled', 'ملغاة'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: _statusFilter == key,
                      onSelected: (_) => setState(() => _statusFilter = key),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          StreamBuilder<List<WarehouseTransfer>>(
            stream: widget.db.select(widget.db.warehouseTransfers).watch(),
            builder: (_, snap) {
              final all = snap.data ?? [];
              final q = _query.trim().toLowerCase();
              final rows = all.where((t) {
                if (_statusFilter != 'all' && t.status != _statusFilter) return false;
                if (q.isEmpty) return true;
                return [t.transferCode, t.driverName, t.vehicleNumber, t.notes]
                    .whereType<String>()
                    .any((v) => v.toLowerCase().contains(q));
              }).toList();
              if (rows.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('لا توجد طلبات مناقلة')),
                );
              }
              return Column(
                children: rows.map((t) {
                  final canConfirm = t.status == 'pending' && (widget.isAdmin || widget.currentWarehouseId == t.destinationWarehouseId);
                  final canReveal = t.status == 'pending' && (widget.isAdmin || widget.currentWarehouseId == t.sourceWarehouseId);
                  final items = (jsonDecode(t.itemsJson) as List?) ?? [];
                  return Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        showModalBottomSheet<void>(
                          context: context,
                          backgroundColor: Theme.of(context).cardColor,
                          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                          builder: (ctx) => SafeArea(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 18, 16, 22),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text('تفاصيل المناقلة ${t.transferCode ?? ''}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary)),
                                  const SizedBox(height: 10),
                                  Text('الوزن الإجمالي: ${NumberFormat('#,##0.##').format(t.totalWeight)} كغ'),
                                  Text('السائق: ${t.driverName} · المركبة: ${t.vehicleNumber}'),
                                  Text('الحالة: ${t.status == 'pending' ? 'بانتظار الاستلام' : (t.status == 'completed' ? 'مكتملة' : 'ملغاة')}'),
                                  if (t.notes.isNotEmpty) Text('ملاحظات: ${t.notes}'),
                                  const Divider(height: 18),
                                  const Text('الأصناف:', style: TextStyle(fontWeight: FontWeight.w800)),
                                  const SizedBox(height: 6),
                                  for (final it in items)
                                    if (it is Map)
                                      Padding(
                                        padding: const EdgeInsets.only(bottom: 4),
                                        child: Text('• ${it['material'] ?? ''} (${it['material_spec'] ?? '—'}) — ${it['weight'] ?? 0} كغ'),
                                      ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(t.transferCode ?? '—', style: const TextStyle(fontWeight: FontWeight.w800, color: MastoColors.copper)),
                                const Spacer(),
                                Text(
                                  t.status == 'pending' ? 'بانتظار الاستلام' : (t.status == 'completed' ? 'مكتملة' : 'ملغاة'),
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text('${NumberFormat('#,##0.##').format(t.totalWeight)} كغ · ${items.length} صنف'),
                            Text(
                              '${t.driverName} / ${t.vehicleNumber} · ${DateFormat('dd/MM/yyyy HH:mm').format(t.createdAt.toLocal())}',
                              style: const TextStyle(fontSize: 11, color: Colors.grey),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                if (canConfirm)
                                  ElevatedButton.icon(
                                    onPressed: () => _confirmWithOtp(t),
                                    icon: const Icon(Icons.verified_user_outlined, size: 18),
                                    label: const Text('تأكيد بالرمز'),
                                    style: ElevatedButton.styleFrom(minimumSize: const Size(120, 40)),
                                  ),
                                if (canReveal)
                                  OutlinedButton.icon(
                                    onPressed: () => _revealCode(t),
                                    icon: const Icon(Icons.visibility_outlined, size: 18),
                                    label: const Text('عرض الرمز'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
