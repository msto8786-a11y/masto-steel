import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/masto_theme.dart';
import '../../data/local/app_database.dart' as db;
import '../../data/repositories/masto_repositories.dart';

/// شاشة تسجيل الوارد / الصادر (Offline-First):
/// تقرأ القوائم من SQLite المحلية، وتفرض:
/// - في الوارد: اسم المورّد + السائق + المركبة إلزامية.
/// - في الصادر: اسم العميل + السائق + المركبة إلزامية.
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
  final _specCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  String? _material;
  String? _party;
  String? _driver;
  String? _vehicle;
  bool _saving = false;

  @override
  void dispose() {
    _weightCtrl.dispose();
    _specCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.movementRepo.recordMovement(
        kind: widget.isImport ? 'import' : 'export',
        weight: double.parse(_weightCtrl.text.trim()),
        material: _material!,
        materialSpec: _specCtrl.text.trim(),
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
      _specCtrl.clear();
      _notesCtrl.clear();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final partyKind = widget.isImport ? 'supplier' : 'customer';
    final partyLabel = widget.isImport ? 'اسم المورّد *' : 'العميل / الجهة المستلمة *';

    return Scaffold(
      appBar: AppBar(title: Text(widget.isImport ? 'تسجيل وارد جديد' : 'تسجيل صادر جديد')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _weightCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'الوزن (كغ) *'),
              validator: (v) {
                final n = double.tryParse(v?.trim() ?? '');
                return (n == null || n <= 0) ? 'أدخل وزناً صحيحاً' : null;
              },
            ),
            const SizedBox(height: 12),
            StreamBuilder<List<db.Material>>(
              stream: widget.materialsRepo.watchMaterials(),
              builder: (_, snap) {
                final items = snap.data ?? [];
                return DropdownButtonFormField<String>(
                  initialValue: _material,
                  decoration: const InputDecoration(labelText: 'نوع المادة *'),
                  items: items.map((m) => DropdownMenuItem(value: m.name, child: Text(m.name))).toList(),
                  onChanged: (v) => setState(() => _material = v),
                  validator: (v) => (v == null || v.isEmpty) ? 'اختر نوع المادة' : null,
                );
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _specCtrl,
              decoration: const InputDecoration(labelText: 'المواصفة / الأبعاد'),
            ),
            const SizedBox(height: 12),
            _DirectoryDropdown(
              repo: widget.directoryRepo,
              kind: partyKind,
              label: partyLabel,
              value: _party,
              onChanged: (v) => setState(() => _party = v),
            ),
            const SizedBox(height: 12),
            _DirectoryDropdown(
              repo: widget.directoryRepo,
              kind: 'driver',
              label: 'اسم السائق *',
              value: _driver,
              onChanged: (v) => setState(() => _driver = v),
            ),
            const SizedBox(height: 12),
            _DirectoryDropdown(
              repo: widget.directoryRepo,
              kind: 'vehicle',
              label: 'رقم المركبة / السيارة *',
              value: _vehicle,
              onChanged: (v) => setState(() => _vehicle = v),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'ملاحظات'),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save_rounded),
              label: Text(widget.isImport ? 'حفظ الوارد محلياً' : 'حفظ الصادر محلياً'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DirectoryDropdown extends StatelessWidget {
  const _DirectoryDropdown({
    required this.repo,
    required this.kind,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final DirectoryRepository repo;
  final String kind;
  final String label;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<db.DirectoryEntry>>(
      stream: repo.watchByKind(kind),
      builder: (_, snap) {
        final entries = snap.data ?? [];
        return DropdownButtonFormField<String>(
          initialValue: entries.any((e) => e.name == value) ? value : null,
          decoration: InputDecoration(labelText: label),
          items: entries.map((e) => DropdownMenuItem(value: e.name, child: Text(e.name))).toList(),
          onChanged: onChanged,
          validator: (v) => (v == null || v.isEmpty) ? 'هذا الحقل إلزامي' : null,
        );
      },
    );
  }
}
