import 'dart:convert';
import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../core/catalog/steel_catalog.dart';
import '../../core/export/excel_exporter.dart';
import '../../core/inventory/coil_stock.dart';
import '../../core/network/dio_client.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/date_range_filter.dart';
import '../../core/widgets/masto_qr_scanner.dart';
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

/// شاشة الدرفلة (خاص بنا) على مرحلتين + سجل الدرفلة + سجل الهالك:
/// - المرحلة 1: اختيار الرول (من الرولات فقط عبر القائمة أو مسح QR) والضغط على «بدء تفريد الرولة»
///   لتثبيتها في `ActiveRollingSessions` حتى لو غادر المستخدم الشاشة.
/// - المرحلة 2: بعد انتهاء التفريد، يفتح الرولة من «قيد التفريد» ويُدخل بنود الألواح والهالك ويضغط «تأكيد واعتماد الناتج».
/// - منع ازدواجية التسجيل بعد المزامنة + فتح تفاصيل كاملة عند الضغط على بطاقات الدرفلة والهالك.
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

  // المرحلة 1: الرول المختار لبدء التفريد
  Movement? _pickedForStage1;
  double? _stage1ServerAvailable;

  // المرحلة 2: جلسة التفريد المفتوحة حالياً لإدخال الناتج والتأكيد
  ActiveRollingSession? _activeSession;
  double? _stage2ServerAvailable;
  String? _autoThickness;
  String? _autoWidth;

  final List<_SheetRowDraft> _rows = [_SheetRowDraft()];
  final _scrapCtrl = TextEditingController(text: '0');
  final _scrapNotesCtrl = TextEditingController();
  final _qrSearchCtrl = TextEditingController();
  bool _scanning = false;
  bool _saving = false;

  // فلاتر السجلات
  String _logQuery = '';
  MastoDateRange _logRange = const MastoDateRange();

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    _scrapCtrl.dispose();
    _scrapNotesCtrl.dispose();
    _qrSearchCtrl.dispose();
    super.dispose();
  }

  /// استخراج السماكة والعرض تلقائياً من مواصفة الرول (وتحويل العرض من مم إلى سم مثل 1250 -> 125 لتطابق صيغة الألواح).
  static ({String thickness, String width})? _parseCoilDims(String? spec) {
    if (spec == null || spec.trim().isEmpty) return null;
    final m = RegExp(r'(\d+(?:\.\d+)?)\s*[×xX*]\s*(\d+(?:\.\d+)?)').firstMatch(spec);
    if (m == null) return null;
    return (
      thickness: m.group(1)!,
      width: SteelCatalog.normalizeSheetWidthCm(m.group(2)!),
    );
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

  List<Movement> _latestMovements = const [];

  double _availableForCoil(Movement coil, List<RollingJob> jobs) {
    return CoilStock.availableForCoil(coil, _latestMovements, jobs);
  }

  Future<double?> _fetchServerAvailable(String? qrCode) async {
    if (widget.dio == null || (qrCode ?? '').isEmpty) return null;
    try {
      final res = await widget.dio!.rpc('get_rolling_source', {'p_qr': qrCode});
      if (res.data is Map && res.data['available_weight'] != null) {
        return (res.data['available_weight'] as num).toDouble();
      }
    } catch (_) {}
    return null;
  }

  Future<void> _pickCoilForStage1(Movement coil) async {
    setState(() {
      _pickedForStage1 = coil;
      _stage1ServerAvailable = null;
    });
    final srv = await _fetchServerAvailable(coil.qrCode);
    if (srv != null && mounted && _pickedForStage1?.id == coil.id) {
      setState(() => _stage1ServerAvailable = srv);
    }
  }

  /// المرحلة 1: تثبيت اختيار الرول في جدول الجلسات النشطة (قيد التفريد).
  Future<void> _startStage1Rolling(Movement coil, List<RollingJob> existingJobs) async {
    final avail = _stage1ServerAvailable ?? _availableForCoil(coil, existingJobs);
    if (avail <= 0.01) {
      _toast('لا يوجد رصيد متاح لهذا الرول', MastoColors.danger);
      return;
    }
    await widget.db.into(widget.db.activeRollingSessions).insertOnConflictUpdate(
          ActiveRollingSessionsCompanion.insert(
            coilId: coil.id,
            qrCode: Value(coil.qrCode ?? 'محلي'),
            material: Value(coil.material),
            materialSpec: Value(coil.materialSpec ?? ''),
            availableWeight: Value(avail),
            startedAt: Value(DateTime.now().toUtc()),
          ),
        );
    setState(() {
      _pickedForStage1 = null;
      _stage1ServerAvailable = null;
      _qrSearchCtrl.clear();
    });
    _toast('تم بدء تفريد الرول (${coil.qrCode ?? coil.material}) — انتقل للمرحلة 2 بعد الانتهاء', MastoColors.success);
  }

  /// فتح المرحلة 2 لإدخال ناتج الرول وتأكيده.
  Future<void> _openStage2(ActiveRollingSession session) async {
    final dims = _parseCoilDims(session.materialSpec);
    for (final r in _rows) {
      r.dispose();
    }
    setState(() {
      _activeSession = session;
      _stage2ServerAvailable = null;
      _mode = 'partial';
      _autoThickness = dims?.thickness;
      _autoWidth = dims?.width;
      _rows
        ..clear()
        ..add(_SheetRowDraft(thickness: _autoThickness ?? '', width: _autoWidth ?? ''));
      _scrapCtrl.text = '0';
      _scrapNotesCtrl.clear();
    });
    final srv = await _fetchServerAvailable(session.qrCode);
    if (srv != null && mounted && _activeSession?.coilId == session.coilId) {
      setState(() => _stage2ServerAvailable = srv);
    }
  }

  Future<void> _cancelActiveSession(ActiveRollingSession session) async {
    await (widget.db.delete(widget.db.activeRollingSessions)..where((t) => t.coilId.equals(session.coilId))).go();
    if (_activeSession?.coilId == session.coilId && mounted) {
      setState(() => _activeSession = null);
    }
    _toast('تم إلغاء جلسة التفريد', MastoColors.returnAmber);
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

  /// المرحلة 2: تأكيد واعتماد ناتج الرول وتحويل المخزون.
  Future<void> _submitStage2Rolling(List<Movement> allMovements, List<RollingJob> existingJobs) async {
    final session = _activeSession;
    if (session == null) return;
    final coil = allMovements.where((m) => m.id == session.coilId).firstOrNull;
    final available = _stage2ServerAvailable ??
        (coil != null ? _availableForCoil(coil, existingJobs) : session.availableWeight);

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
      _toast(
        'في الدرفلة الكاملة يجب أن يساوي (الألواح + الهالك) رصيد الرول (${NumberFormat('#,##0.##').format(available)} كغ)',
        MastoColors.danger,
      );
      return;
    }

    if (consumed > available + 0.01) {
      _toast(
        'المستهلك (${NumberFormat('#,##0.##').format(consumed)} كغ) يتجاوز المتاح (${NumberFormat('#,##0.##').format(available)} كغ)',
        MastoColors.danger,
      );
      return;
    }

    final reqId = _uuid.v4();
    final remaining = (available - consumed).clamp(0.0, double.infinity);
    final nowUtc = DateTime.now().toUtc();
    final targetWh = coil?.warehouseId ?? widget.warehouseId;
    final coilType = SteelCatalog.extractMaterialType(session.materialSpec);

    setState(() => _saving = true);
    try {
      await widget.db.into(widget.db.rollingJobs).insert(
            RollingJobsCompanion.insert(
              id: reqId,
              movementId: Value(session.coilId),
              qrCode: Value(session.qrCode),
              warehouseId: Value(targetWh),
              mode: Value(_mode),
              consumedWeight: Value(consumed),
              outputWeight: Value(_outputWeight),
              remainingWeight: Value(remaining),
              scrapWeight: Value(_scrapWeight),
              scrapNotes: Value(_scrapNotesCtrl.text.trim()),
              material: Value(session.material),
              materialSpec: Value(session.materialSpec),
              sourceWeight: Value(coil?.weight ?? session.availableWeight),
              sheetsJson: Value(jsonEncode(rowsPayload)),
              syncStatus: const Value('pending'),
              createdAt: Value(nowUtc),
            ),
          );

      // تحديث المخزون محلياً فوراً (خصم الرول + إضافة الألواح المدرفلة + تسجيل الهالك)
      // وتُستبدل تلقائياً بالنسخة الرسمية من السيرفر فور نجاح المزامنة دون أي تكرار.
      await widget.db.into(widget.db.movements).insert(
            MovementsCompanion.insert(
              id: 'roll-exp-$reqId',
              qrCode: Value(session.qrCode),
              kind: 'export',
              ownership: const Value('owned'),
              stockClass: Value(coil?.stockClass ?? 'standard'),
              weight: consumed,
              material: session.material,
              materialSpec: Value(session.materialSpec),
              warehouseId: Value(targetWh),
              rollingJobId: Value(reqId),
              sourceMovementId: Value(session.coilId),
              syncStatus: const Value('pending'),
              createdAt: Value(nowUtc),
              updatedAt: Value(nowUtc),
            ),
          );

      for (var i = 0; i < rowsPayload.length; i++) {
        final r = rowsPayload[i];
        final th = r['thickness_mm'];
        final wd = r['width_cm'];
        final ln = r['length_cm'];
        final wKg = (r['weight_kg'] as num).toDouble();
        final dimsStr = '$th×$wd×$ln';
        final sheetSpec = (coilType != null && coilType.isNotEmpty) ? '$coilType · $dimsStr' : dimsStr;
        await widget.db.into(widget.db.movements).insert(
              MovementsCompanion.insert(
                id: 'roll-sh-$reqId-$i',
                qrCode: Value('SH-R-${reqId.substring(0, 6)}-$i'),
                kind: 'import',
                ownership: const Value('owned'),
                stockClass: const Value('sheets'),
                weight: wKg,
                material: session.material,
                materialSpec: Value(sheetSpec),
                warehouseId: Value(targetWh),
                rollingJobId: Value(reqId),
                syncStatus: const Value('pending'),
                createdAt: Value(nowUtc),
                updatedAt: Value(nowUtc),
              ),
            );
      }

      if (_scrapWeight > 0) {
        await widget.db.into(widget.db.movements).insert(
              MovementsCompanion.insert(
                id: 'roll-sc-$reqId',
                qrCode: Value('SCRAP-${reqId.substring(0, 6)}'),
                kind: 'import',
                ownership: const Value('owned'),
                stockClass: const Value('scrap'),
                weight: _scrapWeight,
                material: 'هالك درفلة',
                materialSpec: Value(session.materialSpec),
                notes: Value(_scrapNotesCtrl.text.trim().isEmpty ? null : _scrapNotesCtrl.text.trim()),
                warehouseId: Value(targetWh),
                rollingJobId: Value(reqId),
                syncStatus: const Value('pending'),
                createdAt: Value(nowUtc),
                updatedAt: Value(nowUtc),
              ),
            );
      }

      await widget.syncEngine.enqueue(
        id: reqId,
        entityType: 'rolling_job',
        operation: 'rpc',
        rpcName: 'commit_rolling',
        payload: {
          'p_source': session.coilId,
          'p_mode': _mode,
          'p_consumed': consumed,
          'p_scrap': _scrapWeight,
          'p_scrap_notes': _scrapNotesCtrl.text.trim(),
          'p_request': reqId,
          'p_rows': rowsPayload,
        },
      );

      // إزالة جلسة التفريد النشطة بعد الاعتماد
      await (widget.db.delete(widget.db.activeRollingSessions)..where((t) => t.coilId.equals(session.coilId))).go();

      // مزامنة فورية لرفع العملية ومنع الازدواجية وتحديث الألواح في المخزون
      widget.syncEngine.syncNow(force: true);

      for (final r in _rows) {
        r.dispose();
      }
      setState(() {
        _activeSession = null;
        _stage2ServerAvailable = null;
        _autoThickness = null;
        _autoWidth = null;
        _rows
          ..clear()
          ..add(_SheetRowDraft());
        _scrapCtrl.text = '0';
        _scrapNotesCtrl.clear();
      });
      _toast('تم اعتماد ناتج الرول وتحويل المخزون بنجاح', MastoColors.success);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showRollingJobDetails(RollingJob j, {bool highlightScrap = false}) {
    final fmt = NumberFormat('#,##0.##');
    final sheets = _decodeSheets(j.sheetsJson);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    highlightScrap ? Icons.delete_sweep_outlined : Icons.layers_outlined,
                    color: highlightScrap ? MastoColors.danger : MastoColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      highlightScrap ? 'تفاصيل هالك الدرفلة · ${j.qrCode}' : 'تفاصيل عملية الدرفلة · ${j.qrCode}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _detailRow('المادة', j.material),
              _detailRow('مواصفة الرول', j.materialSpec.isEmpty ? '—' : j.materialSpec),
              _detailRow('نوع الدرفلة', j.mode == 'full' ? 'درفلة كاملة' : 'درفلة جزئية'),
              _detailRow('الوزن المستهلك', '${fmt.format(j.consumedWeight)} كغ'),
              _detailRow('إجمالي الألواح الناتجة', '${fmt.format(j.outputWeight)} كغ'),
              _detailRow('المتبقي في الرول', '${fmt.format(j.remainingWeight)} كغ'),
              _detailRow('وزن الهالك', '${fmt.format(j.scrapWeight)} كغ'),
              if (j.scrapNotes.isNotEmpty) _detailRow('ملاحظة الهالك', j.scrapNotes),
              if (j.createdByName.isNotEmpty) _detailRow('المنفّذ', j.createdByName),
              _detailRow('التاريخ', DateFormat('dd/MM/yyyy HH:mm').format(j.createdAt.toLocal())),
              if (sheets.isNotEmpty) ...[
                const Divider(height: 20),
                Text('الألواح المنتجة (${sheets.length} بند)', style: const TextStyle(fontWeight: FontWeight.w800, color: MastoColors.primary)),
                const SizedBox(height: 8),
                for (var k = 0; k < sheets.length; k++)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: context.mastoBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: context.mastoBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'بند ${k + 1}: سماكة ${sheets[k]['thickness_mm'] ?? '—'} مم × عرض ${sheets[k]['width_cm'] ?? '—'} سم × طول ${sheets[k]['length_cm'] ?? '—'} سم',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          '${fmt.format((sheets[k]['weight_kg'] as num?) ?? 0)} كغ',
                          style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 125, child: Text(k, style: TextStyle(fontSize: 12, color: context.mastoMutedFg))),
          Expanded(child: Text(v, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
        ],
      ),
    );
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
          subtitle: _activeSession != null
              ? 'المرحلة 2: إدخال ناتج الرول ${_activeSession!.qrCode}'
              : 'تفريد الرولات على مرحلتين وحساب الهالك',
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
                      ('new', 'تفريد رول', Icons.layers_outlined),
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
                    ? _buildTwoStageRolling(allJobs)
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

  Widget _buildTwoStageRolling(List<RollingJob> existingJobs) {
    return StreamBuilder<List<ActiveRollingSession>>(
      stream: (widget.db.select(widget.db.activeRollingSessions)
            ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]))
          .watch(),
      builder: (_, sessionsSnap) {
        final activeSessions = sessionsSnap.data ?? [];
        return StreamBuilder<List<Movement>>(
          stream: (widget.db.select(widget.db.movements)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
          builder: (_, movSnap) {
            final allMovements = movSnap.data ?? [];
            _latestMovements = allMovements;
            if (_activeSession != null) {
              return _buildStage2Form(allMovements, existingJobs);
            }
            return _buildStage1Screen(allMovements, existingJobs, activeSessions);
          },
        );
      },
    );
  }

  /// المرحلة 1: عرض الرولات قيد التفريد + اختيار رول جديد لبدء التفريد.
  Widget _buildStage1Screen(
    List<Movement> allMovements,
    List<RollingJob> existingJobs,
    List<ActiveRollingSession> activeSessions,
  ) {
    final fmt = NumberFormat('#,##0.##');
    final activeIds = activeSessions.map((s) => s.coilId).toSet();
    final coils = allMovements
        .where((m) => _isCoilMovement(m) && !activeIds.contains(m.id) && _availableForCoil(m, existingJobs) > 0.01)
        .toList();
    final picked = _pickedForStage1 != null && coils.any((c) => c.id == _pickedForStage1!.id) ? _pickedForStage1 : null;
    final pickedAvail = picked == null ? 0.0 : (_stage1ServerAvailable ?? _availableForCoil(picked, existingJobs));

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: [
        // شريط توضيحي للمرحلتين
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: MastoColors.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: MastoColors.primary.withValues(alpha: 0.35)),
          ),
          child: const Row(
            children: [
              Icon(Icons.looks_one_rounded, color: MastoColors.primary, size: 22),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'المرحلة 1: اختر الرولة واضغط «بدء التفريد» · المرحلة 2: بعد انتهاء التفريد أدخل الناتج وأكّده.',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),

        // الرولات قيد التفريد حالياً (جاهزة للمرحلة 2)
        if (activeSessions.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('رولات قيد التفريد (بانتظار إدخال الناتج)', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                Text('${activeSessions.length}', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.returnAmber)),
              ],
            ),
          ),
          for (final s in activeSessions)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: MastoPanel(
                borderColor: MastoColors.returnAmber.withValues(alpha: 0.6),
                onTap: () => _openStage2(s),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: MastoColors.returnAmber.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.timelapse_rounded, color: MastoColors.returnAmber, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${s.qrCode} · ${s.material}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                              Text(
                                '${s.materialSpec.isEmpty ? '—' : s.materialSpec} · متاح: ${fmt.format(s.availableWeight)} كغ',
                                style: TextStyle(fontSize: 12, color: context.mastoMutedFg),
                              ),
                              Text(
                                'بدأ التفريد: ${DateFormat('HH:mm · dd/MM').format(s.startedAt.toLocal())}',
                                style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _openStage2(s),
                            icon: const Icon(Icons.looks_two_rounded, size: 18),
                            label: const Text('إدخال ناتج الرول والتأكيد'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.outlined(
                          tooltip: 'إلغاء التفريد',
                          onPressed: () => _cancelActiveSession(s),
                          icon: const Icon(Icons.close_rounded, color: MastoColors.danger),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          const Divider(height: 22),
        ],

        // اختيار رول جديد لبدء المرحلة 1
        MastoPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('اختيار رولة جديدة للتفريد (الرولات فقط)', style: TextStyle(fontWeight: FontWeight.w800)),
                  Text('${coils.length} رول متاح', style: const TextStyle(fontSize: 11, color: MastoColors.primary, fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _qrSearchCtrl,
                      decoration: const InputDecoration(
                        hintText: 'ابحث برمز QR للرول (مثلاً M1000)...',
                        prefixIcon: Icon(Icons.qr_code_rounded, size: 18),
                      ),
                      onSubmitted: (code) {
                        final q = code.trim().toLowerCase();
                        final hit = coils.where((c) => (c.qrCode ?? '').toLowerCase() == q).firstOrNull;
                        if (hit != null) {
                          _pickCoilForStage1(hit);
                        } else {
                          _toast('لم يُعثر على رول متاح بهذا الرمز', MastoColors.returnAmber);
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filledTonal(
                    tooltip: 'مسح QR الرول بالكاميرا',
                    onPressed: () => setState(() => _scanning = !_scanning),
                    icon: Icon(_scanning ? Icons.close_rounded : Icons.qr_code_scanner_rounded, color: MastoColors.primary),
                  ),
                ],
              ),
              if (_scanning) ...[
                const SizedBox(height: 8),
                MastoQrScannerView(
                  height: 220,
                  onDetect: (raw) {
                    setState(() => _scanning = false);
                    _qrSearchCtrl.text = raw;
                    final hit = coils.where((c) => (c.qrCode ?? '').toLowerCase() == raw.toLowerCase()).firstOrNull;
                    if (hit != null) {
                      _pickCoilForStage1(hit);
                    } else {
                      _toast('الرول ($raw) غير موجود ضمن الرولات المتاحة', MastoColors.returnAmber);
                    }
                  },
                ),
              ],
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                key: ValueKey('stage1-coils-${coils.length}'),
                initialValue: picked?.id,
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
                  _pickCoilForStage1(found);
                },
              ),
              if (picked != null) ...[
                const SizedBox(height: 12),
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
                          '${picked.qrCode ?? '—'} · ${picked.material} (${picked.materialSpec ?? '—'})',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        'المتاح: ${fmt.format(pickedAvail)} كغ',
                        style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () => _startStage1Rolling(picked, existingJobs),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('بدء تفريد الرولة (المرحلة 1)'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// المرحلة 2: إدخال الألواح الناتجة + الهالك وتأكيد اعتماد الرول.
  Widget _buildStage2Form(List<Movement> allMovements, List<RollingJob> existingJobs) {
    final fmt = NumberFormat('#,##0.##');
    final session = _activeSession!;
    final coil = allMovements.where((m) => m.id == session.coilId).firstOrNull;
    final available = _stage2ServerAvailable ??
        (coil != null ? _availableForCoil(coil, existingJobs) : session.availableWeight);
    final remaining = (available - _consumedWeight).clamp(0.0, double.infinity);

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: [
        MastoPanel(
          borderColor: MastoColors.primary.withValues(alpha: 0.5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.looks_two_rounded, color: MastoColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'المرحلة 2: إدخال ناتج الرول ${session.qrCode}',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: MastoColors.primary),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => setState(() => _activeSession = null),
                    icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                    label: const Text('رجوع'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '${session.material} · ${session.materialSpec.isEmpty ? '—' : session.materialSpec}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    'المتاح: ${fmt.format(available)} كغ',
                    style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // نوع الدرفلة: جزئية / كاملة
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

        // بنود الألواح المنتجة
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
                    'تم تعبئة السماكة ($_autoThickness مم) والعرض ($_autoWidth سم) تلقائياً من الرول.',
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

        // الهالك والملخص والتأكيد النهائي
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
                onPressed: _saving ? null : () => _submitStage2Rolling(allMovements, existingJobs),
                icon: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.check_circle_outline_rounded),
                label: const Text('تأكيد واعتماد ناتج الرول'),
              ),
            ],
          ),
        ),
      ],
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
                    return MastoPanel(
                      onTap: () => _showRollingJobDetails(j),
                      child: Row(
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
                          const SizedBox(width: 4),
                          Icon(Icons.chevron_left_rounded, size: 18, color: context.mastoMutedFg),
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
                      onTap: () => _showRollingJobDetails(j, highlightScrap: true),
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
                          const SizedBox(width: 4),
                          Icon(Icons.chevron_left_rounded, size: 18, color: context.mastoMutedFg),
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
