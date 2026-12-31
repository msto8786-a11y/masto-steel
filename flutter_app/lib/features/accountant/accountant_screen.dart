import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart' show InsertMode, OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/catalog/steel_catalog.dart';
import '../../core/export/excel_exporter.dart';
import '../../core/network/dio_client.dart';
import '../../core/printing/pdf_actions.dart';
import '../../core/sync/connectivity_service.dart';
import '../../core/inventory/movement_log.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/date_range_filter.dart';
import '../../core/widgets/masto_shell.dart';
import '../../core/widgets/movement_details_sheet.dart';
import '../../data/local/app_database.dart' hide Material;
import '../../data/sync/sync_engine.dart';
import '../invoices/invoice_pdf_builder.dart';

/// واجهة المحاسب المطابقة للموقع (Offline-First):
/// - تقرير المركبات الكامل (ملخص مركبات، تفاصيل الدفعة والحركات المرتبطة، تحميل الصور السحابية والمحلية، عارض صور بالحجم الكامل مع Zoom، تصدير Excel).
/// - تفاصيل الفواتير المسعّرة مع جميع البنود والمواصفات (من Drift مع جلب فوري من السيرفر إذا لزم).
/// - أسعار الشراء وتفريد الأمانات والحركات اليومية مع شارات الإشعارات والتشييك.
class AccountantScreen extends StatefulWidget {
  const AccountantScreen({
    super.key,
    required this.db,
    required this.dio,
    required this.syncEngine,
    required this.syncState,
    required this.pendingSyncCount,
    required this.canUnverify,
    required this.onOpenReturns,
    this.onToggleTheme,
    this.onLogout,
  });

  final AppDatabase db;
  final DioClient dio;
  final SyncEngine syncEngine;
  final NetworkSyncState syncState;
  final int pendingSyncCount;
  final bool canUnverify;
  final VoidCallback onOpenReturns;
  final VoidCallback? onToggleTheme;
  final VoidCallback? onLogout;

  @override
  State<AccountantScreen> createState() => _AccountantScreenState();
}

class _AccountantScreenState extends State<AccountantScreen> {
  String _tab = 'daily'; // daily | vehicles | invoices | purchases | coils
  String _query = '';
  String _statusFilter = 'all'; // all | pending | done
  String _typeFilter = 'all'; // all | import | export | return
  String _selectedVehicle = '';
  MastoDateRange _dateRange = const MastoDateRange();

  Future<void> _verifyPurchase(ImportPurchasePrice row, bool verified) async {
    if (!verified && !widget.canUnverify) {
      _toast('فك التشييك متاح للإدارة فقط', MastoColors.returnAmber);
      return;
    }
    await (widget.db.update(widget.db.importPurchasePrices)..where((t) => t.id.equals(row.id))).write(
      ImportPurchasePricesCompanion(verified: Value(verified), updatedAt: Value(DateTime.now().toUtc())),
    );
    await widget.syncEngine.enqueue(
      entityType: 'purchase_verify',
      operation: 'rpc',
      rpcName: 'set_purchase_verified',
      payload: {'p_movement_id': row.movementId, 'p_verified': verified},
    );
    _toast(verified ? 'تم تأكيد سعر الشراء' : 'أُلغي التأكيد', MastoColors.success);
  }

  Future<void> _verifyMovement(Movement m, bool verified) async {
    if (!verified && !widget.canUnverify) {
      _toast('فك التشييك متاح للإدارة فقط', MastoColors.returnAmber);
      return;
    }
    await (widget.db.update(widget.db.movements)..where((t) => t.id.equals(m.id))).write(
      MovementsCompanion(verified: Value(verified), updatedAt: Value(DateTime.now().toUtc())),
    );
    await widget.syncEngine.enqueue(
      entityType: 'movement_verify',
      operation: 'rpc',
      rpcName: 'set_movement_verified',
      payload: {'_id': m.id, '_verified': verified},
    );
    _toast(verified ? 'تم التشييك' : 'أُلغي التشييك', MastoColors.success);
  }

  Future<void> _verifyBatch(ImportAttachmentBatche b, bool reviewed) async {
    if (!reviewed && !widget.canUnverify) {
      _toast('فك التشييك متاح للإدارة فقط', MastoColors.returnAmber);
      return;
    }
    await (widget.db.update(widget.db.importAttachmentBatches)..where((t) => t.id.equals(b.id))).write(
      ImportAttachmentBatchesCompanion(reviewed: Value(reviewed), updatedAt: Value(DateTime.now().toUtc())),
    );
    await widget.syncEngine.enqueue(
      entityType: 'batch_verify',
      operation: 'rpc',
      rpcName: 'set_attachment_batch_reviewed',
      payload: {'p_id': b.id, 'p_reviewed': reviewed},
    );
    _toast(reviewed ? 'تم تأكيد مراجعة المرفقات' : 'أُلغي التأكيد', MastoColors.success);
  }

  Future<void> _verifyInvoice(Invoice inv, bool verified) async {
    if (!verified && !widget.canUnverify) {
      _toast('فك التشييك متاح للإدارة فقط', MastoColors.returnAmber);
      return;
    }
    await (widget.db.update(widget.db.invoices)..where((t) => t.id.equals(inv.id))).write(
      InvoicesCompanion(verified: Value(verified), updatedAt: Value(DateTime.now().toUtc())),
    );
    await widget.syncEngine.enqueue(
      entityType: 'invoice_verify',
      operation: 'rpc',
      rpcName: 'set_invoice_verified',
      payload: {'_id': inv.id, '_verified': verified},
    );
    _toast(verified ? 'تم تأكيد الفاتورة' : 'أُلغي التأكيد', MastoColors.success);
  }

  Future<void> _verifyCoil(CustomerCoilOrder c) async {
    await (widget.db.update(widget.db.customerCoilOrders)..where((t) => t.id.equals(c.id))).write(
      CustomerCoilOrdersCompanion(verifiedAt: Value(DateTime.now().toUtc())),
    );
    await widget.syncEngine.enqueue(
      entityType: 'customer_coil_action',
      operation: 'rpc',
      rpcName: 'customer_coil_action',
      payload: {'_action': 'verify', '_data': {'id': c.id}},
    );
    _toast('تم تأكيد متابعة الأمانة', MastoColors.success);
  }

  Future<void> _exportMovementsExcel(List<Movement> rows) async {
    final fmt = DateFormat('dd/MM/yyyy HH:mm');
    await MastoExcelExporter.exportAndShare(
      fileName: 'accountant_movements.xlsx',
      sheetName: 'حركات المحاسب',
      headers: ['النوع', 'المادة', 'المواصفة', 'الوزن (كغ)', 'الطرف', 'السائق', 'المركبة', 'مؤكدة', 'التاريخ'],
      rows: rows.map((m) {
        final isRet = m.returnOf != null && m.returnOf!.isNotEmpty;
        final kind = isRet ? 'وارد مرتجع' : (m.kind == 'import' ? 'وارد' : 'صادر');
        return [
          kind,
          m.material,
          SteelCatalog.displaySpec(m.material, m.materialSpec),
          m.weight,
          m.partyName ?? '',
          m.driverName ?? '',
          m.vehicleNumber ?? '',
          m.verified ? 'نعم' : 'لا',
          fmt.format(m.createdAt.toLocal()),
        ];
      }).toList(),
    );
  }

  Future<void> _exportVehiclesExcel(List<ImportAttachmentBatche> rows) async {
    final fmt = DateFormat('dd/MM/yyyy HH:mm');
    await MastoExcelExporter.exportAndShare(
      fileName: 'vehicle_report_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.xlsx',
      sheetName: 'تقرير المركبات',
      headers: ['رمز الدفعة', 'التاريخ والوقت', 'رقم المركبة', 'اسم السائق', 'عدد الواردات', 'إجمالي الوزن (كغ)', 'عدد الصور', 'الحالة', 'ملاحظات', 'المرسل'],
      rows: rows.map((b) {
        final ids = _decodeStringList(b.movementIdsJson);
        final imgs = _countImages(b);
        return [
          b.batchCode ?? 'محلي',
          fmt.format(b.createdAt.toLocal()),
          b.vehicleNumber.isEmpty ? '—' : b.vehicleNumber,
          b.driverName.isEmpty ? '—' : b.driverName,
          ids.length,
          b.totalWeight,
          imgs,
          b.reviewed ? 'مؤكدة' : 'بانتظار المراجعة',
          b.notes,
          b.createdByName,
        ];
      }).toList(),
    );
  }

  List<String> _decodeStringList(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) return decoded.map((e) => e.toString()).toList();
    } catch (_) {}
    return [];
  }

  List<Map<String, String>> _decodeRemoteImages(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((m) => {'name': m['name']?.toString() ?? 'صورة', 'path': m['path']?.toString() ?? ''})
            .where((m) => m['path']!.isNotEmpty)
            .toList();
      }
    } catch (_) {}
    return [];
  }

  int _countImages(ImportAttachmentBatche b) {
    final remote = _decodeRemoteImages(b.remoteImagesJson).length;
    final local = _decodeStringList(b.localImagePathsJson).length;
    return remote > 0 ? remote : local;
  }

  void _toast(String msg, Color bg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: bg));
  }

  /// فتح تفاصيل دفعة المركبة مع الحركات المرتبطة ومعرض الصور (محلي + سحابي عبر Signed URLs)
  /// وعند الضغط على أي صورة تُفتح بالحجم الكامل مع Zoom وتقليب بين الصور.
  Future<void> _showBatchDetails(ImportAttachmentBatche b, List<Movement> allMoves) async {
    final fmt = NumberFormat('#,##0.##');
    final movementIds = _decodeStringList(b.movementIdsJson).toSet();
    final linkedMoves = allMoves.where((m) => movementIds.contains(m.id)).toList();
    final localPaths = _decodeStringList(b.localImagePathsJson).where((p) => File(p).existsSync()).toList();
    final remoteMeta = _decodeRemoteImages(b.remoteImagesJson);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => _BatchDetailsModal(
        batch: b,
        linkedMoves: linkedMoves,
        localPaths: localPaths,
        remoteMeta: remoteMeta,
        dio: widget.dio,
        fmt: fmt,
        canUnverify: widget.canUnverify,
        onToggleReview: () {
          Navigator.pop(ctx);
          _verifyBatch(b, !b.reviewed);
        },
      ),
    );
  }

  /// جلب وعرض تفاصيل الفاتورة كاملةً (مع البنود والمواصفات والأسعار + سحب فوري من السيرفر إذا لزم).
  Future<void> _showInvoiceDetails(Invoice inv) async {
    var items = await (widget.db.select(widget.db.invoiceItems)..where((t) => t.invoiceId.equals(inv.id))).get();
    if (items.isEmpty) {
      try {
        final res = await widget.dio.getTable(
          'invoice_items',
          select: 'id,invoice_id,material,material_spec,weight,quantity,unit_price,line_total',
          query: {'invoice_id': 'eq.${inv.id}'},
        );
        final list = (res.data as List?) ?? [];
        if (list.isNotEmpty) {
          await widget.db.batch((b) {
            for (final raw in list) {
              final it = raw as Map<String, dynamic>;
              b.insert(
                widget.db.invoiceItems,
                InvoiceItemsCompanion.insert(
                  id: it['id'].toString(),
                  invoiceId: inv.id,
                  material: it['material']?.toString() ?? '',
                  materialSpec: Value(it['material_spec']?.toString()),
                  weight: Value((it['weight'] as num?)?.toDouble()),
                  quantity: Value((it['quantity'] as num?)?.toDouble()),
                  unitPrice: Value((it['unit_price'] as num?)?.toDouble()),
                  lineTotal: Value((it['line_total'] as num?)?.toDouble()),
                ),
                mode: InsertMode.insertOrReplace,
              );
            }
          });
          items = await (widget.db.select(widget.db.invoiceItems)..where((t) => t.invoiceId.equals(inv.id))).get();
        }
      } catch (_) {}
    }

    final fmt = NumberFormat('#,##0.##');
    if (!mounted) return;
    await showModalBottomSheet<void>(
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
                      'فاتورة ${inv.invoiceNumber ?? 'محلي'} — ${inv.customerName}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary),
                    ),
                  ),
                  Text(
                    DateFormat('dd/MM/yyyy HH:mm').format(inv.createdAt.toLocal()),
                    style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              MastoPanel(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الوزن الإجمالي: ${fmt.format(inv.total)} كغ', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('المبلغ المسعّر: ${fmt.format(inv.pricedTotal ?? 0)}', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
                    if ((inv.pricedByName ?? '').isNotEmpty) Text('سعّرها: ${inv.pricedByName}', style: TextStyle(fontSize: 12, color: context.mastoMutedFg)),
                    Text('السائق: ${inv.driverName ?? '—'} · المركبة: ${inv.vehicleNumber ?? '—'}', style: TextStyle(fontSize: 12, color: context.mastoMutedFg)),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text('بنود الفاتورة (${items.length}):', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              const SizedBox(height: 6),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text('لا توجد بنود متوفرة لهذه الفاتورة (اسحب للتحديث عند الاتصال)', style: TextStyle(color: context.mastoMutedFg)),
                )
              else
                for (var idx = 0; idx < items.length; idx++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: MastoPanel(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text('${idx + 1}. ${items[idx].material}', style: const TextStyle(fontWeight: FontWeight.w800)),
                              ),
                              Text('${fmt.format(items[idx].weight ?? 0)} كغ', style: const TextStyle(fontWeight: FontWeight.w900)),
                            ],
                          ),
                          if (SteelCatalog.displaySpec(items[idx].material, items[idx].materialSpec).isNotEmpty)
                            Text(
                              'المواصفة: ${SteelCatalog.displaySpec(items[idx].material, items[idx].materialSpec)}',
                              style: TextStyle(fontSize: 12, color: context.mastoMutedFg),
                            ),
                          if (items[idx].quantity != null && items[idx].quantity! > 0)
                            Text('العدد: ${fmt.format(items[idx].quantity)}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('سعر الطن: ${fmt.format(items[idx].unitPrice ?? 0)}', style: const TextStyle(fontSize: 12)),
                              Text('الإجمالي: ${fmt.format(items[idx].lineTotal ?? 0)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: MastoColors.primary)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        MastoPdfActions.showOptionsSheet(
                          context: context,
                          title: 'فاتورة ${inv.invoiceNumber ?? 'محلي'}',
                          fileName: 'invoice_${inv.invoiceNumber ?? inv.id.substring(0, 6)}.pdf',
                          buildBytes: () => MastoInvoicePdfBuilder.buildA4(
                            invoiceNumber: inv.invoiceNumber ?? 'محلي',
                            createdAt: inv.createdAt,
                            customerName: inv.customerName,
                            driverName: inv.driverName ?? '',
                            vehicleNumber: inv.vehicleNumber ?? '',
                            totalWeight: inv.total,
                            totalInArabicWords: 'فقط ${fmt.format(inv.total)} كيلوغرام لا غير',
                            items: items
                                .map((it) => (
                                      material: it.material,
                                      spec: SteelCatalog.displaySpec(it.material, it.materialSpec),
                                      weight: fmt.format(it.weight ?? 0),
                                    ))
                                .toList(),
                            footerAddress: 'سوريا - ريف دمشق - مدينة عدرا الصناعية',
                            footerPhones: const ['+963 944 862 113', '+963 962 551 000'],
                          ),
                        );
                      },
                      icon: const Icon(Icons.print_outlined, size: 18),
                      label: const Text('طباعة / PDF'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: (inv.verified && !widget.canUnverify)
                          ? null
                          : () {
                              Navigator.pop(ctx);
                              _verifyInvoice(inv, !inv.verified);
                            },
                      icon: Icon(inv.verified ? Icons.verified_rounded : Icons.check_circle_outline_rounded, size: 18),
                      label: Text(inv.verified ? 'مؤكدة' : 'تأكيد الفاتورة'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// استبعاد الحركات الناتجة عن الدرفلة والهالك فقط من قائمة حركات المحاسب ووارداته (مع إبقاء واردات الألواح اليدوية).
  bool _isRolledOrScrap(Movement m) {
    if ((m.rollingJobId ?? '').isNotEmpty) return true;
    if (isScrapMovement(m)) return true;
    return false;
  }

  List<Movement> _filterMovements(List<Movement> all) {
    final q = _query.trim().toLowerCase();
    return all.where((m) {
      if (_isRolledOrScrap(m)) return false;
      if (!_dateRange.contains(m.createdAt)) return false;
      final isRet = m.returnOf != null && m.returnOf!.isNotEmpty;
      if (_statusFilter == 'done' && !m.verified) return false;
      if (_statusFilter == 'pending' && m.verified) return false;
      if (_typeFilter == 'return' && !isRet) return false;
      if (_typeFilter == 'import' && (m.kind != 'import' || isRet)) return false;
      if (_typeFilter == 'export' && m.kind != 'export') return false;
      if (q.isEmpty) return true;
      return [m.material, m.materialSpec, m.partyName, m.driverName, m.vehicleNumber, m.qrCode]
          .whereType<String>()
          .any((v) => v.toLowerCase().contains(q));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Movement>>(
      stream: (widget.db.select(widget.db.movements)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
      builder: (_, movSnap) => StreamBuilder<List<ImportAttachmentBatche>>(
        stream: (widget.db.select(widget.db.importAttachmentBatches)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
        builder: (_, batchSnap) => StreamBuilder<List<Invoice>>(
          stream: (widget.db.select(widget.db.invoices)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
          builder: (_, invSnap) => StreamBuilder<List<ImportPurchasePrice>>(
            stream: (widget.db.select(widget.db.importPurchasePrices)..orderBy([(t) => OrderingTerm.desc(t.pricedAt)])).watch(),
            builder: (_, purSnap) => StreamBuilder<List<CustomerCoilOrder>>(
              stream: (widget.db.select(widget.db.customerCoilOrders)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
              builder: (_, coilSnap) {
                final moves = movSnap.data ?? [];
                final batches = batchSnap.data ?? [];
                final invoices = (invSnap.data ?? []).where((i) => i.priced).toList();
                final purchases = purSnap.data ?? [];
                final coils = coilSnap.data ?? [];

                final moveBadge = moves.where((m) => !m.verified && !_isRolledOrScrap(m)).length;
                final retBadge = moves.where((m) => !m.verified && (m.returnOf?.isNotEmpty ?? false)).length;
                final batchBadge = batches.where((b) => !b.reviewed).length;
                final invBadge = invoices.where((i) => !i.verified).length;
                final purBadge = purchases.where((p) => !p.verified).length;
                final coilBadge = coils.where((c) => c.verifiedAt == null).length;
                final totalHomePending = moveBadge + batchBadge + invBadge + purBadge + coilBadge;

                final filteredMoves = _filterMovements(moves);

                return MastoAppShell(
                  title: 'واجهة المحاسب',
                  subtitle: 'التشييك وتقرير المركبات والفواتير المسعّرة',
                  syncState: widget.syncState,
                  pendingCount: widget.pendingSyncCount,
                  onSyncTap: () => widget.syncEngine.syncNow(force: true),
                  onToggleTheme: widget.onToggleTheme,
                  onLogout: widget.onLogout,
                  bottomNavItems: [
                    MastoNavItem(
                      label: 'الرئيسية',
                      icon: Icons.home_outlined,
                      activeIcon: Icons.home_rounded,
                      active: true,
                      badgeCount: totalHomePending,
                      onTap: () {},
                    ),
                    MastoNavItem(
                      label: 'المرتجعات',
                      icon: Icons.undo_rounded,
                      badgeCount: retBadge,
                      onTap: widget.onOpenReturns,
                    ),
                  ],
                  body: Column(
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.all(10),
                        child: Row(
                          children: [
                            _TabPill(label: 'الحركات اليومية', icon: Icons.calendar_today, count: moveBadge, active: _tab == 'daily', onTap: () => setState(() => _tab = 'daily')),
                            _TabPill(label: 'تقرير المركبات', icon: Icons.local_shipping_outlined, count: batchBadge, active: _tab == 'vehicles', onTap: () => setState(() => _tab = 'vehicles')),
                            _TabPill(label: 'الفواتير المسعّرة', icon: Icons.attach_money, count: invBadge, active: _tab == 'invoices', onTap: () => setState(() => _tab = 'invoices')),
                            _TabPill(label: 'أسعار الشراء', icon: Icons.price_check_outlined, count: purBadge, active: _tab == 'purchases', onTap: () => setState(() => _tab = 'purchases')),
                            _TabPill(label: 'تفريد أمانات', icon: Icons.layers_outlined, count: coilBadge, active: _tab == 'coils', onTap: () => setState(() => _tab = 'coils')),
                            _TabPill(label: 'المرتجعات', icon: Icons.undo_rounded, count: retBadge, active: false, onTap: widget.onOpenReturns),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                onChanged: (v) => setState(() => _query = v),
                                decoration: const InputDecoration(hintText: 'بحث سريع...', prefixIcon: Icon(Icons.search)),
                              ),
                            ),
                            if (_tab == 'daily') ...[
                              const SizedBox(width: 8),
                              IconButton.filledTonal(
                                tooltip: 'تصدير Excel',
                                onPressed: filteredMoves.isEmpty ? null : () => _exportMovementsExcel(filteredMoves),
                                icon: const Icon(Icons.download_rounded, color: MastoColors.primary),
                              ),
                            ] else if (_tab == 'vehicles') ...[
                              const SizedBox(width: 8),
                              IconButton.filledTonal(
                                tooltip: 'تصدير تقرير المركبات Excel',
                                onPressed: batches.isEmpty ? null : () => _exportVehiclesExcel(batches),
                                icon: const Icon(Icons.download_rounded, color: MastoColors.primary),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: MastoDateRangeBar(range: _dateRange, onChanged: (r) => setState(() => _dateRange = r)),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: _tab == 'vehicles'
                            ? _buildVehicles(batches, moves)
                            : _tab == 'invoices'
                                ? _buildInvoices(invoices)
                                : _tab == 'purchases'
                                    ? _buildPurchasePrices(purchases, moves)
                                    : _tab == 'coils'
                                        ? _buildCustomerCoils(coils)
                                        : _buildMovements(filteredMoves),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMovements(List<Movement> rows) {
    final fmt = NumberFormat('#,##0.##');
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              for (final (k, l) in [('all', 'الكل'), ('import', 'وارد'), ('export', 'صادر'), ('return', 'وارد مرتجع')])
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ChoiceChip(label: Text(l), selected: _typeFilter == k, onSelected: (_) => setState(() => _typeFilter = k)),
                ),
              for (final (k, l) in [('pending', 'غير مؤكدة'), ('done', 'مؤكدة')])
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: FilterChip(label: Text(l), selected: _statusFilter == k, onSelected: (v) => setState(() => _statusFilter = v ? k : 'all')),
                ),
            ],
          ),
        ),
        Expanded(
          child: rows.isEmpty
              ? Center(child: Text('لا توجد حركات مطابقة', style: TextStyle(color: context.mastoMutedFg)))
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final m = rows[i];
                    final isRet = m.returnOf != null && m.returnOf!.isNotEmpty;
                    final badge = isRet ? 'وارد مرتجع' : (m.kind == 'import' ? 'وارد' : 'صادر');
                    final color = isRet ? MastoColors.returnAmber : (m.kind == 'import' ? MastoColors.primary : MastoColors.accent);
                    return MastoPanel(
                      onTap: () => MastoMovementDetailsSheet.show(context, m, db: widget.db, dio: widget.dio),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      child: Row(
                        children: [
                          IconButton(
                            icon: Icon(m.verified ? Icons.check_circle_rounded : Icons.radio_button_unchecked, color: m.verified ? MastoColors.success : context.mastoMutedFg),
                            onPressed: () => _verifyMovement(m, !m.verified),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(6)),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (isRet) Icon(Icons.undo_rounded, size: 12, color: color),
                                          if (isRet) const SizedBox(width: 3),
                                          Text(badge, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color)),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(child: Text(m.material, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800))),
                                    Text('${fmt.format(m.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w900)),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${m.partyName ?? '—'} · ${m.driverName ?? '—'} / ${m.vehicleNumber ?? '—'} · ${DateFormat('dd/MM/yyyy HH:mm').format(m.createdAt.toLocal())}',
                                  style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildVehicles(List<ImportAttachmentBatche> all, List<Movement> allMoves) {
    final fmt = NumberFormat('#,##0.##');
    final q = _query.trim().toLowerCase();
    final rows = all.where((b) {
      if (!_dateRange.contains(b.createdAt)) return false;
      if (_statusFilter == 'done' && !b.reviewed) return false;
      if (_statusFilter == 'pending' && b.reviewed) return false;
      if (_selectedVehicle.isNotEmpty && b.vehicleNumber.trim() != _selectedVehicle) return false;
      if (q.isEmpty) return true;
      return [b.batchCode, b.vehicleNumber, b.driverName, b.notes, b.createdByName]
          .whereType<String>()
          .any((v) => v.toLowerCase().contains(q));
    }).toList();

    // تجميع حسب المركبة (مطابق للموقع)
    final vehicleSummary = <String, ({int count, double weight, int images})>{};
    for (final b in rows) {
      final key = b.vehicleNumber.trim().isEmpty ? 'غير محدد' : b.vehicleNumber.trim();
      final cur = vehicleSummary[key] ?? (count: 0, weight: 0.0, images: 0);
      vehicleSummary[key] = (
        count: cur.count + 1,
        weight: cur.weight + b.totalWeight,
        images: cur.images + _countImages(b),
      );
    }
    final totalW = rows.fold<double>(0, (s, b) => s + b.totalWeight);

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              for (final (k, l) in [('all', 'الكل'), ('pending', 'غير مراجَعة'), ('done', 'مؤكدة')])
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ChoiceChip(label: Text(l), selected: _statusFilter == k, onSelected: (_) => setState(() => _statusFilter = k)),
                ),
              if (_selectedVehicle.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: InputChip(
                    label: Text('مركبة: $_selectedVehicle'),
                    onDeleted: () => setState(() => _selectedVehicle = ''),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
          child: MastoPanel(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Text('الدفعات: ${rows.length}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                Text('المركبات: ${vehicleSummary.length}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                Text('الوزن: ${fmt.format(totalW)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: MastoColors.primary)),
              ],
            ),
          ),
        ),
        if (vehicleSummary.isNotEmpty)
          SizedBox(
            height: 66,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: vehicleSummary.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final entry = vehicleSummary.entries.elementAt(idx);
                final active = _selectedVehicle == entry.key;
                return MastoPanel(
                  onTap: () => setState(() => _selectedVehicle = active || entry.key == 'غير محدد' ? '' : entry.key),
                  borderColor: active ? MastoColors.primary : null,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.local_shipping_outlined, size: 14, color: MastoColors.primary),
                          const SizedBox(width: 4),
                          Text(entry.key, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                        ],
                      ),
                      Text(
                        '${entry.value.count} دفعة · ${entry.value.images} صورة · ${fmt.format(entry.value.weight)} كغ',
                        style: TextStyle(fontSize: 10, color: context.mastoMutedFg),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        const SizedBox(height: 6),
        Expanded(
          child: rows.isEmpty
              ? Center(child: Text('لا توجد مرفقات واردات مطابقة', style: TextStyle(color: context.mastoMutedFg)))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final b = rows[i];
                    final moveCount = _decodeStringList(b.movementIdsJson).length;
                    final imgCount = _countImages(b);
                    return MastoPanel(
                      onTap: () => _showBatchDetails(b, allMoves),
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: Icon(b.reviewed ? Icons.check_circle_rounded : Icons.radio_button_unchecked, color: b.reviewed ? MastoColors.success : context.mastoMutedFg),
                                onPressed: () => _verifyBatch(b, !b.reviewed),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${b.vehicleNumber.isEmpty ? 'بدون مركبة' : b.vehicleNumber} · ${b.driverName.isEmpty ? '—' : b.driverName}',
                                      style: const TextStyle(fontWeight: FontWeight.w800),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      '${b.batchCode ?? 'محلي'} · $moveCount وارد · ${fmt.format(b.totalWeight)} كغ',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: MastoColors.primary),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: MastoColors.primary.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.photo_library_outlined, size: 14, color: MastoColors.primary),
                                    const SizedBox(width: 4),
                                    Text('$imgCount صورة', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: MastoColors.primary)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  [
                                    if (b.createdByName.isNotEmpty) 'المرسل: ${b.createdByName}',
                                    if (b.notes.isNotEmpty) b.notes,
                                  ].join(' · '),
                                  style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                DateFormat('dd/MM/yyyy HH:mm').format(b.createdAt.toLocal()),
                                style: TextStyle(fontSize: 10, color: context.mastoMutedFg),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildInvoices(List<Invoice> all) {
    final fmt = NumberFormat('#,##0.##');
    final q = _query.trim().toLowerCase();
    final rows = all.where((inv) {
      if (!_dateRange.contains(inv.createdAt)) return false;
      if (q.isEmpty) return true;
      return [inv.invoiceNumber, inv.customerName, inv.driverName, inv.vehicleNumber]
          .whereType<String>()
          .any((v) => v.toLowerCase().contains(q));
    }).toList();
    if (rows.isEmpty) return Center(child: Text('لا توجد فواتير مسعّرة بعد', style: TextStyle(color: context.mastoMutedFg)));
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: rows.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final inv = rows[i];
        return MastoPanel(
          onTap: () => _showInvoiceDetails(inv),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: [
              IconButton(
                icon: Icon(inv.verified ? Icons.check_circle_rounded : Icons.radio_button_unchecked, color: inv.verified ? MastoColors.success : context.mastoMutedFg),
                onPressed: () => _verifyInvoice(inv, !inv.verified),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${inv.invoiceNumber ?? 'محلي'} · ${inv.customerName}', style: const TextStyle(fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(
                      'الوزن: ${fmt.format(inv.total)} كغ · ${DateFormat('dd/MM/yyyy').format(inv.createdAt.toLocal())} · اضغط لعرض البنود',
                      style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(fmt.format(inv.pricedTotal ?? 0), style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
                  Icon(Icons.chevron_left_rounded, size: 16, color: context.mastoMutedFg),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPurchasePrices(List<ImportPurchasePrice> all, List<Movement> moves) {
    final fmt = NumberFormat('#,##0.##');
    final moveMap = {for (final m in moves) m.id: m};
    final q = _query.trim().toLowerCase();
    final rows = all.where((p) {
      if (!_dateRange.contains(p.pricedAt)) return false;
      final m = moveMap[p.movementId];
      if (q.isEmpty) return true;
      return [p.pricedByName, p.notes, m?.material, m?.partyName, m?.qrCode]
          .whereType<String>()
          .any((v) => v.toLowerCase().contains(q));
    }).toList();
    if (rows.isEmpty) {
      return Center(child: Text('لا توجد أسعار شراء مسجّلة في هذه الفترة', style: TextStyle(color: context.mastoMutedFg)));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: rows.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final r = rows[i];
        final m = moveMap[r.movementId];
        return MastoPanel(
          onTap: m == null ? null : () => MastoMovementDetailsSheet.show(context, m, db: widget.db, dio: widget.dio),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              IconButton(
                icon: Icon(r.verified ? Icons.check_circle_rounded : Icons.radio_button_unchecked, color: r.verified ? MastoColors.success : context.mastoMutedFg),
                onPressed: () => _verifyPurchase(r, !r.verified),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m != null ? '${m.material} (${fmt.format(m.weight)} كغ)' : 'سعر الطن: ${fmt.format(r.unitPrice)}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '${fmt.format(r.unitPrice)} / طن · ${m?.partyName ?? r.pricedByName}${r.notes.isNotEmpty ? ' · ${r.notes}' : ''}',
                      style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Text(fmt.format(r.totalCost), style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCustomerCoils(List<CustomerCoilOrder> all) {
    final fmt = NumberFormat('#,##0.##');
    final q = _query.trim().toLowerCase();
    final rows = all.where((c) {
      if (!_dateRange.contains(c.createdAt)) return false;
      if (q.isEmpty) return true;
      return [c.code, c.ownerName, c.phone, c.status, c.notes, c.recipient].whereType<String>().any((s) => s.toLowerCase().contains(q));
    }).toList();
    if (rows.isEmpty) {
      return Center(child: Text('لا توجد أمانات تفريد مطابقة', style: TextStyle(color: context.mastoMutedFg)));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: rows.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final c = rows[i];
        final verified = c.verifiedAt != null;
        return MastoPanel(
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
                      Text('تفريد أمانة ${c.code ?? ''} — ${c.ownerName}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary)),
                      const SizedBox(height: 10),
                      Text('الهاتف: ${c.phone.isEmpty ? '—' : c.phone}'),
                      Text('الوزن: ${fmt.format(c.weight)} كغ · سماكة ${c.thickness} × عرض ${c.width}'),
                      Text('الحالة: ${c.status == 'received' ? 'مستلمة' : (c.status == 'ready' ? 'مفردة' : 'تم الإخراج')}'),
                      if (c.scrapWeight > 0) Text('الهالك: ${fmt.format(c.scrapWeight)} كغ ${c.scrapNotes}'),
                      if (c.outputNotes.isNotEmpty) Text('تفاصيل الإخراج: ${c.outputNotes}'),
                      if (c.recipient.isNotEmpty) Text('المستلم: ${c.recipient}'),
                      if (c.notes.isNotEmpty) Text('ملاحظات: ${c.notes}'),
                      const SizedBox(height: 12),
                      if (!verified)
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _verifyCoil(c);
                          },
                          icon: const Icon(Icons.check_circle_outline_rounded),
                          label: const Text('تأكيد متابعة الأمانة'),
                        )
                      else
                        Text('مؤكدة بواسطة: ${c.verifiedByName ?? 'المحاسب'}', style: const TextStyle(color: MastoColors.success, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
            );
          },
          child: Row(
            children: [
              Icon(verified ? Icons.check_circle_rounded : Icons.layers_outlined, color: verified ? MastoColors.success : MastoColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${c.code ?? ''} · ${c.ownerName}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('${c.thickness}×${c.width} · ${c.status == 'received' ? 'مستلمة' : (c.status == 'ready' ? 'مفردة' : 'تم الإخراج')}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                  ],
                ),
              ),
              Text('${fmt.format(c.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.accent)),
            ],
          ),
        );
      },
    );
  }
}

/// نافذة تفاصيل الدفعة ومعرض الصور السحابية/المحلية مع فتح أي صورة بالحجم الكامل + Zoom.
class _BatchDetailsModal extends StatefulWidget {
  const _BatchDetailsModal({
    required this.batch,
    required this.linkedMoves,
    required this.localPaths,
    required this.remoteMeta,
    required this.dio,
    required this.fmt,
    required this.canUnverify,
    required this.onToggleReview,
  });

  final ImportAttachmentBatche batch;
  final List<Movement> linkedMoves;
  final List<String> localPaths;
  final List<Map<String, String>> remoteMeta;
  final DioClient dio;
  final NumberFormat fmt;
  final bool canUnverify;
  final VoidCallback onToggleReview;

  @override
  State<_BatchDetailsModal> createState() => _BatchDetailsModalState();
}

class _BatchDetailsModalState extends State<_BatchDetailsModal> {
  final List<({String name, String? localPath, String? url})> _images = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadImages();
  }

  Future<void> _loadImages() async {
    for (final p in widget.localPaths) {
      _images.add((name: p.split(RegExp(r'[/\\]')).last, localPath: p, url: null));
    }
    for (final rm in widget.remoteMeta) {
      final path = rm['path'] ?? '';
      if (path.isEmpty) continue;
      final signed = await widget.dio.createSignedUrl(path);
      if (signed != null && signed.isNotEmpty) {
        _images.add((name: rm['name'] ?? 'صورة', localPath: null, url: signed));
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  void _openFullScreen(int initialIndex) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _FullScreenImageGallery(images: _images, initialIndex: initialIndex),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.batch;
    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'تقرير مركبة — ${b.vehicleNumber.isEmpty ? 'غير محدد' : b.vehicleNumber}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary),
                  ),
                ),
                Text(b.batchCode ?? 'محلي', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
              ],
            ),
            const SizedBox(height: 10),
            MastoPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('السائق: ${b.driverName.isEmpty ? '—' : b.driverName}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('إجمالي الوزن: ${widget.fmt.format(b.totalWeight)} كغ', style: const TextStyle(fontWeight: FontWeight.w800, color: MastoColors.primary)),
                  Text('التاريخ: ${DateFormat('dd/MM/yyyy HH:mm').format(b.createdAt.toLocal())}'),
                  if (b.createdByName.isNotEmpty) Text('المرسل: ${b.createdByName}'),
                  if (b.reviewed && (b.reviewedByName ?? '').isNotEmpty)
                    Text('تمت المراجعة بواسطة: ${b.reviewedByName}', style: const TextStyle(color: MastoColors.success, fontWeight: FontWeight.w700)),
                  if (b.notes.isNotEmpty) Text('ملاحظات: ${b.notes}'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text('الواردات المرتبطة (${widget.linkedMoves.length}):', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            const SizedBox(height: 6),
            if (widget.linkedMoves.isEmpty)
              Text('لا توجد تفاصيل حركات محمّلة لهذه الدفعة محلياً', style: TextStyle(fontSize: 12, color: context.mastoMutedFg))
            else
              for (final m in widget.linkedMoves)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: MastoPanel(
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${m.qrCode ?? ''} · ${m.material}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                              Text(
                                '${SteelCatalog.displaySpec(m.material, m.materialSpec)} · ${m.partyName ?? '—'}',
                                style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                              ),
                            ],
                          ),
                        ),
                        Text('${widget.fmt.format(m.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
                      ],
                    ),
                  ),
                ),
            const SizedBox(height: 12),
            const Text('الصور المرفقة (اضغط لفتحها بالحجم الكامل):', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            const SizedBox(height: 8),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_images.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('لا توجد صور متوفرة (تأكد من الاتصال لتحميل الصور السحابية)', style: TextStyle(color: context.mastoMutedFg)),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.05,
                ),
                itemCount: _images.length,
                itemBuilder: (_, idx) {
                  final img = _images[idx];
                  return GestureDetector(
                    onTap: () => _openFullScreen(idx),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (img.localPath != null)
                            Image.file(File(img.localPath!), fit: BoxFit.cover)
                          else
                            Image.network(
                              img.url!,
                              fit: BoxFit.cover,
                              loadingBuilder: (_, child, prog) => prog == null ? child : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                              errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined, size: 32)),
                            ),
                          Positioned(
                            bottom: 0,
                            left: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                              color: Colors.black54,
                              child: Row(
                                children: [
                                  const Icon(Icons.zoom_in_rounded, color: Colors.white, size: 14),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(img.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 10)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: (b.reviewed && !widget.canUnverify) ? null : widget.onToggleReview,
              icon: Icon(b.reviewed ? Icons.verified_rounded : Icons.check_circle_outline_rounded),
              label: Text(b.reviewed ? 'تمت المراجعة والتأكيد' : 'تأكيد مراجعة الدفعة والمرفقات'),
            ),
          ],
        ),
      ),
    );
  }
}

/// عارض صور بالحجم الكامل مع تكبير (Zoom/Pan) وتقليب بين الصور.
class _FullScreenImageGallery extends StatefulWidget {
  const _FullScreenImageGallery({required this.images, required this.initialIndex});
  final List<({String name, String? localPath, String? url})> images;
  final int initialIndex;

  @override
  State<_FullScreenImageGallery> createState() => _FullScreenImageGalleryState();
}

class _FullScreenImageGalleryState extends State<_FullScreenImageGallery> {
  late final PageController _pageCtrl;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _pageCtrl = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.images[_index];
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black87,
        foregroundColor: Colors.white,
        title: Text('${current.name} (${_index + 1}/${widget.images.length})', style: const TextStyle(fontSize: 14)),
      ),
      body: PageView.builder(
        controller: _pageCtrl,
        itemCount: widget.images.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (_, i) {
          final img = widget.images[i];
          return InteractiveViewer(
            minScale: 0.8,
            maxScale: 5.0,
            child: Center(
              child: img.localPath != null
                  ? Image.file(File(img.localPath!), fit: BoxFit.contain)
                  : Image.network(
                      img.url!,
                      fit: BoxFit.contain,
                      loadingBuilder: (_, child, prog) => prog == null ? child : const CircularProgressIndicator(color: Colors.white),
                      errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
                    ),
            ),
          );
        },
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.icon,
    required this.count,
    required this.active,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final int count;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Material(
        color: active ? MastoColors.primary : context.mastoCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: active ? MastoColors.primary : context.mastoBorder),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: active ? const Color(0xFF14161A) : MastoColors.primary),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: active ? const Color(0xFF14161A) : context.mastoFg,
                  ),
                ),
                if (count > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(color: MastoColors.danger, borderRadius: BorderRadius.circular(12)),
                    child: Text('$count', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
