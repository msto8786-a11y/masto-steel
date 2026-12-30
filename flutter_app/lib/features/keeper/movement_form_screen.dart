import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../../core/catalog/steel_catalog.dart';
import '../../core/inventory/inventory_math.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_qr_scanner.dart';
import '../../core/widgets/masto_shell.dart';
import '../../data/local/app_database.dart' as db;
import '../../data/repositories/masto_repositories.dart';

/// شاشة تسجيل الوارد / الصادر المطابقة 100% للموقع (Offline-First):
/// - في الوارد: كتالوج أصناف الحديد (`SteelCatalog`) مع ضبط `stockClass = 'sheets'` للألواح.
/// - في الصادر: اختيار من المخزون المتوفر فعلياً (`InventoryMath.availableExportStock`)
///   مع الحفاظ على `(material, materialSpec, stockClass)` الدقيقة حتى يُخصم الصادر من الرصيد الصحيح
///   (خصوصاً الألواح المدرفلة من الرول).
/// - تصوير أو إرفاق صورة الوزن إلزامي لأمين المستودع في الواردات والصادرات.
class MovementFormScreen extends ConsumerStatefulWidget {
  const MovementFormScreen({
    super.key,
    required this.isImport,
    required this.warehouseId,
    required this.userId,
    required this.userName,
    required this.database,
    required this.movementRepo,
    required this.directoryRepo,
    required this.materialsRepo,
    this.requireWeightPhoto = true,
  });

  final bool isImport;
  final String warehouseId;
  final String userId;
  final String userName;
  final db.AppDatabase database;
  final MovementRepository movementRepo;
  final DirectoryRepository directoryRepo;
  final MaterialsRepository materialsRepo;
  final bool requireWeightPhoto;

  @override
  ConsumerState<MovementFormScreen> createState() => _MovementFormScreenState();
}

class _MovementFormScreenState extends ConsumerState<MovementFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _weightCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _picker = ImagePicker();
  final _uuid = const Uuid();

  // حقول الوارد
  String? _material;
  final Map<String, String> _specValues = {};

  // حقول الصادر (من المخزون المتوفر)
  String? _exportCategory;
  String? _exportBucketKey;

  // الحقول المشتركة
  String? _party;
  String? _driver;
  String? _vehicle;
  String? _weightPhotoPath;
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

  Future<void> _pickWeightPhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 78,
        maxWidth: 1600,
      );
      if (picked == null) return;
      final docsDir = await getApplicationDocumentsDirectory();
      final photosDir = Directory(p.join(docsDir.path, 'pending_weight_photos'));
      if (!await photosDir.exists()) {
        await photosDir.create(recursive: true);
      }
      final ext = p.extension(picked.path).isNotEmpty ? p.extension(picked.path) : '.jpg';
      final savedPath = p.join(photosDir.path, '${_uuid.v4()}$ext');
      await File(picked.path).copy(savedPath);
      if (!mounted) return;
      setState(() => _weightPhotoPath = savedPath);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر التقاط/اختيار صورة الوزن: $e'), backgroundColor: MastoColors.danger),
      );
    }
  }

  Future<void> _save({InventoryBucket? selectedExportBucket}) async {
    if (!_formKey.currentState!.validate()) return;

    if (widget.requireWeightPhoto && (_weightPhotoPath == null || _weightPhotoPath!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تصوير أو إرفاق صورة الوزن إجباري قبل الحفظ'),
          backgroundColor: MastoColors.danger,
        ),
      );
      return;
    }

    final weight = double.parse(_weightCtrl.text.trim());
    late final String finalMaterial;
    late final String finalSpec;
    late final String finalStockClass;

    if (widget.isImport) {
      final cat = _activeCategory;
      final builtSpec = cat == null ? '' : SteelCatalog.buildSpec(cat, _specValues);
      if (cat != null && builtSpec.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('أكمل جميع حقول المواصفة بشكل صحيح'), backgroundColor: MastoColors.danger),
        );
        return;
      }
      finalMaterial = _material!;
      finalSpec = builtSpec;
      finalStockClass = SteelCatalog.inventoryCategory(finalMaterial, 'standard') == 'لوح حديد'
          ? 'sheets'
          : 'standard';
    } else {
      if (selectedExportBucket == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('اختر الصنف والمواصفة من المخزون المتوفر'), backgroundColor: MastoColors.danger),
        );
        return;
      }
      if (weight > selectedExportBucket.balance + 0.001) {
        final fmt = NumberFormat('#,##0.##');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('الوزن أكبر من المتوفر (${fmt.format(selectedExportBucket.balance)} كغ)'),
            backgroundColor: MastoColors.danger,
          ),
        );
        return;
      }
      finalMaterial = selectedExportBucket.material;
      finalSpec = selectedExportBucket.spec;
      finalStockClass = selectedExportBucket.stockClass;
    }

    setState(() => _saving = true);
    try {
      await widget.movementRepo.recordMovement(
        kind: widget.isImport ? 'import' : 'export',
        weight: weight,
        material: finalMaterial,
        materialSpec: finalSpec,
        stockClass: finalStockClass,
        partyName: _party!,
        driverName: _driver!,
        vehicleNumber: _vehicle!,
        warehouseId: widget.warehouseId,
        createdBy: widget.userId,
        createdByName: widget.userName,
        notes: _notesCtrl.text.trim(),
        localImagePath: _weightPhotoPath,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.isImport ? 'تم حفظ الوارد محلياً وسيُزامن تلقائياً' : 'تم حفظ الصادر وخصمه من الرصيد محلياً'),
          backgroundColor: MastoColors.success,
        ),
      );
      _weightCtrl.clear();
      _notesCtrl.clear();
      setState(() {
        _specValues.clear();
        _exportBucketKey = null;
        _weightPhotoPath = null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: MastoColors.danger),
      );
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

  Widget _buildWeightPhotoSection() {
    final hasPhoto = _weightPhotoPath != null && _weightPhotoPath!.isNotEmpty && File(_weightPhotoPath!).existsSync();
    return MastoPanel(
      borderColor: hasPhoto
          ? MastoColors.success.withValues(alpha: 0.45)
          : (widget.requireWeightPhoto ? MastoColors.primary.withValues(alpha: 0.5) : null),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                hasPhoto ? Icons.check_circle_rounded : Icons.camera_alt_outlined,
                color: hasPhoto ? MastoColors.success : MastoColors.primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.requireWeightPhoto ? 'صورة الوزن (إجباري) *' : 'صورة الوزن (اختياري)',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
              ),
              if (hasPhoto)
                TextButton.icon(
                  onPressed: () => setState(() => _weightPhotoPath = null),
                  icon: const Icon(Icons.delete_outline_rounded, size: 16, color: MastoColors.danger),
                  label: const Text('حذف', style: TextStyle(color: MastoColors.danger, fontSize: 12)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (hasPhoto) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.file(
                File(_weightPhotoPath!),
                height: 170,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 8),
          ] else
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'صوّر القبان/الميزان أو أرفق صورة واضحة للوزن قبل الحفظ.',
                style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _saving ? null : () => _pickWeightPhoto(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_rounded, size: 18),
                  label: Text(hasPhoto ? 'إعادة التصوير' : 'التقاط صورة'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _saving ? null : () => _pickWeightPhoto(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('من المعرض'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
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
      if (widget.isImport) {
        _material = match.material;
      } else {
        _exportCategory = SteelCatalog.inventoryCategory(match.material, match.stockClass);
        _exportBucketKey = InventoryMath.bucketKey(match.material, match.materialSpec, match.stockClass);
      }
      _party = match.partyName;
      _driver = match.driverName;
      _vehicle = match.vehicleNumber;
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم نسخ بيانات آخر ${widget.isImport ? 'وارد' : 'صادر'} — أدخل الوزن وصورة الوزن'),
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
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Text('امسح رمز QR لتعبئة البيانات تلقائياً', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
            MastoQrScannerView(
              height: 250,
              onDetect: (raw) => Navigator.pop(ctx, raw),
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
      if (widget.isImport) {
        _material = match.material;
      } else {
        _exportCategory = SteelCatalog.inventoryCategory(match.material, match.stockClass);
        _exportBucketKey = InventoryMath.bucketKey(match.material, match.materialSpec, match.stockClass);
      }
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
    final fmt = NumberFormat('#,##0.##');

    return StreamBuilder<List<db.Movement>>(
      stream: widget.isImport ? const Stream.empty() : widget.database.select(widget.database.movements).watch(),
      builder: (_, movSnap) {
        final availableBuckets = widget.isImport
            ? const <InventoryBucket>[]
            : InventoryMath.availableExportStock(movSnap.data ?? [], warehouseId: widget.warehouseId);

        // تصنيفات المخزون المتوفر للصادر (لوح حديد يشمل الألواح المستوردة والمدرفلة!)
        final exportCategories = <String>[];
        for (final b in availableBuckets) {
          if (!exportCategories.contains(b.category)) exportCategories.add(b.category);
        }
        exportCategories.sort((a, b) => a.compareTo(b));

        final activeExportCat = exportCategories.contains(_exportCategory) ? _exportCategory : null;
        final bucketsInCat = activeExportCat == null
            ? const <InventoryBucket>[]
            : availableBuckets.where((b) => b.category == activeExportCat).toList();

        InventoryBucket? selectedExportBucket;
        if (!widget.isImport && _exportBucketKey != null) {
          for (final b in bucketsInCat) {
            if (b.key == _exportBucketKey) {
              selectedExportBucket = b;
              break;
            }
          }
        }

        return MastoAppShell(
          title: widget.isImport ? 'تسجيل وارد جديد' : 'تسجيل صادر جديد',
          subtitle: widget.isImport ? 'تسجيل + صورة الوزن + بطاقة QR' : 'خصم مباشر من المخزون المتوفر',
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
                          if (n == null || n <= 0) return 'أدخل وزناً صحيحاً';
                          if (!widget.isImport && selectedExportBucket != null && n > selectedExportBucket.balance + 0.001) {
                            return 'أكبر من المتوفر (${fmt.format(selectedExportBucket.balance)} كغ)';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      if (widget.isImport) ...[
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
                                    items: names
                                        .map((n) => DropdownMenuItem(value: n, child: Text(n, overflow: TextOverflow.ellipsis)))
                                        .toList(),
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
                                        content: TextField(
                                          controller: ctrl,
                                          autofocus: true,
                                          decoration: const InputDecoration(labelText: 'اسم المادة *'),
                                        ),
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
                      ] else ...[
                        // وضع الصادر: اختيار من المخزون المتوفر فعلياً
                        DropdownButtonFormField<String>(
                          key: ValueKey('exp-cat-${exportCategories.join(",")}'),
                          initialValue: activeExportCat,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'نوع المادة (من المخزون المتوفر) *'),
                          items: exportCategories
                              .map((c) => DropdownMenuItem(value: c, child: Text(c, overflow: TextOverflow.ellipsis)))
                              .toList(),
                          onChanged: (v) => setState(() {
                            _exportCategory = v;
                            _exportBucketKey = null;
                          }),
                          validator: (v) => (v == null || v.isEmpty) ? 'اختر نوع المادة من المخزون' : null,
                        ),
                        if (exportCategories.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              'لا يوجد رصيد متوفر في المخزون حالياً.',
                              style: TextStyle(fontSize: 12, color: context.mastoMutedFg),
                            ),
                          ),
                        if (activeExportCat != null) ...[
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            key: ValueKey('exp-spec-$activeExportCat-${bucketsInCat.length}'),
                            initialValue: selectedExportBucket?.key,
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'المواصفة المتوفرة *'),
                            items: bucketsInCat
                                .map((b) => DropdownMenuItem(
                                      value: b.key,
                                      child: Text(
                                        '${b.displayLabel} — (${fmt.format(b.balance)} كغ)',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ))
                                .toList(),
                            onChanged: (v) => setState(() => _exportBucketKey = v),
                            validator: (v) => (v == null || v.isEmpty) ? 'اختر المواصفة المتوفرة' : null,
                          ),
                        ],
                        if (selectedExportBucket != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: MastoColors.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: MastoColors.primary.withValues(alpha: 0.35)),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'المتوفر في الرصيد (${selectedExportBucket.stockClass == 'sheets' ? 'ألواح' : 'قياسي'}):',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                  ),
                                ),
                                Text(
                                  '${fmt.format(selectedExportBucket.balance)} كغ',
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: MastoColors.primary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _buildWeightPhotoSection(),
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
                  onPressed: _saving ? null : () => _save(selectedExportBucket: selectedExportBucket),
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF14161A)),
                        )
                      : const Icon(Icons.save_rounded),
                  label: Text(widget.isImport ? 'حفظ الوارد محلياً' : 'حفظ الصادر وخصم المخزون'),
                ),
              ],
            ),
          ),
        );
      },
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
