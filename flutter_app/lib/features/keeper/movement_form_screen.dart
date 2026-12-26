import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../core/catalog/steel_catalog.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_shell.dart';
import '../../data/local/app_database.dart' as db;
import '../../data/repositories/masto_repositories.dart';

/// شاشة تسجيل الوارد / الصادر المطابقة 100% للموقع (Offline-First):
/// - كتالوج أصناف الحديد التفاعلي (`SteelCatalog`) مع حقول المواصفات المعتمدة على الصنف.
/// - قوائم منسدلة مرتبطة بقاعدة البيانات المحلية مع زر `+` لإضافة مورد/عميل/سائق/مركبة فوراً.
/// - حقول إلزامية:
///   * الوارد: اسم المورّد + السائق + المركبة.
///   * الصادر: اسم العميل + السائق + المركبة.
class MovementFormScreen extends ConsumerStatefulWidget {
  const MovementFormScreen({
    super.key,
    required this.isImport,
    required this.warehouseId,
    required this.userId,
    required this.userName,
    required this.movementRepo,
    required this.directoryRepo,
    required this.materialsRepo,
  });

  final bool isImport;
  final String warehouseId;
  final String userId;
  final String userName;
  final MovementRepository movementRepo;
  final DirectoryRepository directoryRepo;
  final MaterialsRepository materialsRepo;

  @override
  ConsumerState<MovementFormScreen> createState() => _MovementFormScreenState();
}

class _MovementFormScreenState extends ConsumerState<MovementFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _weightCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  String? _material;
  final Map<String, String> _specValues = {};
  String? _party;
  String? _driver;
  String? _vehicle;
  bool _saving = false;

  @override
  void dispose() {
    _weightCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  CatalogCategory? get _activeCategory {
    if (_material == null || _material!.isEmpty) return null;
    return SteelCatalog.findCategory(_material!) ?? SteelCatalog.customCategory(_material!);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final cat = _activeCategory;
    final builtSpec = cat == null ? '' : SteelCatalog.buildSpec(cat, _specValues);
    if (cat != null && builtSpec.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أكمل جميع حقول المواصفة بشكل صحيح'), backgroundColor: MastoColors.danger),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await widget.movementRepo.recordMovement(
        kind: widget.isImport ? 'import' : 'export',
        weight: double.parse(_weightCtrl.text.trim()),
        material: _material!,
        materialSpec: builtSpec,
        partyName: _party!,
        driverName: _driver!,
        vehicleNumber: _vehicle!,
        warehouseId: widget.warehouseId,
        createdBy: widget.userId,
        createdByName: widget.userName,
        notes: _notesCtrl.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.isImport ? 'تم حفظ الوارد محلياً وسيُزامن تلقائياً' : 'تم حفظ الصادر محلياً وسيُزامن تلقائياً'),
          backgroundColor: MastoColors.success,
        ),
      );
      _weightCtrl.clear();
      _notesCtrl.clear();
      setState(() => _specValues.clear());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addDirectoryItem(String kind, String title, ValueChanged<String> onAdded) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('إضافة $title'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(labelText: title),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إضافة')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      final added = await widget.directoryRepo.addEntry(kind: kind, name: ctrl.text.trim());
      onAdded(added);
    }
    ctrl.dispose();
  }

  Future<void> _duplicateLastMovement() async {
    final kind = widget.isImport ? 'import' : 'export';
    final recent = await widget.movementRepo.watchRecent(limit: 30, warehouseId: widget.warehouseId).first;
    final match = recent.where((m) => m.kind == kind).firstOrNull;
    if (match == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('لا توجد حركة سابقة لتكرارها')));
      }
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _material = match.material;
      _party = match.partyName;
      _driver = match.driverName;
      _vehicle = match.vehicleNumber;
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم نسخ بيانات آخر ${widget.isImport ? 'وارد' : 'صادر'} — أدخل الوزن فقط'),
          backgroundColor: MastoColors.success,
        ),
      );
    }
  }

  Future<void> _scanQrAndFill() async {
    final code = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SizedBox(
        height: 300,
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('امسح رمز QR لتعبئة البيانات تلقائياً', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
            Expanded(
              child: MobileScanner(
                onDetect: (cap) {
                  final raw = cap.barcodes.firstOrNull?.rawValue;
                  if (raw != null && raw.isNotEmpty) {
                    Navigator.pop(ctx, raw);
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (code == null || code.isEmpty) return;
    final recent = await widget.movementRepo.watchRecent(limit: 500, warehouseId: widget.warehouseId).first;
    final match = recent.where((m) => (m.qrCode ?? '').toLowerCase() == code.toLowerCase()).firstOrNull;
    if (match == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('لم يتم العثور على QR: $code')));
      }
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _material = match.material;
      _weightCtrl.text = match.weight.toString();
      if (match.partyName != null && match.partyName!.isNotEmpty) _party = match.partyName;
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تمت تعبئة ${match.material} (${match.weight} كغ)'), backgroundColor: MastoColors.success),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final partyKind = widget.isImport ? 'supplier' : 'customer';
    final partyLabel = widget.isImport ? 'اسم المورّد *' : 'العميل / الجهة المستلمة *';
    final cat = _activeCategory;
    final previewSpec = cat == null ? '' : SteelCatalog.buildSpec(cat, _specValues);

    return MastoAppShell(
      title: widget.isImport ? 'تسجيل وارد جديد' : 'تسجيل صادر جديد',
      subtitle: widget.isImport ? 'تسجيل + بطاقة QR محلياً' : 'حفظ مباشر ومزامنة تلقائية',
      extraActions: [
        IconButton(
          tooltip: 'مسح QR لتعبئة تلقائية',
          onPressed: _scanQrAndFill,
          icon: const Icon(Icons.qr_code_scanner_rounded, color: MastoColors.primary),
        ),
        IconButton(
          tooltip: 'تكرار آخر حركة',
          onPressed: _duplicateLastMovement,
          icon: const Icon(Icons.copy_all_rounded, color: MastoColors.accent),
        ),
      ],
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            MastoPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _weightCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                    decoration: const InputDecoration(
                      labelText: 'الوزن (كغ) *',
                      prefixIcon: Icon(Icons.scale_outlined, color: MastoColors.primary),
                    ),
                    validator: (v) {
                      final n = double.tryParse(v?.trim() ?? '');
                      return (n == null || n <= 0) ? 'أدخل وزناً صحيحاً' : null;
                    },
                  ),
                  const SizedBox(height: 12),
                  StreamBuilder<List<db.Material>>(
                    stream: widget.materialsRepo.watchMaterials(),
                    builder: (_, snap) {
                      final names = SteelCatalog.allCategoryNames(
                        (snap.data ?? []).map((m) => m.name).toList(),
                      );
                      return Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: names.contains(_material) ? _material : null,
                              isExpanded: true,
                              decoration: const InputDecoration(labelText: 'نوع المادة *'),
                              items: names.map((n) => DropdownMenuItem(value: n, child: Text(n, overflow: TextOverflow.ellipsis))).toList(),
                              onChanged: (v) => setState(() {
                                _material = v;
                                _specValues.clear();
                              }),
                              validator: (v) => (v == null || v.isEmpty) ? 'اختر نوع المادة' : null,
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton.filledTonal(
                            tooltip: 'إضافة نوع مادة جديد',
                            onPressed: () async {
                              final ctrl = TextEditingController();
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('إضافة نوع مادة جديد'),
                                  content: TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(labelText: 'اسم المادة *')),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
                                    ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إضافة')),
                                  ],
                                ),
                              );
                              if (ok == true && ctrl.text.trim().isNotEmpty) {
                                final added = await widget.materialsRepo.addMaterial(ctrl.text.trim());
                                if (mounted) {
                                  setState(() {
                                    _material = added;
                                    _specValues.clear();
                                  });
                                }
                              }
                              ctrl.dispose();
                            },
                            icon: const Icon(Icons.add_rounded, color: MastoColors.primary),
                          ),
                        ],
                      );
                    },
                  ),
                  if (cat != null) ...[
                    const SizedBox(height: 12),
                    for (final field in cat.fields) ...[
                      _CatalogFieldInput(
                        category: cat,
                        field: field,
                        allValues: _specValues,
                        value: _specValues[field.key],
                        onChanged: (v) => setState(() {
                          if (v == null || v.isEmpty) {
                            _specValues.remove(field.key);
                          } else {
                            _specValues[field.key] = v;
                          }
                          // عند تغيير نوع البروفيل (مربع/مستطيل) نمسح الأبعاد لإعادة اختيار الصالح
                          if (cat.name == 'بروفيل' && field.key == 'type') {
                            _specValues.remove('size');
                          }
                        }),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (previewSpec.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: MastoColors.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: MastoColors.primary.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          'المواصفة: $previewSpec',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: MastoColors.primary),
                        ),
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            MastoPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _DirectoryDropdownWithAdd(
                    repo: widget.directoryRepo,
                    kind: partyKind,
                    label: partyLabel,
                    value: _party,
                    onChanged: (v) => setState(() => _party = v),
                    onAddTap: () => _addDirectoryItem(
                      partyKind,
                      widget.isImport ? 'مورّد جديد' : 'عميل جديد',
                      (added) => setState(() => _party = added),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _DirectoryDropdownWithAdd(
                    repo: widget.directoryRepo,
                    kind: 'driver',
                    label: 'اسم السائق *',
                    value: _driver,
                    onChanged: (v) => setState(() => _driver = v),
                    onAddTap: () => _addDirectoryItem(
                      'driver',
                      'سائق جديد',
                      (added) => setState(() => _driver = added),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _DirectoryDropdownWithAdd(
                    repo: widget.directoryRepo,
                    kind: 'vehicle',
                    label: 'رقم المركبة / السيارة *',
                    value: _vehicle,
                    onChanged: (v) => setState(() => _vehicle = v),
                    onAddTap: () => _addDirectoryItem(
                      'vehicle',
                      'رقم مركبة جديد',
                      (added) => setState(() => _vehicle = added),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'ملاحظات (اختياري)'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF14161A)))
                  : const Icon(Icons.save_rounded),
              label: Text(widget.isImport ? 'حفظ الوارد محلياً' : 'حفظ الصادر محلياً'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CatalogFieldInput extends StatelessWidget {
  const _CatalogFieldInput({
    required this.category,
    required this.field,
    required this.allValues,
    required this.value,
    required this.onChanged,
  });

  final CatalogCategory category;
  final CatalogField field;
  final Map<String, String> allValues;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final opts = SteelCatalog.optionsFor(category, field, allValues);
    if (opts.isEmpty) {
      return TextFormField(
        initialValue: value,
        keyboardType: field.numeric ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
        decoration: InputDecoration(labelText: '${field.label} *'),
        onChanged: onChanged,
        validator: (v) => SteelCatalog.validValue(category.name, field, v ?? '', allValues) ? null : 'قيمة غير صالحة',
      );
    }

    final items = [...opts];
    if (value != null && value!.isNotEmpty && !items.contains(value)) {
      items.add(value!);
    }

    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            initialValue: items.contains(value) ? value : null,
            decoration: InputDecoration(labelText: '${field.label} *'),
            items: items.map((o) => DropdownMenuItem(value: o, child: Text(o))).toList(),
            onChanged: onChanged,
            validator: (v) => (v == null || v.isEmpty) ? 'مطلوب' : null,
          ),
        ),
        const SizedBox(width: 6),
        IconButton.filledTonal(
          tooltip: 'قيمة مخصصة',
          onPressed: () async {
            final ctrl = TextEditingController();
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text('إدخال ${field.label}'),
                content: TextField(
                  controller: ctrl,
                  autofocus: true,
                  keyboardType: field.numeric ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
                ),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
                  ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('اعتماد')),
                ],
              ),
            );
            if (ok == true && ctrl.text.trim().isNotEmpty) {
              onChanged(ctrl.text.trim());
            }
            ctrl.dispose();
          },
          icon: const Icon(Icons.add_rounded, color: MastoColors.primary),
        ),
      ],
    );
  }
}

class _DirectoryDropdownWithAdd extends StatelessWidget {
  const _DirectoryDropdownWithAdd({
    required this.repo,
    required this.kind,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.onAddTap,
  });

  final DirectoryRepository repo;
  final String kind;
  final String label;
  final String? value;
  final ValueChanged<String?> onChanged;
  final VoidCallback onAddTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: StreamBuilder<List<db.DirectoryEntry>>(
            stream: repo.watchByKind(kind),
            builder: (_, snap) {
              final entries = snap.data ?? [];
              return DropdownButtonFormField<String>(
                initialValue: entries.any((e) => e.name == value) ? value : null,
                isExpanded: true,
                decoration: InputDecoration(labelText: label),
                items: entries.map((e) => DropdownMenuItem(value: e.name, child: Text(e.name, overflow: TextOverflow.ellipsis))).toList(),
                onChanged: onChanged,
                validator: (v) => (v == null || v.isEmpty) ? 'هذا الحقل إلزامي' : null,
              );
            },
          ),
        ),
        const SizedBox(width: 6),
        IconButton.filledTonal(
          tooltip: 'إضافة جديد',
          onPressed: onAddTap,
          icon: const Icon(Icons.add_rounded, color: MastoColors.primary),
        ),
      ],
    );
  }
}
