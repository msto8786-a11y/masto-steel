import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/material.dart' hide Material;
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../core/catalog/steel_catalog.dart';
import '../../core/export/excel_exporter.dart';
import '../../core/inventory/inventory_math.dart';
import '../../core/network/dio_client.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_shell.dart';
import '../../data/local/app_database.dart';
import '../../data/repositories/masto_repositories.dart';
import '../../data/sync/sync_engine.dart';

class _StockOption {
  const _StockOption({
    required this.key,
    required this.category,
    required this.material,
    required this.materialSpec,
    required this.stockClass,
    required this.balance,
  });

  final String key;
  final String category;
  final String material;
  final String materialSpec;
  final String stockClass; // standard | sheets
  final double balance;
}

class _TransferItemDraft {
  _TransferItemDraft()
      : specCtrl = TextEditingController(),
        weightCtrl = TextEditingController();

  String? category;
  String? stockKey;
  String? material;
  String stockClass = 'standard';
  final TextEditingController specCtrl;
  final TextEditingController weightCtrl;

  void dispose() {
    specCtrl.dispose();
    weightCtrl.dispose();
  }
}

/// شاشة المناقلة بين المستودعات مع رمز تحقق (OTP) من 6 أرقام — مطابقة لـ `transfers.tsx`:
/// - اختيار المستودع المصدر للإدارة، والمستودع الوجهة المختلف عنه.
/// - اختيار صنف واحد أو أكثر من الرصيد المتاح فعلياً في المستودع المصدر (عبر `InventoryMath.availableExportStock`) بـ `material`, `material_spec`, `stock_class`, `weight`.
/// - إرسال معاملات `create_warehouse_transfer` الـ 6 بالأسماء الدقيقة وعرض رسالة السيرفر الحقيقية عند أي خطأ.
class TransfersScreen extends StatefulWidget {
  const TransfersScreen({
    super.key,
    required this.db,
    required this.dio,
    required this.directoryRepo,
    required this.materialsRepo,
    required this.currentWarehouseId,
    required this.isAdmin,
    this.syncEngine,
  });

  final AppDatabase db;
  final DioClient dio;
  final DirectoryRepository directoryRepo;
  final MaterialsRepository materialsRepo;
  final String currentWarehouseId;
  final bool isAdmin;
  final SyncEngine? syncEngine;

  @override
  State<TransfersScreen> createState() => _TransfersScreenState();
}

class _TransfersScreenState extends State<TransfersScreen> {
  final _formKey = GlobalKey<FormState>();
  final _notesCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();

  String? _sourceWarehouseId;
  String? _destWarehouseId;
  final List<_TransferItemDraft> _items = [_TransferItemDraft()];
  String? _driver;
  String? _vehicle;
  String _statusFilter = 'all';
  String _query = '';
  String? _generatedOtp;
  String? _generatedCode;
  bool _submitting = false;

  String get _effectiveSource {
    if (widget.isAdmin) {
      if ((_sourceWarehouseId ?? '').isNotEmpty) return _sourceWarehouseId!;
      return widget.currentWarehouseId;
    }
    return widget.currentWarehouseId;
  }

  @override
  void dispose() {
    for (final it in _items) {
      it.dispose();
    }
    _notesCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _toast(String msg, {Color? bg}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: bg, duration: const Duration(seconds: 5)),
    );
  }

  List<_StockOption> _computeAvailableStock(List<Movement> moves, String sourceWhId) {
    if (sourceWhId.isEmpty) return [];
    final buckets = InventoryMath.availableExportStock(moves, warehouseId: sourceWhId);
    return buckets
        .map((b) => _StockOption(
              key: b.key,
              category: b.category,
              material: b.material,
              materialSpec: b.spec,
              stockClass: b.stockClass == 'sheets' ? 'sheets' : 'standard',
              balance: b.balance,
            ))
        .toList();
  }

  Future<void> _createTransfer() async {
    if (!_formKey.currentState!.validate()) return;

    final sourceId = _effectiveSource.trim();
    final destId = (_destWarehouseId ?? '').trim();

    if (sourceId.isEmpty) {
      _toast('حدد المستودع المصدر أولاً', bg: MastoColors.danger);
      return;
    }
    if (destId.isEmpty || destId == sourceId) {
      _toast('اختر مستودع وجهة مختلفاً عن المستودع المصدر', bg: MastoColors.danger);
      return;
    }

    final cleanItems = <Map<String, dynamic>>[];
    for (var i = 0; i < _items.length; i++) {
      final it = _items[i];
      final mat = (it.material ?? '').trim();
      final weight = double.tryParse(it.weightCtrl.text.trim());
      if (mat.isEmpty || weight == null || weight <= 0) {
        _toast('أكمل المادة والوزن الموجب للبند رقم ${i + 1}', bg: MastoColors.danger);
        return;
      }
      final spec = it.specCtrl.text.trim();
      cleanItems.add({
        'material': mat,
        'material_spec': spec.isEmpty ? null : spec,
        'stock_class': it.stockClass == 'sheets' ? 'sheets' : 'standard',
        'weight': weight,
      });
    }

    setState(() => _submitting = true);
    try {
      final res = await widget.dio.rpc('create_warehouse_transfer', {
        'p_dest': destId,
        'p_items': cleanItems,
        'p_driver': (_driver ?? '').trim(),
        'p_vehicle': (_vehicle ?? '').trim(),
        'p_notes': _notesCtrl.text.trim(),
        'p_source': widget.isAdmin ? sourceId : null,
      });

      final data = (res.data is Map) ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{};
      for (final it in _items) {
        it.dispose();
      }
      setState(() {
        _generatedOtp = data['verification_code']?.toString();
        _generatedCode = data['transfer_code']?.toString();
        _items
          ..clear()
          ..add(_TransferItemDraft());
        _notesCtrl.clear();
      });
      await widget.syncEngine?.syncNow(force: true);
      _toast('تم إنشاء طلب المناقلة ${_generatedCode ?? ''}', bg: MastoColors.success);
    } on DioException catch (e) {
      final serverMsg = DioClient.formatError(e);
      final raw = e.response?.data;
      _toast('تعذر إنشاء المناقلة: ${serverMsg.isNotEmpty ? serverMsg : (raw ?? e.message)}', bg: MastoColors.danger);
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
          decoration: const InputDecoration(labelText: 'رمز التحقق (6 أرقام)', hintText: '123456'),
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
        await widget.syncEngine?.syncNow(force: true);
        _toast('تم تأكيد الاستلام وتحديث أرصدة المستودعين', bg: MastoColors.success);
      } on DioException catch (e) {
        final serverMsg = DioClient.formatError(e);
        _toast('تعذر التأكيد: ${serverMsg.isNotEmpty ? serverMsg : (e.response?.data ?? e.message)}', bg: MastoColors.danger);
      } catch (e) {
        _toast('تعذر التأكيد: $e', bg: MastoColors.danger);
      }
    }
    otpCtrl.dispose();
  }

  Future<void> _cancelTransfer(WarehouseTransfer t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('إلغاء المناقلة ${t.transferCode ?? ''}'),
        content: const Text('هل تريد إلغاء طلب المناقلة هذا؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('تراجع')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: MastoColors.danger, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تأكيد الإلغاء'),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await widget.dio.rpc('cancel_warehouse_transfer', {
          'p_id': t.id,
          'p_reason': 'إلغاء من تطبيق الهاتف',
        });
        await widget.syncEngine?.syncNow(force: true);
        _toast('تم إلغاء طلب المناقلة', bg: MastoColors.success);
      } on DioException catch (e) {
        _toast('تعذر الإلغاء: ${DioClient.formatError(e)}', bg: MastoColors.danger);
      }
    }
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
    } on DioException catch (e) {
      _toast('تعذر عرض الرمز: ${DioClient.formatError(e)}', bg: MastoColors.returnAmber);
    } catch (_) {
      _toast('رمز التحقق متاح للمستودع المصدر أو الإدارة فقط', bg: MastoColors.returnAmber);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.##');
    return MastoAppShell(
      title: 'المناقلة بين المستودعات',
      subtitle: 'نقل مخزون مع رمز تحقق (OTP)',
      extraActions: [
        IconButton(
          tooltip: 'تصدير Excel',
          onPressed: () async {
            final all = await widget.db.select(widget.db.warehouseTransfers).get();
            if (all.isEmpty) return;
            final dateFmt = DateFormat('dd/MM/yyyy HH:mm');
            await MastoExcelExporter.exportAndShare(
              fileName: 'transfers.xlsx',
              sheetName: 'المناقلات',
              headers: ['الكود', 'الوزن الإجمالي (كغ)', 'السائق', 'المركبة', 'الحالة', 'التاريخ'],
              rows: all
                  .map((t) => [t.transferCode ?? '', t.totalWeight, t.driverName, t.vehicleNumber, t.status, dateFmt.format(t.createdAt.toLocal())])
                  .toList(),
            );
          },
          icon: const Icon(Icons.download_rounded, color: MastoColors.primary),
        ),
      ],
      body: StreamBuilder<List<Warehouse>>(
        stream: widget.db.select(widget.db.warehouses).watch(),
        builder: (_, whSnap) => StreamBuilder<List<Movement>>(
          stream: widget.db.select(widget.db.movements).watch(),
          builder: (_, movSnap) {
            final warehouses = (whSnap.data ?? []).where((w) => w.active).toList();
            String whName(String id) => warehouses.where((w) => w.id == id).map((w) => w.name).firstOrNull ?? '—';
            final sourceId = _effectiveSource;
            final destOptions = warehouses.where((w) => w.id != sourceId).toList();
            final availableStock = _computeAvailableStock(movSnap.data ?? [], sourceId);

            return ListView(
              padding: const EdgeInsets.all(14),
              children: [
                if (_generatedOtp != null) ...[
                  MastoPanel(
                    borderColor: MastoColors.primary,
                    child: Column(
                      children: [
                        Text(
                          'رمز التحقق للمناقلة ${_generatedCode ?? ''}',
                          style: const TextStyle(fontWeight: FontWeight.w800, color: MastoColors.primary),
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
                                _toast('تم نسخ رمز التحقق', bg: MastoColors.success);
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
                  const SizedBox(height: 12),
                ],
                MastoPanel(
                  padding: const EdgeInsets.all(14),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('طلب مناقلة جديد', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: MastoColors.primary)),
                        const SizedBox(height: 12),
                        if (widget.isAdmin) ...[
                          DropdownButtonFormField<String>(
                            initialValue: warehouses.any((w) => w.id == sourceId) ? sourceId : null,
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'المستودع المصدر *'),
                            items: warehouses.map((w) => DropdownMenuItem(value: w.id, child: Text(w.name))).toList(),
                            onChanged: (v) {
                              setState(() {
                                _sourceWarehouseId = v;
                                if (_destWarehouseId == v) _destWarehouseId = null;
                                for (final it in _items) {
                                  it.category = null;
                                  it.stockKey = null;
                                  it.material = null;
                                  it.specCtrl.clear();
                                  it.stockClass = 'standard';
                                }
                              });
                            },
                            validator: (v) => (v == null || v.isEmpty) ? 'اختر المستودع المصدر' : null,
                          ),
                          const SizedBox(height: 10),
                        ],
                        DropdownButtonFormField<String>(
                          initialValue: destOptions.any((w) => w.id == _destWarehouseId) ? _destWarehouseId : null,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'المستودع الوجهة *'),
                          items: destOptions.map((w) => DropdownMenuItem(value: w.id, child: Text(w.name))).toList(),
                          onChanged: (v) => setState(() => _destWarehouseId = v),
                          validator: (v) => (v == null || v.isEmpty) ? 'اختر المستودع الوجهة' : null,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('الأصناف المطلوب نقلها (${_items.length})', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                            TextButton.icon(
                              onPressed: () => setState(() => _items.add(_TransferItemDraft())),
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('إضافة صنف'),
                            ),
                          ],
                        ),
                        for (var i = 0; i < _items.length; i++) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              border: Border.all(color: context.mastoBorder),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('صنف #${i + 1}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                                    if (_items.length > 1)
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => setState(() {
                                          _items[i].dispose();
                                          _items.removeAt(i);
                                        }),
                                        icon: const Icon(Icons.delete_outline_rounded, color: MastoColors.danger, size: 18),
                                      ),
                                  ],
                                ),
                                if (availableStock.isNotEmpty) ...[
                                  Builder(
                                    builder: (_) {
                                      final categories = availableStock.map((s) => s.category).toSet().toList()..sort();
                                      final selectedCat = categories.contains(_items[i].category) ? _items[i].category : null;
                                      final catStock = selectedCat == null
                                          ? const <_StockOption>[]
                                          : availableStock.where((s) => s.category == selectedCat).toList();
                                      return Column(
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: [
                                          DropdownButtonFormField<String>(
                                            initialValue: selectedCat,
                                            isExpanded: true,
                                            decoration: const InputDecoration(labelText: 'اختر التصنيف / الصنف أولاً *', isDense: true),
                                            items: categories
                                                .map((cat) {
                                                  final count = availableStock.where((s) => s.category == cat).length;
                                                  return DropdownMenuItem(value: cat, child: Text('$cat ($count)'));
                                                })
                                                .toList(),
                                            onChanged: (cat) {
                                              setState(() {
                                                _items[i].category = cat;
                                                _items[i].stockKey = null;
                                                _items[i].material = null;
                                                _items[i].specCtrl.clear();
                                                _items[i].stockClass = 'standard';
                                              });
                                            },
                                            validator: (v) => (v == null || v.isEmpty) ? 'اختر التصنيف أولاً' : null,
                                          ),
                                          const SizedBox(height: 8),
                                          DropdownButtonFormField<String>(
                                            initialValue: catStock.any((s) => s.key == _items[i].stockKey) ? _items[i].stockKey : null,
                                            isExpanded: true,
                                            itemHeight: null,
                                            menuMaxHeight: 360,
                                            decoration: InputDecoration(
                                              labelText: selectedCat == null ? 'اختر التصنيف أولاً لعرض المواد' : 'اختر المادة والمواصفة ($selectedCat) *',
                                              isDense: true,
                                            ),
                                            selectedItemBuilder: (ctx) => catStock
                                                .map((s) {
                                                  final shortTitle = SteelCatalog.shortMaterialTitle(
                                                    s.material,
                                                    s.materialSpec,
                                                    stockClass: s.stockClass,
                                                  );
                                                  final dims = SteelCatalog.dimensionsOnlySpec(
                                                    s.material,
                                                    s.materialSpec,
                                                    stockClass: s.stockClass,
                                                  );
                                                  return Align(
                                                    alignment: AlignmentDirectional.centerStart,
                                                    child: Text(
                                                      '$shortTitle${dims.isNotEmpty ? ' · $dims' : ''} (${fmt.format(s.balance)} كغ)',
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  );
                                                })
                                                .toList(),
                                            items: catStock
                                                .map((s) {
                                                  final shortTitle = SteelCatalog.shortMaterialTitle(
                                                    s.material,
                                                    s.materialSpec,
                                                    stockClass: s.stockClass,
                                                  );
                                                  final dims = SteelCatalog.dimensionsOnlySpec(
                                                    s.material,
                                                    s.materialSpec,
                                                    stockClass: s.stockClass,
                                                  );
                                                  return DropdownMenuItem(
                                                    value: s.key,
                                                    child: Padding(
                                                      padding: const EdgeInsets.symmetric(vertical: 6),
                                                      child: Row(
                                                        children: [
                                                          Expanded(
                                                            child: Column(
                                                              crossAxisAlignment: CrossAxisAlignment.start,
                                                              mainAxisSize: MainAxisSize.min,
                                                              children: [
                                                                Text(shortTitle, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                                                                if (dims.isNotEmpty)
                                                                  Text(
                                                                    dims,
                                                                    style: TextStyle(fontSize: 11.5, color: context.mastoMutedFg),
                                                                    softWrap: true,
                                                                  ),
                                                              ],
                                                            ),
                                                          ),
                                                          const SizedBox(width: 8),
                                                          Text(
                                                            '${fmt.format(s.balance)} كغ',
                                                            style: const TextStyle(
                                                              fontSize: 12,
                                                              fontWeight: FontWeight.w900,
                                                              color: MastoColors.primary,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  );
                                                })
                                                .toList(),
                                            onChanged: selectedCat == null
                                                ? null
                                                : (k) {
                                                    if (k == null) return;
                                                    final hit = catStock.firstWhere((s) => s.key == k);
                                                    setState(() {
                                                      _items[i].stockKey = hit.key;
                                                      _items[i].material = hit.material;
                                                      _items[i].specCtrl.text = hit.materialSpec;
                                                      _items[i].stockClass = hit.stockClass;
                                                    });
                                                  },
                                            validator: (_) => (_items[i].material == null || _items[i].material!.isEmpty) ? 'اختر المادة من المخزون' : null,
                                          ),
                                          const SizedBox(height: 8),
                                        ],
                                      );
                                    },
                                  ),
                                ] else ...[
                                  StreamBuilder<List<Material>>(
                                    stream: widget.materialsRepo.watchMaterials(),
                                    builder: (_, snap) {
                                      final mats = SteelCatalog.allCategoryNames((snap.data ?? []).map((m) => m.name).toList());
                                      return DropdownButtonFormField<String>(
                                        initialValue: mats.contains(_items[i].material) ? _items[i].material : null,
                                        isExpanded: true,
                                        decoration: const InputDecoration(labelText: 'نوع المادة *', isDense: true),
                                        items: mats.map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                                        onChanged: (v) => setState(() => _items[i].material = v),
                                        validator: (v) => (v == null || v.isEmpty) ? 'اختر المادة' : null,
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 8),
                                  TextFormField(
                                    controller: _items[i].specCtrl,
                                    decoration: const InputDecoration(labelText: 'المواصفة', isDense: true),
                                  ),
                                  const SizedBox(height: 8),
                                ],
                                TextFormField(
                                  controller: _items[i].weightCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: const InputDecoration(labelText: 'الوزن المنقول (كغ) *', isDense: true),
                                  validator: (v) {
                                    final n = double.tryParse(v?.trim() ?? '');
                                    return (n == null || n <= 0) ? 'أدخل وزناً موجباً' : null;
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                        StreamBuilder<List<DirectoryEntry>>(
                          stream: widget.directoryRepo.watchByKind('driver'),
                          builder: (_, snap) {
                            final list = snap.data ?? [];
                            return DropdownButtonFormField<String>(
                              initialValue: list.any((e) => e.name == _driver) ? _driver : null,
                              isExpanded: true,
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
                              isExpanded: true,
                              decoration: const InputDecoration(labelText: 'رقم المركبة'),
                              items: list.map((e) => DropdownMenuItem(value: e.name, child: Text(e.name))).toList(),
                              onChanged: (v) => setState(() => _vehicle = v),
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                        TextFormField(controller: _notesCtrl, decoration: const InputDecoration(labelText: 'ملاحظات')),
                        const SizedBox(height: 14),
                        ElevatedButton.icon(
                          onPressed: _submitting ? null : _createTransfer,
                          icon: _submitting
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.swap_horiz_rounded),
                          label: const Text('إنشاء المناقلة وتوليد رمز التحقق'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(hintText: 'بحث برمز المناقلة أو السائق أو المركبة...', prefixIcon: Icon(Icons.search)),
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
                          child: ChoiceChip(label: Text(label), selected: _statusFilter == key, onSelected: (_) => setState(() => _statusFilter = key)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                StreamBuilder<List<WarehouseTransfer>>(
                  stream: (widget.db.select(widget.db.warehouseTransfers)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
                  builder: (_, snap) {
                    final all = snap.data ?? [];
                    final q = _query.trim().toLowerCase();
                    final rows = all.where((t) {
                      if (_statusFilter != 'all' && t.status != _statusFilter) return false;
                      if (q.isEmpty) return true;
                      return [t.transferCode, t.driverName, t.vehicleNumber, t.notes, whName(t.sourceWarehouseId), whName(t.destinationWarehouseId)]
                          .whereType<String>()
                          .any((v) => v.toLowerCase().contains(q));
                    }).toList();
                    if (rows.isEmpty) {
                      return const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('لا توجد طلبات مناقلة')));
                    }
                    return Column(
                      children: rows.map((t) {
                        final canConfirm = t.status == 'pending' && (widget.isAdmin || widget.currentWarehouseId == t.destinationWarehouseId);
                        final canReveal = t.status == 'pending' && (widget.isAdmin || widget.currentWarehouseId == t.sourceWarehouseId);
                        final items = (jsonDecode(t.itemsJson) as List?) ?? [];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: MastoPanel(
                            onTap: () {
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
                                        Text('تفاصيل المناقلة ${t.transferCode ?? ''}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary)),
                                        const SizedBox(height: 10),
                                        Text('من: ${whName(t.sourceWarehouseId)} ← إلى: ${whName(t.destinationWarehouseId)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                        Text('الوزن الإجمالي: ${fmt.format(t.totalWeight)} كغ'),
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
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(t.transferCode ?? '—', style: const TextStyle(fontWeight: FontWeight.w800, color: MastoColors.primary)),
                                    const Spacer(),
                                    Text(
                                      t.status == 'pending' ? 'بانتظار الاستلام' : (t.status == 'completed' ? 'مكتملة' : 'ملغاة'),
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text('${whName(t.sourceWarehouseId)} ← ${whName(t.destinationWarehouseId)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                                Text('${fmt.format(t.totalWeight)} كغ · ${items.length} صنف'),
                                Text(
                                  '${t.driverName} / ${t.vehicleNumber} · ${DateFormat('dd/MM/yyyy HH:mm').format(t.createdAt.toLocal())}',
                                  style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    if (canConfirm)
                                      ElevatedButton.icon(
                                        onPressed: () => _confirmWithOtp(t),
                                        icon: const Icon(Icons.verified_user_outlined, size: 18),
                                        label: const Text('تأكيد بالرمز'),
                                        style: ElevatedButton.styleFrom(minimumSize: const Size(120, 38)),
                                      ),
                                    if (canReveal)
                                      OutlinedButton.icon(
                                        onPressed: () => _revealCode(t),
                                        icon: const Icon(Icons.visibility_outlined, size: 18),
                                        label: const Text('عرض الرمز'),
                                        style: OutlinedButton.styleFrom(minimumSize: const Size(110, 38)),
                                      ),
                                    if (canReveal)
                                      OutlinedButton.icon(
                                        onPressed: () => _cancelTransfer(t),
                                        icon: const Icon(Icons.cancel_outlined, size: 18, color: MastoColors.danger),
                                        label: const Text('إلغاء', style: TextStyle(color: MastoColors.danger)),
                                        style: OutlinedButton.styleFrom(minimumSize: const Size(90, 38)),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
