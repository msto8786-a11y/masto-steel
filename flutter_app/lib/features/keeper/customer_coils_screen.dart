import 'dart:convert';
import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../core/export/excel_exporter.dart';
import '../../core/numbering/code_generator.dart';
import '../../core/printing/pdf_actions.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_shell.dart';
import '../../data/local/app_database.dart' hide Material;
import '../../data/repositories/masto_repositories.dart';
import '../../data/sync/sync_engine.dart';
import '../../data/sync/sync_queue_guard.dart';
import '../invoices/invoice_pdf_builder.dart';

class _CoilSheetDraft {
  _CoilSheetDraft()
      : lengthCtrl = TextEditingController(),
        weightCtrl = TextEditingController(),
        countCtrl = TextEditingController(text: '0');

  final TextEditingController lengthCtrl;
  final TextEditingController weightCtrl;
  final TextEditingController countCtrl;

  void dispose() {
    lengthCtrl.dispose();
    weightCtrl.dispose();
    countCtrl.dispose();
  }
}

/// شاشة تفريد الأمانات للعملاء (3 مراحل كاملة مطابقة للنظام + Offline-First):
/// 1) مستلمة (`received` — داخل المستودع)
/// 2) تم التفريد (`flatten` -> `ready` — داخل المستودع مفرد مع تفاصيل الألواح والهالك)
/// 3) تم الإخراج والتسليم (`deliver` أو `release` -> `delivered` — مع المستلم وملاحظات الإخراج وإيصال QR)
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
  final _weightCtrl = TextEditingController();
  final _thickCtrl = TextEditingController();
  final _widthCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _uuid = const Uuid();
  late final DirectoryRepository _directoryRepo = DirectoryRepository(widget.db, widget.syncEngine);

  String? _selectedOwner;
  String _statusFilter = 'all'; // all | received | ready | delivered
  String _query = '';
  bool _showNewForm = false;

  @override
  void dispose() {
    _weightCtrl.dispose();
    _thickCtrl.dispose();
    _widthCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _addNewOwnerName() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة اسم صاحب أمانة جديد'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'اسم صاحب الأمانة *'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إضافة')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      final added = await _directoryRepo.addEntry(kind: 'customer', name: ctrl.text.trim());
      if (mounted) setState(() => _selectedOwner = added);
    }
    ctrl.dispose();
  }

  static String _statusLabel(String s) => switch (s) {
        'received' => 'مستلمة (داخل المستودع)',
        'ready' => 'تم التفريد (مفرد)',
        'delivered' => 'تم الإخراج والتسليم',
        _ => s,
      };

  static Color _statusColor(String s) => switch (s) {
        'received' => MastoColors.accent,
        'ready' => MastoColors.primary,
        'delivered' => MastoColors.success,
        _ => MastoColors.muted,
      };

  List<Map<String, dynamic>> _parseSheets(String raw) {
    try {
      final list = jsonDecode(raw);
      if (list is List) return list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (_) {}
    return [];
  }

  Future<void> _receive() async {
    final owner = (_selectedOwner ?? '').trim();
    final w = double.tryParse(_weightCtrl.text.trim()) ?? 0;
    final t = double.tryParse(_thickCtrl.text.trim()) ?? 0;
    final wd = double.tryParse(_widthCtrl.text.trim()) ?? 0;
    if (owner.isEmpty || w <= 0 || t <= 0 || wd <= 0) {
      _toast('اختر اسم صاحب الأمانة وأكمل الوزن والسماكة والعرض', MastoColors.danger);
      return;
    }
    final id = _uuid.v4();
    final existingCodes = (await widget.db.select(widget.db.customerCoilOrders).get()).map((o) => o.code);
    final localCode = CodeGenerator.nextCode(CodeGenerator.trustCoilPrefix, existingCodes);
    await widget.db.into(widget.db.customerCoilOrders).insert(
          CustomerCoilOrdersCompanion.insert(
            id: id,
            code: Value(localCode),
            warehouseId: widget.warehouseId,
            ownerName: owner,
            phone: const Value(''),
            weight: w,
            thickness: t,
            width: wd,
            notes: Value(_notesCtrl.text.trim()),
            status: const Value('received'),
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
          'owner_name': owner,
          'phone': '',
          'material': 'رول',
          'weight': w,
          'thickness': t,
          'width': wd,
          'notes': _notesCtrl.text.trim(),
        },
      },
    );
    _weightCtrl.clear();
    _thickCtrl.clear();
    _widthCtrl.clear();
    _notesCtrl.clear();
    setState(() {
      _selectedOwner = null;
      _showNewForm = false;
    });
    _toast('تم استلام الأمانة ($localCode) وإدراجها للمزامنة', MastoColors.success);
  }

  /// المرحلة 2: تحويل الأمانة من مستلمة إلى "تم التفريد (مفرد)" مع تفاصيل الألواح والهالك.
  Future<void> _openFlattenSheet(CustomerCoilOrder o) async {
    final drafts = [_CoilSheetDraft()];
    final scrapCtrl = TextEditingController(text: '0');
    final scrapNotesCtrl = TextEditingController();
    final fmt = NumberFormat('#,##0.##');

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final sheetsSum = drafts.fold<double>(0, (s, d) => s + (double.tryParse(d.weightCtrl.text.trim()) ?? 0));
          final scrapVal = double.tryParse(scrapCtrl.text.trim()) ?? 0;
          final diff = o.weight - sheetsSum - scrapVal;

          return Padding(
            padding: EdgeInsets.only(left: 16, right: 16, top: 18, bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('تفريد أمانة — ${o.ownerName}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary)),
                  Text(
                    'الرول: ${o.thickness} مم × ${o.width} م · الوزن الكلي: ${fmt.format(o.weight)} كغ',
                    style: TextStyle(fontSize: 12, color: context.mastoMutedFg),
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < drafts.length; i++) ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: drafts[i].lengthCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'الطول *', isDense: true),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: drafts[i].weightCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            onChanged: (_) => setS(() {}),
                            decoration: const InputDecoration(labelText: 'الوزن (كغ) *', isDense: true),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: drafts[i].countCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'العدد', isDense: true),
                          ),
                        ),
                        if (drafts.length > 1)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => setS(() {
                              drafts[i].dispose();
                              drafts.removeAt(i);
                            }),
                            icon: const Icon(Icons.delete_outline_rounded, color: MastoColors.danger, size: 18),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  OutlinedButton.icon(
                    onPressed: () => setS(() => drafts.add(_CoilSheetDraft())),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('إضافة طول / بند آخر'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: scrapCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => setS(() {}),
                          decoration: const InputDecoration(labelText: 'هالك الأمانة (كغ)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: scrapNotesCtrl,
                          decoration: const InputDecoration(labelText: 'ملاحظة الهالك'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  MastoPanel(
                    padding: const EdgeInsets.all(10),
                    borderColor: diff.abs() <= 0.01 ? MastoColors.success : MastoColors.returnAmber,
                    child: Text(
                      'الألواح: ${fmt.format(sheetsSum)} كغ · الهالك: ${fmt.format(scrapVal)} كغ · الفرق: ${fmt.format(diff)} كغ',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () {
                      final hasBad = drafts.any((d) {
                        final ln = double.tryParse(d.lengthCtrl.text.trim()) ?? 0;
                        final wt = double.tryParse(d.weightCtrl.text.trim()) ?? 0;
                        return ln <= 0 || wt <= 0;
                      });
                      if (hasBad) {
                        _toast('أكمل الطول والوزن لكل بند', MastoColors.danger);
                        return;
                      }
                      if (diff.abs() > 0.01) {
                        _toast('مجموع الألواح والهالك يجب أن يساوي وزن الرول (${fmt.format(o.weight)} كغ)', MastoColors.danger);
                        return;
                      }
                      Navigator.pop(ctx, true);
                    },
                    icon: const Icon(Icons.layers_rounded),
                    label: const Text('تأكيد التفريد (تغيير الحالة إلى مفرد)'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (confirmed == true) {
      final preCheck = await SyncQueueGuard.validateCustomerCoilAction(
        widget.db,
        action: 'flatten',
        orderId: o.id,
        isBeforeEnqueue: true,
      );
      if (!preCheck.ok) {
        if (mounted) _toast(preCheck.message ?? 'الأمانة غير متاحة للتفريد', MastoColors.danger);
      } else {
        final sheetsPayload = drafts
            .map((d) => {
                  'length': double.parse(d.lengthCtrl.text.trim()),
                  'weight': double.parse(d.weightCtrl.text.trim()),
                  'count': int.tryParse(d.countCtrl.text.trim()) ?? 0,
                })
            .toList();
        final scrapVal = double.tryParse(scrapCtrl.text.trim()) ?? 0;
        final now = DateTime.now().toUtc();

        await (widget.db.update(widget.db.customerCoilOrders)..where((t) => t.id.equals(o.id))).write(
          CustomerCoilOrdersCompanion(
            status: const Value('ready'),
            sheetsJson: Value(jsonEncode(sheetsPayload)),
            scrapWeight: Value(scrapVal),
            scrapNotes: Value(scrapNotesCtrl.text.trim()),
            flattenedAt: Value(now),
            syncStatus: const Value('pending'),
            updatedAt: Value(now),
          ),
        );

        await widget.syncEngine.enqueue(
          entityType: 'customer_coil_action',
          operation: 'rpc',
          rpcName: 'customer_coil_action',
          createdAt: now,
          validateBeforeEnqueue: false, // تم التحقق مسبقاً أعلاه قبل التعديل المتفائل
          payload: {
            '_action': 'flatten',
            '_data': {
              'id': o.id,
              'sheets': sheetsPayload,
              'scrap_weight': scrapVal,
              'scrap_notes': scrapNotesCtrl.text.trim(),
            },
          },
        );
        if (mounted) _toast('تم تحويل حالة الأمانة إلى "مفرد" وإرسال التفاصيل', MastoColors.success);
      }
    }

    for (final d in drafts) {
      d.dispose();
    }
    scrapCtrl.dispose();
    scrapNotesCtrl.dispose();
  }

  /// المرحلة 3: إخراج وتسليم الأمانة (تعمل بعد التفريد `deliver` أو مباشرة `release`).
  Future<void> _openDeliverSheet(CustomerCoilOrder o) async {
    final recipientCtrl = TextEditingController(text: o.recipient);
    final outputNotesCtrl = TextEditingController(text: o.outputNotes);
    final isAlreadyFlattened = o.status == 'ready';

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(left: 16, right: 16, top: 18, bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('إخراج وتسليم الأمانة — ${o.ownerName}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.success)),
              const SizedBox(height: 10),
              if (!isAlreadyFlattened) ...[
                TextField(
                  controller: outputNotesCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'تفاصيل الناتج الخارج من الأمانة *',
                    hintText: 'مثال: 20 لوح 3 مم × 1.5 م × 6 م',
                  ),
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: recipientCtrl,
                decoration: InputDecoration(labelText: isAlreadyFlattened ? 'اسم المستلم *' : 'اسم المستلم (اختياري)'),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: MastoColors.success, foregroundColor: Colors.white),
                onPressed: () {
                  if (isAlreadyFlattened && recipientCtrl.text.trim().isEmpty) {
                    _toast('أدخل اسم المستلم', MastoColors.danger);
                    return;
                  }
                  if (!isAlreadyFlattened && outputNotesCtrl.text.trim().isEmpty) {
                    _toast('أدخل تفاصيل ما خرج من الأمانة', MastoColors.danger);
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
                icon: const Icon(Icons.local_shipping_outlined),
                label: const Text('تأكيد إخراج وتسليم الأمانة'),
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed == true) {
      final actionName = isAlreadyFlattened ? 'deliver' : 'release';
      final preCheck = await SyncQueueGuard.validateCustomerCoilAction(
        widget.db,
        action: actionName,
        orderId: o.id,
        isBeforeEnqueue: true,
      );
      if (!preCheck.ok) {
        if (mounted) _toast(preCheck.message ?? 'الأمانة غير متاحة', MastoColors.danger);
      } else {
        final now = DateTime.now().toUtc();
        final recipient = recipientCtrl.text.trim();
        final outputNotes = outputNotesCtrl.text.trim();

        await (widget.db.update(widget.db.customerCoilOrders)..where((t) => t.id.equals(o.id))).write(
          CustomerCoilOrdersCompanion(
            status: const Value('delivered'),
            recipient: Value(recipient),
            outputNotes: Value(outputNotes.isEmpty ? o.outputNotes : outputNotes),
            deliveredAt: Value(now),
            syncStatus: const Value('pending'),
            updatedAt: Value(now),
          ),
        );

        await widget.syncEngine.enqueue(
          entityType: 'customer_coil_action',
          operation: 'rpc',
          rpcName: 'customer_coil_action',
          createdAt: now,
          validateBeforeEnqueue: false, // تم التحقق مسبقاً أعلاه قبل التعديل المتفائل
          payload: isAlreadyFlattened
              ? {
                  '_action': 'deliver',
                  '_data': {'id': o.id, 'recipient': recipient},
                }
              : {
                  '_action': 'release',
                  '_data': {'id': o.id, 'output_notes': outputNotes, 'recipient': recipient},
                },
        );
        if (mounted) _toast('تم إخراج وتسليم الأمانة بنجاح', MastoColors.success);
      }
    }

    recipientCtrl.dispose();
    outputNotesCtrl.dispose();
  }

  Future<void> _printCoilReceipt(CustomerCoilOrder o) async {
    final fmt = NumberFormat('#,##0.##');
    final sheets = _parseSheets(o.sheetsJson);
    final wh = await (widget.db.select(widget.db.warehouses)
          ..where((w) => w.id.equals(o.warehouseId)))
        .getSingleOrNull();
    final footerAddress = (wh?.invoiceAddress.trim().isNotEmpty ?? false)
        ? wh!.invoiceAddress.trim()
        : 'سوريا - ريف دمشق - مدينة عدرا الصناعية';
    final parsedPhones = (wh?.invoicePhones ?? '')
        .split(RegExp(r'[\n,|]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final footerPhones = parsedPhones.isNotEmpty
        ? parsedPhones
        : const ['+963 944 862 113', '+963 962 551 000', '+963 969 357 763'];
    final footerNote = wh?.invoiceFooterNote ?? '';

    final isDelivered = o.status == 'delivered';
    final rows = <({String item, String spec, String weight})>[];
    if (sheets.isNotEmpty) {
      for (var i = 0; i < sheets.length; i++) {
        final s = sheets[i];
        final len = s['length']?.toString() ?? '-';
        final cnt = s['count']?.toString() ?? '';
        final wVal = double.tryParse(s['weight']?.toString() ?? '') ?? 0;
        final countSuffix = (cnt.isNotEmpty && cnt != '0') ? ' · العدد: $cnt' : '';
        rows.add((
          item: 'لوح مدرفل (أمانة) #${i + 1}',
          spec: 'سماكة ${o.thickness} مم × عرض ${o.width} م × طول $len$countSuffix',
          weight: fmt.format(wVal),
        ));
      }
      if (o.scrapWeight > 0) {
        rows.add((
          item: 'هالك تفريد أمانة',
          spec: o.scrapNotes.trim().isNotEmpty ? o.scrapNotes.trim() : 'هالك ناتج عن التفريد',
          weight: fmt.format(o.scrapWeight),
        ));
      }
    } else {
      rows.add((
        item: 'رول أمانة (خارج المخزون)',
        spec: 'سماكة ${o.thickness} مم × عرض ${o.width} م',
        weight: fmt.format(o.weight),
      ));
    }

    if (!mounted) return;
    await MastoPdfActions.showOptionsSheet(
      context: context,
      title: '${isDelivered ? 'مذكرة إخراج أمانة' : 'إيصال استلام أمانة'} — ${o.code ?? o.ownerName}',
      fileName: 'trust_${o.code ?? o.id.substring(0, 6)}.pdf',
      buildBytes: () => MastoInvoicePdfBuilder.buildTrustReceiptA4(
        orderCode: o.code ?? 'محلي',
        qrData: o.code ?? o.id,
        createdAt: isDelivered ? (o.deliveredAt ?? o.updatedAt) : o.createdAt,
        ownerName: o.ownerName,
        statusLabel: _statusLabel(o.status),
        isDelivered: isDelivered,
        totalWeight: o.weight,
        thickness: o.thickness,
        width: o.width,
        rows: rows,
        recipientName: o.recipient,
        outputNotes: o.outputNotes,
        notes: o.notes,
        footerAddress: footerAddress,
        footerPhones: footerPhones,
        footerNote: footerNote,
      ),
    );
  }

  void _showCoilDetails(CustomerCoilOrder o) {
    final fmt = NumberFormat('#,##0.##');
    final sheets = _parseSheets(o.sheetsJson);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'أمانة ${o.code ?? 'محلي'} — ${o.ownerName}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _statusColor(o.status).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(_statusLabel(o.status), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _statusColor(o.status))),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              MastoPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الوزن: ${fmt.format(o.weight)} كغ · سماكة ${o.thickness} × عرض ${o.width}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text('الاستلام: ${DateFormat('dd/MM/yyyy HH:mm').format(o.createdAt.toLocal())}'),
                    if (o.notes.isNotEmpty) Text('ملاحظات: ${o.notes}'),
                    if (sheets.isNotEmpty) ...[
                      const Divider(height: 14),
                      const Text('تفاصيل التفريد:', style: TextStyle(fontWeight: FontWeight.w800, color: MastoColors.primary)),
                      for (var i = 0; i < sheets.length; i++)
                        Text('• ${o.thickness}×${o.width}×${sheets[i]['length']} — ${sheets[i]['weight']} كغ (العدد: ${sheets[i]['count'] ?? '—'})', style: const TextStyle(fontSize: 12)),
                      Text('هالك الأمانة: ${fmt.format(o.scrapWeight)} كغ ${o.scrapNotes}', style: const TextStyle(fontSize: 12, color: MastoColors.danger)),
                    ],
                    if (o.outputNotes.isNotEmpty) Text('تفاصيل الإخراج: ${o.outputNotes}', style: const TextStyle(fontSize: 12)),
                    if (o.recipient.isNotEmpty) Text('المستلم: ${o.recipient}', style: const TextStyle(fontWeight: FontWeight.w700, color: MastoColors.success)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (o.status == 'received') ...[
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _openFlattenSheet(o);
                  },
                  icon: const Icon(Icons.layers_rounded),
                  label: const Text('تفريد الأمانة (تغيير الحالة إلى مفرد)'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _openDeliverSheet(o);
                  },
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('إخراج وتسليم مباشر مع ملاحظة الناتج'),
                ),
              ] else if (o.status == 'ready') ...[
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: MastoColors.success, foregroundColor: Colors.white),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _openDeliverSheet(o);
                  },
                  icon: const Icon(Icons.local_shipping_outlined),
                  label: const Text('إخراج وتسليم الأمانة لصاحبها'),
                ),
              ],
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  _printCoilReceipt(o);
                },
                icon: const Icon(Icons.print_outlined),
                label: const Text('طباعة / حفظ إيصال QR'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _toast(String msg, Color bg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: bg));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<CustomerCoilOrder>>(
      stream: (widget.db.select(widget.db.customerCoilOrders)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
      builder: (_, snap) {
        final all = snap.data ?? [];
        final q = _query.trim().toLowerCase();
        final list = all.where((o) {
          if (_statusFilter != 'all' && o.status != _statusFilter) return false;
          if (q.isEmpty) return true;
          return [o.code, o.ownerName, o.phone, o.recipient, o.notes]
              .whereType<String>()
              .any((s) => s.toLowerCase().contains(q));
        }).toList();

        return MastoAppShell(
          title: 'تفريد أمانات',
          subtitle: 'استلام ← تفريد (مفرد) ← إخراج وتسليم',
          extraActions: [
            IconButton(
              tooltip: 'تصدير Excel',
              onPressed: list.isEmpty
                  ? null
                  : () => MastoExcelExporter.exportAndShare(
                        fileName: 'customer_coils.xlsx',
                        sheetName: 'تفريد الأمانات',
                        headers: ['الكود', 'صاحب الأمانة', 'الوزن (كغ)', 'السماكة', 'العرض', 'الحالة', 'الهالك', 'المستلم', 'التاريخ'],
                        rows: list
                            .map((o) => [
                                  o.code ?? 'محلي',
                                  o.ownerName,
                                  o.weight,
                                  o.thickness,
                                  o.width,
                                  _statusLabel(o.status),
                                  o.scrapWeight,
                                  o.recipient,
                                  DateFormat('dd/MM/yyyy HH:mm').format(o.createdAt.toLocal()),
                                ])
                            .toList(),
                      ),
              icon: const Icon(Icons.download_rounded, color: MastoColors.primary),
            ),
          ],
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => setState(() => _showNewForm = !_showNewForm),
            backgroundColor: MastoColors.primary,
            foregroundColor: const Color(0xFF14161A),
            icon: Icon(_showNewForm ? Icons.close_rounded : Icons.add_rounded),
            label: Text(_showNewForm ? 'إغلاق النموذج' : 'استلام أمانة'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 84),
            children: [
              if (_showNewForm) ...[
                MastoPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('استلام رول عميل للتفريد', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: MastoColors.primary)),
                      const SizedBox(height: 10),
                      StreamBuilder<List<DirectoryEntry>>(
                        stream: _directoryRepo.watchByKind('customer'),
                        builder: (_, dirSnap) {
                          final namesSet = <String>{
                            for (final e in (dirSnap.data ?? const <DirectoryEntry>[]))
                              if (e.name.trim().isNotEmpty) e.name.trim(),
                            for (final o in all)
                              if (o.ownerName.trim().isNotEmpty) o.ownerName.trim(),
                            if (_selectedOwner != null && _selectedOwner!.trim().isNotEmpty) _selectedOwner!.trim(),
                          };
                          final ownerNames = namesSet.toList()..sort();
                          final activeVal = ownerNames.contains(_selectedOwner) ? _selectedOwner : null;
                          return Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  key: ValueKey('trust-owner-${ownerNames.length}-$activeVal'),
                                  initialValue: activeVal,
                                  isExpanded: true,
                                  decoration: const InputDecoration(labelText: 'اسم صاحب الأمانة *'),
                                  items: ownerNames
                                      .map((n) => DropdownMenuItem(value: n, child: Text(n, overflow: TextOverflow.ellipsis)))
                                      .toList(),
                                  onChanged: (v) => setState(() => _selectedOwner = v),
                                ),
                              ),
                              const SizedBox(width: 6),
                              IconButton.filledTonal(
                                tooltip: 'إضافة صاحب أمانة جديد',
                                onPressed: _addNewOwnerName,
                                icon: const Icon(Icons.person_add_alt_1_rounded, color: MastoColors.primary),
                              ),
                            ],
                          );
                        },
                      ),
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
                      ElevatedButton.icon(onPressed: _receive, icon: const Icon(Icons.save_rounded), label: const Text('حفظ استلام الأمانة')),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(hintText: 'بحث بالكود أو صاحب الأمانة أو المستلم...', prefixIcon: Icon(Icons.search_rounded)),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (k, l) in [
                      ('all', 'الكل (${all.length})'),
                      ('received', 'مستلمة (${all.where((x) => x.status == 'received').length})'),
                      ('ready', 'مفردة (${all.where((x) => x.status == 'ready').length})'),
                      ('delivered', 'تم الإخراج (${all.where((x) => x.status == 'delivered').length})'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(label: Text(l, style: const TextStyle(fontSize: 11)), selected: _statusFilter == k, onSelected: (_) => setState(() => _statusFilter = k)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(child: Text('لا توجد أمانات مطابقة', style: TextStyle(color: context.mastoMutedFg))),
                ),
              for (final o in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: MastoPanel(
                    onTap: () => _showCoilDetails(o),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${o.code ?? 'محلي'} · ${o.ownerName}',
                                    style: const TextStyle(fontWeight: FontWeight.w800),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    'رول ${o.thickness}×${o.width} · ${NumberFormat('#,##0.##').format(o.weight)} كغ',
                                    style: TextStyle(fontSize: 12, color: context.mastoMutedFg),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: _statusColor(o.status).withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(_statusLabel(o.status), style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _statusColor(o.status))),
                            ),
                          ],
                        ),
                        if (o.status != 'delivered') ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              if (o.status == 'received')
                                Expanded(
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 34)),
                                    onPressed: () => _openFlattenSheet(o),
                                    icon: const Icon(Icons.layers_rounded, size: 15),
                                    label: const Text('تفريد (مفرد)', style: TextStyle(fontSize: 12)),
                                  ),
                                ),
                              if (o.status == 'received') const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    minimumSize: const Size(0, 34),
                                    backgroundColor: MastoColors.success,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: () => _openDeliverSheet(o),
                                  icon: const Icon(Icons.local_shipping_outlined, size: 15),
                                  label: const Text('إخراج وتسليم', style: TextStyle(fontSize: 12)),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
