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
import '../../core/inventory/coil_stock.dart';
import '../../core/inventory/inventory_math.dart';
import '../../core/qr/spec_qr.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_qr_scanner.dart';
import '../../core/widgets/masto_shell.dart';
import '../../data/local/app_database.dart' as db;
import '../../data/repositories/masto_repositories.dart';

/// شاشة تسجيل الوارد / الصادر المطابقة 100% للموقع (Offline-First):
/// - في الوارد: كتالوج أصناف الحديد (`SteelCatalog`) مع ضبط `stockClass = 'sheets'` للألواح.
/// - في الصادر:
///   • لـ `رول`: إدخال العرض ← عرض كل الرولات الحيّة بهذا العرض ← اختيار الرولة
///     لتعبئة وزنها (الكامل أو المتبقي) تلقائياً مع إمكانية التعديل وربط `sourceMovementId`.
///   • لباقي الأصناف: اختيار من المخزون المتوفر فعلياً (`InventoryMath.availableExportStock`).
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
  final _coilWidthCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _picker = ImagePicker();
  final _uuid = const Uuid();

  // حقول الوارد
  String? _material;
  final Map<String, String> _specValues = {};
  int _specResetVersion = 0;

  // حقول الصادر (من المخزون المتوفر)
  String? _exportCategory;
  String? _exportBucketKey;
  String? _selectedExportCoilId;

  // الحقول المشتركة
  String? _party;
  String? _driver;
  String? _vehicle;
  String? _weightPhotoPath;
  bool _saving = false;

  @override
  void dispose() {
    _weightCtrl.dispose();
    _coilWidthCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  static String _formatEditableWeight(double value) {
    final rounded = (value * 1000).round() / 1000.0;
    if (rounded == rounded.roundToDouble()) return rounded.round().toString();
    return rounded.toString();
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

  Future<void> _save({InventoryBucket? selectedExportBucket, LiveCoil? selectedExportCoil}) async {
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
    String? finalSourceMovementId;
    var effectiveWarehouseId = widget.warehouseId;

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
      finalStockClass = SteelCatalog.isSheetCategory(finalMaterial, 'standard')
          ? 'sheets'
          : 'standard';
    } else if (_exportCategory == SteelCatalog.coilCategory) {
      if (selectedExportCoil == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('أدخل عرض الرول ثم اختر الرولة المراد تصديرها'), backgroundColor: MastoColors.danger),
        );
        return;
      }
      if (weight > selectedExportCoil.remaining + 0.001) {
        final fmt = NumberFormat('#,##0.##');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('الوزن أكبر من المتبقي على الرولة (${fmt.format(selectedExportCoil.remaining)} كغ)'),
            backgroundColor: MastoColors.danger,
          ),
        );
        return;
      }
      finalMaterial = selectedExportCoil.movement.material;
      finalSpec = selectedExportCoil.movement.materialSpec ?? '';
      finalStockClass = selectedExportCoil.movement.stockClass;
      finalSourceMovementId = selectedExportCoil.movement.id;
      if (effectiveWarehouseId.trim().isEmpty) {
        effectiveWarehouseId = selectedExportCoil.movement.warehouseId ?? '';
      }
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
      if (effectiveWarehouseId.trim().isEmpty) {
        effectiveWarehouseId = selectedExportBucket.movements.firstOrNull?.warehouseId ?? '';
      }
    }

    setState(() => _saving = true);
    try {
      await widget.movementRepo.recordMovement(
        kind: widget.isImport ? 'import' : 'export',
        weight: weight,
        material: finalMaterial,
        materialSpec: finalSpec,
        stockClass: finalStockClass,
        sourceMovementId: finalSourceMovementId,
        partyName: _party!,
        driverName: _driver!,
        vehicleNumber: _vehicle!,
        warehouseId: effectiveWarehouseId,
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
      _coilWidthCtrl.clear();
      _notesCtrl.clear();
      setState(() {
        _specValues.clear();
        _specResetVersion++;
        _exportBucketKey = null;
        _selectedExportCoilId = null;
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
    final recent = await widget.movementRepo
        .watchRecent(limit: 30, warehouseId: widget.warehouseId, operationalOnly: true)
        .first;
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
        _material = SteelCatalog.canonicalLedgerMaterial(match.material, match.stockClass);
        _specValues.clear();
        _specResetVersion++;
      } else {
        final catName = SteelCatalog.inventoryCategory(match.material, match.stockClass);
        _exportCategory = catName;
        if (catName == SteelCatalog.coilCategory) {
          _exportBucketKey = null;
          _selectedExportCoilId = null;
          final dims = CoilStock.parseCoilDimensions(match.materialSpec);
          if (dims.width != null && dims.width!.isNotEmpty) {
            _coilWidthCtrl.text = dims.width!;
          }
        } else {
          _selectedExportCoilId = null;
          _exportBucketKey = InventoryMath.bucketKey(match.material, match.materialSpec, match.stockClass);
        }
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

    // 1) إذا كان الرمز الممسوح هو QR خاص بصنف ومواصفة (مجاري، جسور، بروفيل، ألواح...)
    final specQr = SpecQrPayload.tryParse(code);
    if (specQr != null) {
      HapticFeedback.mediumImpact();
      final fmt = NumberFormat('#,##0.##');
      double? availKg;
      if (!widget.isImport) {
        final allMovs = await widget.database.select(widget.database.movements).get();
        final buckets = InventoryMath.availableExportStock(allMovs, warehouseId: widget.warehouseId);
        final bucket = buckets.where((b) => b.key == specQr.bucketKey).firstOrNull;
        availKg = bucket?.balance;
      }
      setState(() {
        if (widget.isImport) {
          _material = SteelCatalog.canonicalLedgerMaterial(specQr.material, specQr.stockClass);
          _specValues.clear();
          _specResetVersion++;
        } else {
          _exportCategory = specQr.category;
          _selectedExportCoilId = null;
          _exportBucketKey = specQr.bucketKey;
          _weightCtrl.clear(); // يُدخل الوزن الفعلي من القبان مباشرة بدون عدّ قضبان
        }
      });
      if (mounted) {
        final msg = widget.isImport
            ? 'تم تحديد الصنف: ${specQr.displayLabel}'
            : (availKg != null
                ? 'تم تحديد ${specQr.displayLabel} (المتوفر: ${fmt.format(availKg)} كغ) — أدخل الوزن من القبان'
                : 'لا يوجد رصيد متوفر حالياً لـ ${specQr.displayLabel}');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: (!widget.isImport && availKg == null) ? MastoColors.danger : MastoColors.success,
          ),
        );
      }
      return;
    }

    final recent = await widget.movementRepo.watchRecent(limit: 500, warehouseId: widget.warehouseId).first;
    final match = recent.where((m) => (m.qrCode ?? '').toLowerCase() == code.toLowerCase()).firstOrNull;
    if (match == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('لم يتم العثور على QR: $code')));
      }
      return;
    }
    HapticFeedback.mediumImpact();
    final catName = SteelCatalog.inventoryCategory(match.material, match.stockClass);
    double? fillWeight;
    String? coilWidth;
    if (!widget.isImport && catName == SteelCatalog.coilCategory) {
      final allMovs = await widget.database.select(widget.database.movements).get();
      final liveCoils = CoilStock.liveCoils(allMovs, allMovs, warehouseId: widget.warehouseId);
      final liveMatch = liveCoils.where((c) => c.movement.id == match.id).firstOrNull;
      fillWeight = liveMatch?.remaining ?? match.weight;
      coilWidth = liveMatch?.dimensions.width;
    } else if (widget.isImport) {
      fillWeight = match.weight;
    }
    setState(() {
      if (widget.isImport) {
        _material = SteelCatalog.canonicalLedgerMaterial(match.material, match.stockClass);
        _specValues.clear();
        _specResetVersion++;
      } else {
        _exportCategory = catName;
        if (catName == SteelCatalog.coilCategory) {
          _exportBucketKey = null;
          _selectedExportCoilId = match.id;
          if (coilWidth != null && coilWidth.isNotEmpty) {
            _coilWidthCtrl.text = coilWidth;
          }
        } else {
          _selectedExportCoilId = null;
          _exportBucketKey = InventoryMath.bucketKey(match.material, match.materialSpec, match.stockClass);
        }
      }
      if (fillWeight != null) {
        _weightCtrl.text = _formatEditableWeight(fillWeight);
      } else {
        _weightCtrl.clear();
      }
      if (match.partyName != null && match.partyName!.isNotEmpty) _party = match.partyName;
    });
    if (mounted) {
      final label = SteelCatalog.shortMaterialTitle(match.material, match.materialSpec, stockClass: match.stockClass);
      final msg = fillWeight != null
          ? 'تمت تعبئة $label (${_formatEditableWeight(fillWeight)} كغ)'
          : 'تم تحديد $label — أدخل الوزن الفعلي من القبان';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: MastoColors.success),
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
        final allMovements = movSnap.data ?? const <db.Movement>[];
        final availableBuckets = widget.isImport
            ? const <InventoryBucket>[]
            : InventoryMath.availableExportStock(allMovements, warehouseId: widget.warehouseId);

        final liveCoils = widget.isImport
            ? const <LiveCoil>[]
            : CoilStock.liveCoils(allMovements, allMovements, warehouseId: widget.warehouseId);
        final availableCoilWidths = CoilStock.availableWidths(liveCoils);

        // تصنيفات المخزون المتوفر للصادر (لوح يشمل الألواح المستوردة والمدرفلة، ورول يشمل الرولات الحيّة)
        final exportCategories = <String>[];
        for (final b in availableBuckets) {
          if (!exportCategories.contains(b.category)) exportCategories.add(b.category);
        }
        if (liveCoils.isNotEmpty && !exportCategories.contains(SteelCatalog.coilCategory)) {
          exportCategories.add(SteelCatalog.coilCategory);
        }
        exportCategories.sort((a, b) => a.compareTo(b));

        final activeExportCat = exportCategories.contains(_exportCategory) ? _exportCategory : null;
        final isCoilExport = !widget.isImport && activeExportCat == SteelCatalog.coilCategory;
        final widthQuery = _coilWidthCtrl.text.trim();
        final matchingCoils = (!isCoilExport || widthQuery.isEmpty)
            ? const <LiveCoil>[]
            : liveCoils.where((c) => CoilStock.widthMatches(c, widthQuery)).toList();

        LiveCoil? selectedExportCoil;
        if (isCoilExport && _selectedExportCoilId != null) {
          for (final c in matchingCoils) {
            if (c.movement.id == _selectedExportCoilId) {
              selectedExportCoil = c;
              break;
            }
          }
          // في حال اختار المستخدم الرولة عبر QR دون تطابق نص العرض
          selectedExportCoil ??= liveCoils.where((c) => c.movement.id == _selectedExportCoilId).firstOrNull;
        }

        final bucketsInCat = activeExportCat == null
            ? const <InventoryBucket>[]
            : availableBuckets.where((b) => b.category == activeExportCat).toList();

        InventoryBucket? selectedExportBucket;
        if (!widget.isImport && !isCoilExport && _exportBucketKey != null) {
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
                      if (!widget.isImport) ...[
                        // وضع الصادر: اختيار نوع المادة أولاً (وللرول: العرض ← الرولة ← تعبئة الوزن تلقائياً)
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
                            _selectedExportCoilId = null;
                            _coilWidthCtrl.clear();
                            if (v == SteelCatalog.coilCategory) {
                              _weightCtrl.clear();
                            }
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
                        if (isCoilExport) ...[
                          const SizedBox(height: 12),
                          Builder(
                            builder: (_) {
                              final widthItems = [...availableCoilWidths];
                              if (widthQuery.isNotEmpty && !widthItems.contains(widthQuery)) {
                                widthItems.add(widthQuery);
                              }
                              return DropdownButtonFormField<String>(
                                key: ValueKey('coil-width-${widthItems.join(",")}'),
                                initialValue: widthItems.contains(widthQuery) ? widthQuery : null,
                                isExpanded: true,
                                decoration: InputDecoration(
                                  labelText: 'عرض الرول (من المتوفر) *',
                                  hintText: widthItems.isEmpty ? 'لا توجد رولات متوفرة' : 'اختر عرض الرول...',
                                  prefixIcon: const Icon(Icons.straighten_rounded, color: MastoColors.primary),
                                ),
                                items: widthItems
                                    .map((w) => DropdownMenuItem(
                                          value: w,
                                          child: Text('عرض $w', overflow: TextOverflow.ellipsis),
                                        ))
                                    .toList(),
                                onChanged: (v) => setState(() {
                                  _coilWidthCtrl.text = v ?? '';
                                  _selectedExportCoilId = null;
                                }),
                                validator: (v) => (v == null || v.trim().isEmpty) ? 'اختر عرض الرول' : null,
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                          if (widthQuery.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: context.mastoBorder),
                              ),
                              child: Text(
                                'اختر عرض الرول من القائمة أعلاه لإظهار جميع الرولات المتاحة بهذا العرض.',
                                style: TextStyle(fontSize: 12, color: context.mastoMutedFg),
                              ),
                            )
                          else if (matchingCoils.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: MastoColors.danger.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: MastoColors.danger.withValues(alpha: 0.3)),
                              ),
                              child: Text(
                                'لا توجد رولات متوفرة بالعرض «$widthQuery».',
                                style: const TextStyle(fontSize: 12, color: MastoColors.danger, fontWeight: FontWeight.w700),
                              ),
                            )
                          else ...[
                            Text(
                              'الرولات المتوفرة بعرض $widthQuery (${matchingCoils.length} رولة) — اختر الرولة:',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: MastoColors.primary),
                            ),
                            const SizedBox(height: 6),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 260),
                              child: ListView.separated(
                                shrinkWrap: true,
                                physics: const ClampingScrollPhysics(),
                                itemCount: matchingCoils.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 6),
                                itemBuilder: (_, i) {
                                  final c = matchingCoils[i];
                                  final isPicked = selectedExportCoil?.movement.id == c.movement.id;
                                  return InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      setState(() {
                                        _selectedExportCoilId = c.movement.id;
                                        _weightCtrl.text = _formatEditableWeight(c.remaining);
                                      });
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                                      decoration: BoxDecoration(
                                        color: isPicked
                                            ? MastoColors.primary.withValues(alpha: 0.16)
                                            : Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: isPicked ? MastoColors.primary : context.mastoBorder,
                                          width: isPicked ? 1.8 : 1,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            isPicked ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                            size: 20,
                                            color: isPicked ? MastoColors.primary : context.mastoMutedFg,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Text(
                                                      '${c.movement.qrCode ?? 'رولة'} · ${c.shortTitle}',
                                                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                                      decoration: BoxDecoration(
                                                        color: (c.isPartial ? MastoColors.returnAmber : MastoColors.success)
                                                            .withValues(alpha: 0.18),
                                                        borderRadius: BorderRadius.circular(6),
                                                      ),
                                                      child: Text(
                                                        c.statusLabel,
                                                        style: TextStyle(
                                                          fontSize: 10,
                                                          fontWeight: FontWeight.w800,
                                                          color: c.isPartial ? MastoColors.returnAmber : MastoColors.success,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  c.isPartial
                                                      ? '${c.formattedSpec.isNotEmpty ? c.formattedSpec : (c.movement.materialSpec ?? '')} · من أصل ${fmt.format(c.original)} كغ'
                                                      : '${c.formattedSpec.isNotEmpty ? c.formattedSpec : (c.movement.materialSpec ?? '')}${(c.movement.partyName ?? '').isNotEmpty ? ' · ${c.movement.partyName}' : ''}',
                                                  style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                '${fmt.format(c.remaining)} كغ',
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w900,
                                                  color: MastoColors.primary,
                                                ),
                                              ),
                                              Text(
                                                c.isPartial ? 'المتبقي' : 'الوزن الكامل',
                                                style: TextStyle(fontSize: 10, color: context.mastoMutedFg),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                          if (selectedExportCoil != null) ...[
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
                                      'الرولة المختارة: ${selectedExportCoil.movement.qrCode ?? '—'} · ${selectedExportCoil.shortTitle} (يمكنك تعديل الوزن أدناه):',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  Text(
                                    '${fmt.format(selectedExportCoil.remaining)} كغ',
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: MastoColors.primary),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ] else if (activeExportCat != null) ...[
                          const SizedBox(height: 12),
                          FormField<String>(
                            key: ValueKey('exp-spec-$activeExportCat-${bucketsInCat.length}-${selectedExportBucket?.key}'),
                            initialValue: selectedExportBucket?.key,
                            validator: (_) => selectedExportBucket == null ? 'اختر المواصفة المتوفرة' : null,
                            builder: (fieldState) {
                              final picked = selectedExportBucket;
                              final pickedTitle = picked == null
                                  ? null
                                  : SteelCatalog.shortMaterialTitle(
                                      picked.material,
                                      picked.spec,
                                      stockClass: picked.stockClass,
                                      isRolled: picked.isRolledSheet,
                                    );
                              final pickedDims = picked == null
                                  ? ''
                                  : SteelCatalog.dimensionsOnlySpec(
                                      picked.material,
                                      picked.spec,
                                      stockClass: picked.stockClass,
                                    );
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: bucketsInCat.isEmpty
                                        ? null
                                        : () async {
                                            final chosen = await _showExportBucketPicker(
                                              context: context,
                                              category: activeExportCat,
                                              buckets: bucketsInCat,
                                              selectedKey: picked?.key,
                                              fmt: fmt,
                                            );
                                            if (chosen != null && mounted) {
                                              setState(() => _exportBucketKey = chosen.key);
                                              fieldState.didChange(chosen.key);
                                            }
                                          },
                                    child: InputDecorator(
                                      decoration: InputDecoration(
                                        labelText: 'المواصفة المتوفرة *',
                                        errorText: fieldState.errorText,
                                        suffixIcon: const Icon(Icons.arrow_drop_down_rounded),
                                      ),
                                      isEmpty: picked == null,
                                      child: picked == null
                                          ? Text(
                                              bucketsInCat.isEmpty ? 'لا توجد مواصفات متوفرة' : 'اضغط لاختيار المواصفة المتوفرة...',
                                              style: TextStyle(color: context.mastoMutedFg, fontSize: 13.5),
                                            )
                                          : Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        pickedTitle!,
                                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      '${fmt.format(picked.balance)} كغ',
                                                      style: const TextStyle(
                                                        fontWeight: FontWeight.w900,
                                                        fontSize: 12.5,
                                                        color: MastoColors.primary,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                if (pickedDims.isNotEmpty) ...[
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    pickedDims,
                                                    style: TextStyle(fontSize: 11.5, color: context.mastoMutedFg),
                                                    softWrap: true,
                                                  ),
                                                ],
                                              ],
                                            ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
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
                        const SizedBox(height: 12),
                      ],
                      TextFormField(
                        controller: _weightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                        decoration: InputDecoration(
                          labelText: isCoilExport ? 'الوزن الصادر من الرولة (كغ — قابل للتعديل) *' : 'الوزن (كغ) *',
                          prefixIcon: const Icon(Icons.scale_outlined, color: MastoColors.primary),
                        ),
                        validator: (v) {
                          final n = double.tryParse(v?.trim() ?? '');
                          if (n == null || n <= 0) return 'أدخل وزناً صحيحاً';
                          if (isCoilExport && selectedExportCoil != null && n > selectedExportCoil.remaining + 0.001) {
                            return 'أكبر من المتبقي على الرولة (${fmt.format(selectedExportCoil.remaining)} كغ)';
                          }
                          if (!widget.isImport && !isCoilExport && selectedExportBucket != null && n > selectedExportBucket.balance + 0.001) {
                            return 'أكبر من المتوفر (${fmt.format(selectedExportBucket.balance)} كغ)';
                          }
                          return null;
                        },
                      ),
                      if (widget.isImport) ...[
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
                                    items: names
                                        .map((n) => DropdownMenuItem(value: n, child: Text(n, overflow: TextOverflow.ellipsis)))
                                        .toList(),
                                    onChanged: (v) => setState(() {
                                      _material = v;
                                      _specValues.clear();
                                      _specResetVersion++;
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
                                          _specResetVersion++;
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
                          StreamBuilder<List<db.MaterialSpec>>(
                            stream: widget.materialsRepo.watchSpecs(),
                            builder: (_, specSnap) {
                              final specRows = (specSnap.data ?? const <db.MaterialSpec>[]).map((s) => s.name).toList();
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final field in cat.fields) ...[
                                    _CatalogFieldInput(
                                      key: ValueKey('cat-${cat.name}-${field.key}-$_specResetVersion'),
                                      category: cat,
                                      field: field,
                                      allValues: _specValues,
                                      extraOptions: SteelCatalog.customFieldValues(specRows, cat.name, field.key),
                                      value: _specValues[field.key],
                                      onAddCustomOption: field.allowCustomAdd
                                          ? (val) => widget.materialsRepo.addCatalogFieldValue(
                                                categoryName: cat.name,
                                                fieldKey: field.key,
                                                value: val,
                                                numeric: field.numeric,
                                              )
                                          : null,
                                      onChanged: (v) => setState(() {
                                        if (v == null || v.isEmpty) {
                                          _specValues.remove(field.key);
                                        } else {
                                          _specValues[field.key] = v;
                                        }
                                      }),
                                    ),
                                    const SizedBox(height: 10),
                                  ],
                                ],
                              );
                            },
                          ),
                          if (previewSpec.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: MastoColors.primary.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: MastoColors.primary.withValues(alpha: 0.4)),
                              ),
                              child: Text(
                                SteelCatalog.fullShortLabel(
                                  _material!,
                                  previewSpec,
                                  stockClass: SteelCatalog.isSheetCategory(_material!, 'standard') ? 'sheets' : 'standard',
                                ),
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: MastoColors.primary),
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
                  onPressed: _saving
                      ? null
                      : () => _save(
                            selectedExportBucket: selectedExportBucket,
                            selectedExportCoil: selectedExportCoil,
                          ),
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

/// نافذة اختيار كاملة العرض للمواصفات المتوفرة عند التصدير (ألواح وغيرها) حتى لا ينقص النص على شاشات الهواتف.
Future<InventoryBucket?> _showExportBucketPicker({
  required BuildContext context,
  required String category,
  required List<InventoryBucket> buckets,
  required String? selectedKey,
  required NumberFormat fmt,
}) async {
  var search = '';
  return showModalBottomSheet<InventoryBucket>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.mastoCard,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        final q = search.trim().toLowerCase();
        final filtered = q.isEmpty
            ? buckets
            : buckets.where((b) {
                final title = SteelCatalog.shortMaterialTitle(
                  b.material,
                  b.spec,
                  stockClass: b.stockClass,
                  isRolled: b.isRolledSheet,
                );
                return [title, b.displayLabel, b.spec, b.material]
                    .any((v) => v.toLowerCase().contains(q));
              }).toList();

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              left: 14,
              right: 14,
              top: 14,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 14,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.78),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'المواصفات المتوفرة — $category (${buckets.length})',
                          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: MastoColors.primary),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded, size: 20),
                      ),
                    ],
                  ),
                  if (buckets.length > 4) ...[
                    const SizedBox(height: 6),
                    TextField(
                      onChanged: (v) => setSheet(() => search = v),
                      decoration: const InputDecoration(
                        hintText: 'بحث بالسماكة أو العرض أو النوع...',
                        prefixIcon: Icon(Icons.search_rounded, size: 20),
                        isDense: true,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Flexible(
                    child: filtered.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text('لا توجد مواصفات مطابقة للبحث', style: TextStyle(color: ctx.mastoMutedFg)),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final b = filtered[i];
                              final isSelected = b.key == selectedKey;
                              final shortTitle = SteelCatalog.shortMaterialTitle(
                                b.material,
                                b.spec,
                                stockClass: b.stockClass,
                                isRolled: b.isRolledSheet,
                              );
                              final dims = SteelCatalog.dimensionsOnlySpec(
                                b.material,
                                b.spec,
                                stockClass: b.stockClass,
                              );
                              return InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => Navigator.pop(ctx, b),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? MastoColors.primary.withValues(alpha: 0.14)
                                        : Theme.of(ctx).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isSelected ? MastoColors.primary : ctx.mastoBorder,
                                      width: isSelected ? 1.8 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      Icon(
                                        isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                        size: 20,
                                        color: isSelected ? MastoColors.primary : ctx.mastoMutedFg,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              shortTitle,
                                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                                            ),
                                            if (dims.isNotEmpty) ...[
                                              const SizedBox(height: 3),
                                              Text(
                                                dims,
                                                style: TextStyle(fontSize: 12, color: ctx.mastoMutedFg, height: 1.3),
                                                softWrap: true,
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: MastoColors.primary.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          '${fmt.format(b.balance)} كغ',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w900,
                                            color: MastoColors.primary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _CatalogFieldInput extends StatelessWidget {
  const _CatalogFieldInput({
    super.key,
    required this.category,
    required this.field,
    required this.allValues,
    required this.value,
    required this.onChanged,
    this.extraOptions = const [],
    this.onAddCustomOption,
  });

  final CatalogCategory category;
  final CatalogField field;
  final Map<String, String> allValues;
  final List<String> extraOptions;
  final String? value;
  final ValueChanged<String?> onChanged;
  final Future<String> Function(String value)? onAddCustomOption;

  @override
  Widget build(BuildContext context) {
    final opts = SteelCatalog.optionsFor(category, field, allValues, extraOptions: extraOptions);
    if (opts.isEmpty && !field.allowCustomAdd) {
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
    if (field.numeric) {
      items.sort((a, b) {
        final na = double.tryParse(a);
        final nb = double.tryParse(b);
        if (na != null && nb != null) return na.compareTo(nb);
        return a.compareTo(b);
      });
    }

    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            key: ValueKey('dd-${category.name}-${field.key}-${items.join("|")}'),
            initialValue: items.contains(value) ? value : null,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: '${field.label} *',
              hintText: items.isEmpty ? 'فارغ — اضغط + للإضافة' : 'اختر ${field.label}',
            ),
            items: items.map((o) => DropdownMenuItem(value: o, child: Text(o, overflow: TextOverflow.ellipsis))).toList(),
            onChanged: onChanged,
            validator: (v) => (v == null || v.isEmpty) ? 'مطلوب' : null,
          ),
        ),
        const SizedBox(width: 6),
        IconButton.filledTonal(
          tooltip: 'إضافة ${field.label} جديد',
          onPressed: () async {
            final ctrl = TextEditingController();
            String? errorText;
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => StatefulBuilder(
                builder: (ctx, setDlg) => AlertDialog(
                  title: Text('إضافة ${field.label}'),
                  content: TextField(
                    controller: ctrl,
                    autofocus: true,
                    keyboardType: field.numeric ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
                    decoration: InputDecoration(
                      labelText: field.label,
                      errorText: errorText,
                    ),
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
                    ElevatedButton(
                      onPressed: () {
                        final raw = ctrl.text.trim();
                        if (!SteelCatalog.validValue(category.name, field, raw, allValues)) {
                          setDlg(() => errorText = field.numeric ? 'أدخل رقماً صحيحاً أكبر من 0' : 'أدخل قيمة صالحة');
                          return;
                        }
                        Navigator.pop(ctx, true);
                      },
                      child: const Text('إضافة'),
                    ),
                  ],
                ),
              ),
            );
            final raw = ctrl.text.trim();
            if (ok == true && raw.isNotEmpty) {
              if (onAddCustomOption != null) {
                final saved = await onAddCustomOption!(raw);
                onChanged(saved);
              } else {
                onChanged(raw);
              }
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
