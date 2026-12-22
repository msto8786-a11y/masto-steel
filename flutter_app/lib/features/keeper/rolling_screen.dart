import 'dart:convert';
import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:uuid/uuid.dart';
import '../../core/catalog/steel_catalog.dart';
import '../../core/export/excel_exporter.dart';
import '../../core/network/dio_client.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/date_range_filter.dart';
import '../../core/widgets/masto_shell.dart';
import '../../data/local/app_database.dart' hide Material;
import '../../data/sync/sync_engine.dart';

class _SheetRowDraft {
  _SheetRowDraft({String thickness = '', String width = '', String length = '', String weight = ''})
      : thicknessCtrl = TextEditingController(text: thickness),
        widthCtrl = TextEditingController(text: width),
        lengthCtrl = TextEditingController(text: length),
        weightCtrl = TextEditingController(text: weight);

  final TextEditingController thicknessCtrl;
  final TextEditingController widthCtrl;
  final TextEditingController lengthCtrl;
  final TextEditingController weightCtrl;

  void dispose() {
    thicknessCtrl.dispose();
    widthCtrl.dispose();
    lengthCtrl.dispose();
    weightCtrl.dispose();
  }
}

/// شاشة الدرفلة (خاص بنا) + سجل الدرفلة + سجل الهالك (مطابقة 100% للموقع):
/// - تصفية الوارد لعرض الرولات فقط (مع بحث / مسح QR).
/// - خيار الدرفلة الجزئية والكاملة (`partial` / `full`).
/// - إضافة أكثر من بند ألواح مع فصل الحقول (السماكة، العرض، الطول، الوزن) وتعبئة السماكة والعرض تلقائياً من الرول.
/// - استدعاء `commit_rolling` بالمعاملات الصحيحة.
/// - سجل الدرفلة وسجل الهالك من `rolling_jobs` + تصدير Excel لكل منهما.
class RollingScreen extends StatefulWidget {
  const RollingScreen({
    super.key,
    required this.db,
    required this.syncEngine,
    required this.warehouseId,
    this.dio,
  });

  final AppDatabase db;
  final SyncEngine syncEngine;
  final String warehouseId;
  final DioClient? dio;

  @override
  State<RollingScreen> createState() => _RollingScreenState();
}

class _RollingScreenState extends State<RollingScreen> {
  final _uuid = const Uuid();
  String _tab = 'new'; // new | log | scrap
  String _mode = 'partial'; // partial | full
  Movement? _selectedCoil;
  double? _serverAvailableWeight;
  String? _autoThickness;
  String? _autoWidth;

  final List<_SheetRowDraft> _rows = [_SheetRowDraft()];
  final _scrapCtrl = TextEditingController(text: '0');
  final _scrapNotesCtrl = TextEditingController();
  final _qrSearchCtrl = TextEditingController();
  bool _scanning = false;
  MobileScannerController? _scannerCtrl;
  bool _saving = false;

  // فلاتر السجلات
  String _logQuery = '';
  MastoDateRange _logRange = const MastoDateRange();
  String? _expandedJobId;

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    _scrapCtrl.dispose();
    _scrapNotesCtrl.dispose();
    _qrSearchCtrl.dispose();
    _scannerCtrl?.dispose();
    super.dispose();
  }

  /// استخراج السماكة والعرض تلقائياً من مواصفة الرول (مثال: 3×150 أو 2.5x125).
  static ({String thickness, String width})? _parseCoilDims(String? spec) {
    if (spec == null || spec.trim().isEmpty) return null;
    final m = RegExp(r'(\d+(?:\.\d+)?)\s*[×xX*]\s*(\d+(?:\.\d+)?)').firstMatch(spec);
    if (m == null) return null;
    return (thickness: m.group(1)!, width: m.group(2)!);
  }

  /// التحقق مما إذا كانت الحركة تمثل رولاً فقط (وليس أي وارد آخر).
  static bool _isCoilMovement(Movement m) {
    if (m.kind != 'import') return false;
    if (m.stockClass == 'scrap' || m.stockClass == 'sheets' || m.stockClass == 'sheet') return false;
    if ((m.rollingJobId ?? '').isNotEmpty) return false;
    if ((m.returnOf ?? '').isNotEmpty) return false;
    if (m.weight <= 0) return false;
    if (m.stockClass == 'coil') return true;
    final cat = SteelCatalog.inventoryCategory(m.material, m.stockClass);
    return cat.contains('رول') || m.material.contains('رول') || m.material.toLowerCase().contains('coil');
  }

  double _availableForCoil(Movement coil, List<RollingJob> jobs) {
    if (_selectedCoil?.id == coil.id && _serverAvailableWeight != null) {
      return _serverAvailableWeight!;
    }
    final consumed = jobs
        .where((j) => j.movementId == coil.id || (coil.qrCode != null && j.qrCode == coil.qrCode))
        .fold<double>(0, (s, j) => s + j.consumedWeight);
    final rem = coil.weight - consumed;
    return rem < 0 ? 0 : rem;
  }

  Future<void> _selectCoil(Movement coil) async {
    final dims = _parseCoilDims(coil.materialSpec);
    for (final r in _rows) {
      r.dispose();
    }
    setState(() {
      _selectedCoil = coil;
      _serverAvailableWeight = null;
      _autoThickness = dims?.thickness;
      _autoWidth = dims?.width;
      _rows
        ..clear()
        ..add(_SheetRowDraft(thickness: _autoThickness ?? '', width: _autoWidth ?? ''));
      _scrapCtrl.text = '0';
      _scrapNotesCtrl.clear();
    });

    // جلب الرصيد المتاح الدقيق من السيرفر إن أمكن
    if (widget.dio != null && (coil.qrCode ?? '').isNotEmpty) {
      try {
        final res = await widget.dio!.rpc('get_rolling_source', {'p_qr': coil.qrCode});
        if (res.data is Map && res.data['available_weight'] != null && mounted && _selectedCoil?.id == coil.id) {
          setState(() {
            _serverAvailableWeight = (res.data['available_weight'] as num).toDouble();
          });
        }
      } catch (_) {
        // يُعتمد الحساب المحلي
      }
    }
  }

  void _addRow() {
    setState(() {
      _rows.add(_SheetRowDraft(thickness: _autoThickness ?? '', width: _autoWidth ?? ''));
    });
  }

  void _removeRow(int idx) {
    if (_rows.length <= 1) return;
    setState(() {
      _rows[idx].dispose();
      _rows.removeAt(idx);
    });
  }

  double get _outputWeight => _rows.fold<double>(0, (s, r) => s + (double.tryParse(r.weightCtrl.text.trim()) ?? 0));
  double get _scrapWeight => double.tryParse(_scrapCtrl.text.trim()) ?? 0;
  double get _consumedWeight => _outputWeight + _scrapWeight;

  Future<void> _submitRolling(List<RollingJob> existingJobs) async {
    final coil = _selectedCoil;
    if (coil == null) {
      _toast('اختر الرول أولاً', MastoColors.danger);
      return;
    }

    final available = _availableForCoil(coil, existingJobs);
    final rowsPayload = <Map<String, dynamic>>[];
    for (var i = 0; i < _rows.length; i++) {
      final r = _rows[i];
      final th = double.tryParse(r.thicknessCtrl.text.trim()) ?? 0;
      final wd = double.tryParse(r.widthCtrl.text.trim()) ?? 0;
      final ln = double.tryParse(r.lengthCtrl.text.trim()) ?? 0;
      final wt = double.tryParse(r.weightCtrl.text.trim()) ?? 0;
      if (th <= 0 || wd <= 0 || ln <= 0 || wt <= 0) {
        _toast('أكمل السماكة والعرض والطول والوزن للبند رقم ${i + 1}', MastoColors.danger);
        return;
      }
      rowsPayload.add({
        'thickness_mm': th,
        'width_cm': wd,
        'length_cm': ln,
        'weight_kg': wt,
      });
    }

    if (_scrapWeight < 0) {
      _toast('وزن الهالك غير صالح', MastoColors.danger);
      return;
    }

    final consumed = _consumedWeight;
    if (consumed <= 0) {
      _toast('أدخل أوزان الألواح الناتجة', MastoColors.danger);
      return;
    }

    if (_mode == 'full' && (available - consumed).abs() > 0.01) {
      _toast('في الدرفلة الكاملة يجب أن يساوي (الألواح + الهالك) رصيد الرول (${NumberFormat('#,##0.##').format(available)} كغ)', MastoColors.danger);
      return;
    }

    if (consumed > available + 0.01) {
      _toast('المستهلك (${NumberFormat('#,##0.##').format(consumed)} كغ) يتجاوز المتاح (${NumberFormat('#,##0.##').format(available)} كغ)', MastoColors.danger);
      return;
    }

    final reqId = _uuid.v4();
    final remaining = (available - consumed).clamp(0.0, double.infinity);

    setState(() => _saving = true);
    try {
      // حفظ فوري في السجل المحلي لعرضه مباشرة في سجل الدرفلة والهالك
      await widget.db.into(widget.db.rollingJobs).insert(
            RollingJobsCompanion.insert(
              id: reqId,
              movementId: Value(coil.id),
              qrCode: Value(coil.qrCode ?? 'محلي'),
              warehouseId: Value(coil.warehouseId ?? widget.warehouseId),
              mode: Value(_mode),
              consumedWeight: Value(consumed),
              outputWeight: Value(_outputWeight),
              remainingWeight: Value(remaining),
              scrapWeight: Value(_scrapWeight),
              scrapNotes: Value(_scrapNotesCtrl.text.trim()),
              material: Value(coil.material),
              materialSpec: Value(coil.materialSpec ?? ''),
              sourceWeight: Value(coil.weight),
              sheetsJson: Value(jsonEncode(rowsPayload)),
              syncStatus: const Value('pending'),
            ),
          );

      await widget.syncEngine.enqueue(
        id: reqId,
        entityType: 'rolling_job',
        operation: 'rpc',
        rpcName: 'commit_rolling',
        payload: {
          'p_source': coil.id,
          'p_mode': _mode,
          'p_consumed': consumed,
          'p_scrap': _scrapWeight,
          'p_scrap_notes': _scrapNotesCtrl.text.trim(),
          'p_request': reqId,
          'p_rows': rowsPayload,
        },
      );

      for (final r in _rows) {
        r.dispose();
      }
      setState(() {
        _selectedCoil = null;
        _serverAvailableWeight = null;
        _autoThickness = null;
        _autoWidth = null;
        _rows
          ..clear()
          ..add(_SheetRowDraft());
        _scrapCtrl.text = '0';
        _scrapNotesCtrl.clear();
      });
      _toast('تم اعتماد الدرفلة بنجاح وإدراجها للمزامنة', MastoColors.success);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _exportRollingExcel(List<RollingJob> jobs) async {
    if (jobs.isEmpty) {
      _toast('لا توجد عمليات للتصدير', MastoColors.returnAmber);
      return;
    }
    final fmt = DateFormat('dd/MM/yyyy HH:mm');
    final rows = <List<dynamic>>[];
    for (final j in jobs) {
      final sheets = _decodeSheets(j.sheetsJson);
      final iter = sheets.isEmpty ? [<String, dynamic>{}] : sheets;
      for (final s in iter) {
        rows.add([
          fmt.format(j.createdAt.toLocal()),
          j.qrCode,
          j.material,
          j.materialSpec,
          j.mode == 'full' ? 'كاملة' : 'جزئية',
          j.consumedWeight,
          j.outputWeight,
          j.remainingWeight,
          j.scrapWeight,
          j.scrapNotes,
          s['thickness_mm'] ?? '',
          s['width_cm'] ?? '',
          s['length_cm'] ?? '',
          s['weight_kg'] ?? '',
          j.createdByName,
        ]);
      }
    }
    await MastoExcelExporter.exportAndShare(
      fileName: 'rolling_log_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.xlsx',
      sheetName: 'سجل الدرفلة',
      headers: [
        'التاريخ',
        'رمز QR',
        'المادة',
        'مواصفة الرول',
        'نوع الدرفلة',
        'المستهلك (كغ)',
        'الألواح (كغ)',
        'المتبقي (كغ)',
        'الهالك (كغ)',
        'ملاحظة الهالك',
        'السماكة (مم)',
        'العرض (سم)',
        'الطول (سم)',
        'وزن السطر (كغ)',
        'المسجّل',
      ],
      rows: rows,
    );
  }

  Future<void> _exportScrapExcel(List<RollingJob> jobs) async {
    final scrapRows = jobs.where((j) => j.scrapWeight > 0).toList();
    if (scrapRows.isEmpty) {
      _toast('لا يوجد هالك للتصدير', MastoColors.returnAmber);
      return;
    }
    final fmt = DateFormat('dd/MM/yyyy HH:mm');
    await MastoExcelExporter.exportAndShare(
      fileName: 'scrap_log_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.xlsx',
      sheetName: 'سجل الهالك',
      headers: ['التاريخ', 'رمز الرول', 'المادة', 'المواصفة', 'وزن الهالك (كغ)', 'المستهلك من الرول (كغ)', 'ملاحظات الهالك', 'المسجّل'],
      rows: scrapRows
          .map((j) => [
                fmt.format(j.createdAt.toLocal()),
                j.qrCode,
                j.material,
                j.materialSpec,
                j.scrapWeight,
                j.consumedWeight,
                j.scrapNotes,
                j.createdByName,
              ])
          .toList(),
    );
  }

  List<Map<String, dynamic>> _decodeSheets(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (_) {}
    return [];
  }

  void _toast(String msg, Color bg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: bg));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<RollingJob>>(
      stream: (widget.db.select(widget.db.rollingJobs)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
      builder: (_, jobsSnap) {
        final allJobs = jobsSnap.data ?? [];
        final filteredJobs = allJobs.where((j) {
          if (!_logRange.contains(j.createdAt)) return false;
          final q = _logQuery.trim().toLowerCase();
          if (q.isEmpty) return true;
          return [j.qrCode, j.material, j.materialSpec, j.createdByName, j.scrapNotes, j.notes]
              .any((v) => v.toLowerCase().contains(q));
        }).toList();

        return MastoAppShell(
          title: 'الدرفلة (خاص بنا)',
          subtitle: 'تحويل رولات الشركة إلى ألواح وحساب الهالك',
          extraActions: [
            if (_tab == 'log')
              IconButton(
                tooltip: 'تصدير سجل الدرفلة Excel',
                onPressed: () => _exportRollingExcel(filteredJobs),
                icon: const Icon(Icons.download_rounded, color: MastoColors.primary),
              ),
            if (_tab == 'scrap')
              IconButton(
                tooltip: 'تصدير سجل الهالك Excel',
                onPressed: () => _exportScrapExcel(filteredJobs),
                icon: const Icon(Icons.download_rounded, color: MastoColors.primary),
              ),
          ],
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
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
                            label: Text(l, style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis),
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
                    ? _buildNewForm(allJobs)
                    : _tab == 'scrap'
                        ? _buildScrapLog(filteredJobs)
                        : _buildRollingLog(filteredJobs),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildNewForm(List<RollingJob> existingJobs) {
    final fmt = NumberFormat('#,##0.##');
    return StreamBuilder<List<Movement>>(
      stream: (widget.db.select(widget.db.movements)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
      builder: (_, snap) {
        final coils = (snap.data ?? [])
            .where((m) => _isCoilMovement(m) && _availableForCoil(m, existingJobs) > 0.01)
            .toList();

        final selected = _selectedCoil;
        final available = selected == null ? 0.0 : _availableForCoil(selected, existingJobs);
        final remaining = (available - _consumedWeight).clamp(0.0, double.infinity);

        return ListView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
          children: [
            // اختيار الرول بالبحث/الباركود أو القائمة المصفّاة على الرولات فقط
            MastoPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('اختيار الرول المصدر (الرولات فقط)', style: TextStyle(fontWeight: FontWeight.w800)),
                      Text('${coils.length} رول متاح', style: const TextStyle(fontSize: 11, color: MastoColors.primary, fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _qrSearchCtrl,
                          decoration: const InputDecoration(hintText: 'ابحث برمز QR للرول (مثلاً M1000)...', prefixIcon: Icon(Icons.qr_code_rounded, size: 18)),
                          onSubmitted: (code) {
                            final q = code.trim().toLowerCase();
                            final hit = coils.where((c) => (c.qrCode ?? '').toLowerCase() == q).firstOrNull;
                            if (hit != null) {
                              _selectCoil(hit);
                            } else {
                              _toast('لم يُعثر على رول متاح بهذا الرمز', MastoColors.returnAmber);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton.filledTonal(
                        tooltip: 'مسح QR الرول بالكاميرا',
                        onPressed: () {
                          if (_scanning) {
                            _scannerCtrl?.dispose();
                            _scannerCtrl = null;
                            setState(() => _scanning = false);
                          } else {
                            _scannerCtrl = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
                            setState(() => _scanning = true);
                          }
                        },
                        icon: Icon(_scanning ? Icons.close_rounded : Icons.qr_code_scanner_rounded, color: MastoColors.primary),
                      ),
                    ],
                  ),
                  if (_scanning && _scannerCtrl != null) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 180,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: MobileScanner(
                          controller: _scannerCtrl!,
                          onDetect: (cap) {
                            final raw = cap.barcodes.firstOrNull?.rawValue?.trim();
                            if (raw == null || raw.isEmpty) return;
                            _scannerCtrl?.dispose();
                            _scannerCtrl = null;
                            setState(() => _scanning = false);
                            _qrSearchCtrl.text = raw;
                            final hit = coils.where((c) => (c.qrCode ?? '').toLowerCase() == raw.toLowerCase()).firstOrNull;
                            if (hit != null) {
                              _selectCoil(hit);
                            } else {
                              _toast('الرول ($raw) غير موجود ضمن الرولات المتاحة', MastoColors.returnAmber);
                            }
                          },
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: coils.any((c) => c.id == selected?.id) ? selected?.id : null,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'اختر الرول *'),
                    items: coils
                        .map((c) => DropdownMenuItem(
                              value: c.id,
                              child: Text(
                                '${c.qrCode ?? '—'} · ${c.material} ${c.materialSpec ?? ''} (متاح: ${fmt.format(_availableForCoil(c, existingJobs))} كغ)',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ))
                        .toList(),
                    onChanged: (id) {
                      if (id == null) return;
                      final found = coils.firstWhere((c) => c.id == id);
                      _selectCoil(found);
                    },
                  ),
                  if (selected != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: MastoColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${selected.material} · ${selected.materialSpec ?? '—'}',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            'المتاح: ${fmt.format(available)} كغ',
                            style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),

            // اختيار نوع الدرفلة: جزئية / كاملة
            MastoPanel(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('نوع الدرفلة', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(child: Text('درفلة جزئية')),
                          selected: _mode == 'partial',
                          onSelected: (_) => setState(() => _mode = 'partial'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(child: Text('درفلة كاملة')),
                          selected: _mode == 'full',
                          onSelected: (_) => setState(() => _mode = 'full'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // بنود الألواح الناتجة (متعددة البنود مع فصل السماكة / العرض / الطول / الوزن وتعبئة تلقائية)
            MastoPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('الألواح المنتجة (${_rows.length} بند)', style: const TextStyle(fontWeight: FontWeight.w800)),
                      TextButton.icon(
                        onPressed: _addRow,
                        icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                        label: const Text('إضافة بند'),
                      ),
                    ],
                  ),
                  if (_autoThickness != null && _autoWidth != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        'تم تعبئة السماكة ($_autoThickness مم) والعرض ($_autoWidth سم) تلقائياً من الرول المختار.',
                        style: const TextStyle(fontSize: 11, color: MastoColors.primary, fontWeight: FontWeight.w600),
                      ),
                    ),
                  for (var i = 0; i < _rows.length; i++) ...[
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
                              Text('بند ألواح #${i + 1}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                              if (_rows.length > 1)
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'حذف البند',
                                  onPressed: () => _removeRow(i),
                                  icon: const Icon(Icons.delete_outline_rounded, color: MastoColors.danger, size: 20),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _rows[i].thicknessCtrl,
                                  readOnly: _autoThickness != null,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: InputDecoration(
                                    labelText: _autoThickness != null ? 'السماكة (تلقائي)' : 'السماكة (مم) *',
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _rows[i].widthCtrl,
                                  readOnly: _autoWidth != null,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: InputDecoration(
                                    labelText: _autoWidth != null ? 'العرض (تلقائي)' : 'العرض (سم) *',
                                    isDense: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _rows[i].lengthCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: const InputDecoration(labelText: 'الطول (سم) *', isDense: true),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _rows[i].weightCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  onChanged: (_) => setState(() {}),
                                  decoration: const InputDecoration(labelText: 'وزن البند (كغ) *', isDense: true),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  OutlinedButton.icon(
                    onPressed: _addRow,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('إضافة بند ألواح آخر'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // الهالك والملخص
            MastoPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _scrapCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(labelText: 'وزن الهالك (كغ)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _scrapNotesCtrl,
                          decoration: const InputDecoration(labelText: 'ملاحظة الهالك'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: context.mastoBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: context.mastoBorder),
                    ),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      alignment: WrapAlignment.spaceAround,
                      children: [
                        _MiniMetric(label: 'الألواح', value: '${fmt.format(_outputWeight)} كغ', color: MastoColors.primary),
                        _MiniMetric(label: 'الهالك', value: '${fmt.format(_scrapWeight)} كغ', color: MastoColors.danger),
                        _MiniMetric(label: 'المستخدم', value: '${fmt.format(_consumedWeight)} كغ', color: MastoColors.accent),
                        _MiniMetric(label: 'المتبقي', value: '${fmt.format(remaining)} كغ', color: MastoColors.success),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: _saving ? null : () => _submitRolling(existingJobs),
                    icon: _saving
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.check_circle_outline_rounded),
                    label: const Text('حفظ الدرفلة وتحويل المخزون'),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildLogFilters() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Column(
        children: [
          TextField(
            onChanged: (v) => setState(() => _logQuery = v),
            decoration: const InputDecoration(hintText: 'بحث برمز QR، المادة، المسجّل أو الملاحظات...', prefixIcon: Icon(Icons.search_rounded)),
          ),
          const SizedBox(height: 6),
          MastoDateRangeBar(range: _logRange, onChanged: (r) => setState(() => _logRange = r)),
        ],
      ),
    );
  }

  Widget _buildRollingLog(List<RollingJob> rows) {
    final fmt = NumberFormat('#,##0.##');
    final totalOut = rows.fold<double>(0, (s, j) => s + j.outputWeight);
    return Column(
      children: [
        _buildLogFilters(),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: MastoPanel(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('العمليات: ${rows.length}', style: const TextStyle(fontWeight: FontWeight.w800)),
                Text('إجمالي الألواح: ${fmt.format(totalOut)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
              ],
            ),
          ),
        ),
        Expanded(
          child: rows.isEmpty
              ? Center(child: Text('لا توجد عمليات درفلة مطابقة', style: TextStyle(color: context.mastoMutedFg)))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final j = rows[i];
                    final sheets = _decodeSheets(j.sheetsJson);
                    final expanded = _expandedJobId == j.id;
                    return MastoPanel(
                      onTap: () => setState(() => _expandedJobId = expanded ? null : j.id),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.layers_outlined, color: MastoColors.primary),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${j.qrCode} · ${j.material}${j.materialSpec.isNotEmpty ? ' (${j.materialSpec})' : ''}',
                                      style: const TextStyle(fontWeight: FontWeight.w800),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      '${j.mode == 'full' ? 'درفلة كاملة' : 'درفلة جزئية'} · ${sheets.length} بند · ${DateFormat('dd/MM/yyyy HH:mm').format(j.createdAt.toLocal())}',
                                      style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text('${fmt.format(j.outputWeight)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
                                  if (j.scrapWeight > 0)
                                    Text('هالك: ${fmt.format(j.scrapWeight)} كغ', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: MastoColors.danger)),
                                ],
                              ),
                            ],
                          ),
                          if (expanded) ...[
                            const Divider(height: 16),
                            Wrap(
                              spacing: 12,
                              runSpacing: 4,
                              children: [
                                Text('المستخدم: ${fmt.format(j.consumedWeight)} كغ', style: const TextStyle(fontSize: 12)),
                                Text('المتبقي: ${fmt.format(j.remainingWeight)} كغ', style: const TextStyle(fontSize: 12)),
                                if (j.createdByName.isNotEmpty) Text('المنفّذ: ${j.createdByName}', style: const TextStyle(fontSize: 12)),
                              ],
                            ),
                            const SizedBox(height: 6),
                            for (var k = 0; k < sheets.length; k++)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Text(
                                  '• لوح ${k + 1}: سماكة ${sheets[k]['thickness_mm'] ?? '—'} × عرض ${sheets[k]['width_cm'] ?? '—'} × طول ${sheets[k]['length_cm'] ?? '—'} — ${fmt.format((sheets[k]['weight_kg'] as num?) ?? 0)} كغ',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ),
                            if (j.scrapNotes.isNotEmpty)
                              Text('ملاحظة الهالك: ${j.scrapNotes}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                          ],
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildScrapLog(List<RollingJob> all) {
    final fmt = NumberFormat('#,##0.##');
    final rows = all.where((j) => j.scrapWeight > 0).toList();
    final total = rows.fold<double>(0, (s, j) => s + j.scrapWeight);
    return Column(
      children: [
        _buildLogFilters(),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: MastoPanel(
            borderColor: MastoColors.danger.withValues(alpha: 0.4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('إجمالي الهالك (${rows.length} عملية)', style: const TextStyle(fontWeight: FontWeight.w800)),
                Text('${fmt.format(total)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.danger, fontSize: 16)),
              ],
            ),
          ),
        ),
        Expanded(
          child: rows.isEmpty
              ? Center(child: Text('لا يوجد هالك مسجّل في هذه الفترة', style: TextStyle(color: context.mastoMutedFg)))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final j = rows[i];
                    return MastoPanel(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.delete_sweep_outlined, color: MastoColors.danger),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${j.qrCode} · ${j.material} ${j.materialSpec}', style: const TextStyle(fontWeight: FontWeight.w800)),
                                Text(
                                  'المستهلك: ${fmt.format(j.consumedWeight)} كغ · ${DateFormat('dd/MM/yyyy HH:mm').format(j.createdAt.toLocal())}',
                                  style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                                ),
                                if (j.scrapNotes.isNotEmpty)
                                  Text('ملاحظة: ${j.scrapNotes}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                              ],
                            ),
                          ),
                          Text('${fmt.format(j.scrapWeight)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.danger)),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: TextStyle(fontSize: 10, color: context.mastoMutedFg)),
        Text(value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: color)),
      ],
    );
  }
}
