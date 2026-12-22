import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/export/excel_exporter.dart';
import '../../core/network/dio_client.dart';
import '../../core/sync/connectivity_service.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/date_range_filter.dart';
import '../../core/widgets/masto_shell.dart';
import '../../core/widgets/movement_details_sheet.dart';
import '../../data/local/app_database.dart' hide Material;
import '../../data/sync/sync_engine.dart';

/// واجهة المحاسب المطابقة للموقع (Offline-First):
/// - شارة وأيقونة «وارد مرتجع» مميزة.
/// - عدّادات إشعارات حية (Badges) على كل تبويب.
/// - تقرير المركبات (مرفقات صور الواردات) مع عرض الصور وتأكيد المراجعة.
/// - فلتر تاريخ + بحث + تصدير Excel (.xlsx).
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
  MastoDateRange _dateRange = const MastoDateRange();
  List<Map<String, dynamic>> _purchasePrices = [];
  bool _loadingPurchases = false;

  Future<void> _loadPurchasePrices() async {
    setState(() => _loadingPurchases = true);
    try {
      final res = await widget.dio.getTable(
        'import_purchase_prices',
        query: {'order': 'updated_at.desc', 'limit': 200},
      );
      if (mounted) {
        setState(() {
          _purchasePrices = List<Map<String, dynamic>>.from((res.data as List?) ?? []);
        });
      }
    } catch (_) {
      // أوفلاين — نعرض القائمة المحمّلة إن وجدت
    } finally {
      if (mounted) setState(() => _loadingPurchases = false);
    }
  }

  Future<void> _verifyPurchase(Map<String, dynamic> row, bool verified) async {
    if (!verified && !widget.canUnverify) {
      _toast('فك التشييك متاح للإدارة فقط', MastoColors.returnAmber);
      return;
    }
    await widget.syncEngine.enqueue(
      entityType: 'purchase_verify',
      operation: 'rpc',
      rpcName: 'set_purchase_verified',
      payload: {'p_id': row['id'], 'p_verified': verified},
    );
    setState(() => row['verified'] = verified);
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

  Future<void> _exportMovementsExcel(List<Movement> rows) async {
    final fmt = DateFormat('dd/MM/yyyy HH:mm');
    await MastoExcelExporter.exportAndShare(
      fileName: 'accountant_movements.xlsx',
      sheetName: 'حركات المحاسب',
      headers: ['النوع', 'المادة', 'المواصفة', 'الوزن (كغ)', 'الطرف', 'السائق', 'المركبة', 'مؤكدة', 'التاريخ'],
      rows: rows.map((m) {
        final isRet = m.returnOf != null && m.returnOf!.isNotEmpty;
        final kind = isRet ? 'وارد مرتجع' : (m.kind == 'import' ? 'وارد' : 'صادر');
        return [kind, m.material, m.materialSpec ?? '', m.weight, m.partyName ?? '', m.driverName ?? '', m.vehicleNumber ?? '', m.verified ? 'نعم' : 'لا', fmt.format(m.createdAt.toLocal())];
      }).toList(),
    );
  }

  void _toast(String msg, Color bg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: bg));
  }

  void _showBatchImages(ImportAttachmentBatche b) {
    final localPaths = List<String>.from(jsonDecode(b.localImagePathsJson) as List);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('مرفقات ${b.batchCode ?? ''} — ${b.vehicleNumber}'),
        content: SizedBox(
          width: double.maxFinite,
          child: localPaths.isEmpty
              ? const Text('لا توجد صور محفوظة محلياً — اسحب للتحديث عند الاتصال')
              : GridView.builder(
                  shrinkWrap: true,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                  ),
                  itemCount: localPaths.length,
                  itemBuilder: (_, i) => Image.file(File(localPaths[i]), fit: BoxFit.cover),
                ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق'))],
      ),
    );
  }

  List<Movement> _filterMovements(List<Movement> all) {
    final q = _query.trim().toLowerCase();
    return all.where((m) {
      if (!_dateRange.contains(m.createdAt)) return false;
      final isRet = m.returnOf != null && m.returnOf!.isNotEmpty;
      if (_statusFilter == 'done' && !m.verified) return false;
      if (_statusFilter == 'pending' && m.verified) return false;
      if (_typeFilter == 'return' && !isRet) return false;
      if (_typeFilter == 'import' && (m.kind != 'import' || isRet)) return false;
      if (_typeFilter == 'export' && m.kind != 'export') return false;
      if (q.isEmpty) return true;
      return [m.material, m.partyName, m.driverName, m.vehicleNumber, m.qrCode]
          .whereType<String>()
          .any((v) => v.toLowerCase().contains(q));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return MastoAppShell(
      title: 'واجهة المحاسب',
      subtitle: 'التشييك وتقرير المركبات والفواتير المسعّرة',
      syncState: widget.syncState,
      pendingCount: widget.pendingSyncCount,
      onSyncTap: () => widget.syncEngine.syncNow(),
      onToggleTheme: widget.onToggleTheme,
      onLogout: widget.onLogout,
      bottomNavItems: [
        MastoNavItem(
          label: 'الرئيسية',
          icon: Icons.home_outlined,
          activeIcon: Icons.home_rounded,
          active: true,
          onTap: () {},
        ),
        MastoNavItem(
          label: 'المرتجعات',
          icon: Icons.undo_rounded,
          onTap: widget.onOpenReturns,
        ),
      ],
      body: StreamBuilder<List<Movement>>(
        stream: widget.db.select(widget.db.movements).watch(),
        builder: (_, movSnap) => StreamBuilder<List<ImportAttachmentBatche>>(
          stream: widget.db.select(widget.db.importAttachmentBatches).watch(),
          builder: (_, batchSnap) => StreamBuilder<List<Invoice>>(
            stream: widget.db.select(widget.db.invoices).watch(),
            builder: (_, invSnap) {
              final moves = movSnap.data ?? [];
              final batches = batchSnap.data ?? [];
              final invoices = (invSnap.data ?? []).where((i) => i.priced).toList();

              final moveBadge = moves.where((m) => !m.verified).length;
              final retBadge = moves.where((m) => !m.verified && (m.returnOf?.isNotEmpty ?? false)).length;
              final batchBadge = batches.where((b) => !b.reviewed).length;
              final invBadge = invoices.where((i) => !i.verified).length;

              final filteredMoves = _filterMovements(moves);

              return Column(
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      children: [
                        _TabPill(label: 'الحركات اليومية', icon: Icons.calendar_today, count: moveBadge, active: _tab == 'daily', onTap: () => setState(() => _tab = 'daily')),
                        _TabPill(label: 'تقرير المركبات', icon: Icons.local_shipping_outlined, count: batchBadge, active: _tab == 'vehicles', onTap: () => setState(() => _tab = 'vehicles')),
                        _TabPill(label: 'الفواتير المسعّرة', icon: Icons.attach_money, count: invBadge, active: _tab == 'invoices', onTap: () => setState(() => _tab = 'invoices')),
                        _TabPill(
                          label: 'أسعار الشراء',
                          icon: Icons.price_check_outlined,
                          count: _purchasePrices.where((p) => p['verified'] != true).length,
                          active: _tab == 'purchases',
                          onTap: () {
                            setState(() => _tab = 'purchases');
                            _loadPurchasePrices();
                          },
                        ),
                        _TabPill(label: 'تفريد أمانات', icon: Icons.layers_outlined, count: 0, active: _tab == 'coils', onTap: () => setState(() => _tab = 'coils')),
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
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: MastoDateRangeBar(
                      range: _dateRange,
                      onChanged: (r) => setState(() => _dateRange = r),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: _tab == 'vehicles'
                        ? _buildVehicles(batches)
                        : _tab == 'invoices'
                            ? _buildInvoices(invoices)
                            : _tab == 'purchases'
                                ? _buildPurchasePrices()
                                : _tab == 'coils'
                                    ? _buildCustomerCoils()
                                    : _buildMovements(filteredMoves),
                  ),
                ],
              );
            },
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
                      onTap: () => MastoMovementDetailsSheet.show(context, m),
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

  Widget _buildVehicles(List<ImportAttachmentBatche> all) {
    final q = _query.trim().toLowerCase();
    final rows = all.where((b) {
      if (!_dateRange.contains(b.createdAt)) return false;
      if (q.isEmpty) return true;
      return [b.batchCode, b.vehicleNumber, b.driverName, b.notes]
          .whereType<String>()
          .any((v) => v.toLowerCase().contains(q));
    }).toList();
    if (rows.isEmpty) return Center(child: Text('لا توجد مرفقات واردات بعد', style: TextStyle(color: context.mastoMutedFg)));
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: rows.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final b = rows[i];
        return MastoPanel(
          onTap: () => _showBatchImages(b),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              IconButton(
                icon: Icon(b.reviewed ? Icons.check_circle_rounded : Icons.radio_button_unchecked, color: b.reviewed ? MastoColors.success : context.mastoMutedFg),
                onPressed: () => _verifyBatch(b, !b.reviewed),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${b.vehicleNumber.isEmpty ? '—' : b.vehicleNumber} · ${b.driverName.isEmpty ? '—' : b.driverName}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('${b.batchCode ?? 'محلي'} · ${NumberFormat('#,##0.##').format(b.totalWeight)} كغ · ${DateFormat('dd/MM/yyyy HH:mm').format(b.createdAt.toLocal())}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                  ],
                ),
              ),
              IconButton(icon: const Icon(Icons.photo_library_outlined, color: MastoColors.primary), onPressed: () => _showBatchImages(b)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInvoices(List<Invoice> all) {
    final q = _query.trim().toLowerCase();
    final rows = all.where((inv) {
      if (!_dateRange.contains(inv.createdAt)) return false;
      if (q.isEmpty) return true;
      return [inv.invoiceNumber, inv.customerName].whereType<String>().any((v) => v.toLowerCase().contains(q));
    }).toList();
    if (rows.isEmpty) return Center(child: Text('لا توجد فواتير مسعّرة بعد', style: TextStyle(color: context.mastoMutedFg)));
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: rows.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final inv = rows[i];
        return MastoPanel(
          onTap: () async {
            final items = await (widget.db.select(widget.db.invoiceItems)..where((t) => t.invoiceId.equals(inv.id))).get();
            final fmt = NumberFormat('#,##0.##');
            if (!mounted) return;
            await showModalBottomSheet<void>(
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
                      Text('فاتورة ${inv.invoiceNumber ?? 'محلي'} — ${inv.customerName}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary)),
                      const SizedBox(height: 8),
                      Text('الوزن: ${fmt.format(inv.total)} كغ · الإجمالي المسعّر: ${fmt.format(inv.pricedTotal ?? 0)}'),
                      Text('السائق: ${inv.driverName ?? '—'} · المركبة: ${inv.vehicleNumber ?? '—'}'),
                      const Divider(height: 18),
                      for (final it in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text('• ${it.material} (${it.materialSpec ?? '—'}): ${fmt.format(it.weight ?? 0)} كغ × ${fmt.format(it.unitPrice ?? 0)} = ${fmt.format(it.lineTotal ?? 0)}'),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
                    Text('${inv.invoiceNumber ?? 'محلي'} · ${inv.customerName}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('الوزن: ${NumberFormat('#,##0.##').format(inv.total)} كغ', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                  ],
                ),
              ),
              Text(NumberFormat('#,##0.##').format(inv.pricedTotal ?? 0), style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPurchasePrices() {
    if (_loadingPurchases) return const Center(child: CircularProgressIndicator());
    final fmt = NumberFormat('#,##0.##');
    final q = _query.trim().toLowerCase();
    final rows = _purchasePrices.where((p) {
      if (q.isEmpty) return true;
      return [p['priced_by_name'], p['notes'], p['movement_id']]
          .whereType<String>()
          .any((v) => v.toLowerCase().contains(q));
    }).toList();
    if (rows.isEmpty) {
      return Center(child: Text('لا توجد أسعار شراء مسجّلة بعد (تتطلب اتصالاً للتحميل)', style: TextStyle(color: context.mastoMutedFg)));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: rows.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final r = rows[i];
        final verified = r['verified'] == true;
        final unitPrice = (r['unit_price'] as num?)?.toDouble() ?? 0;
        final totalPrice = (r['total_price'] as num?)?.toDouble() ?? 0;
        return MastoPanel(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              IconButton(
                icon: Icon(verified ? Icons.check_circle_rounded : Icons.radio_button_unchecked, color: verified ? MastoColors.success : context.mastoMutedFg),
                onPressed: () => _verifyPurchase(r, !verified),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('سعر الطن: ${fmt.format(unitPrice)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('${r['priced_by_name'] ?? 'المدير'} · ${r['notes'] ?? '—'}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                  ],
                ),
              ),
              Text(fmt.format(totalPrice), style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCustomerCoils() {
    final fmt = NumberFormat('#,##0.##');
    return StreamBuilder<List<CustomerCoilOrder>>(
      stream: widget.db.select(widget.db.customerCoilOrders).watch(),
      builder: (_, snap) {
        final q = _query.trim().toLowerCase();
        final rows = (snap.data ?? []).where((c) {
          if (q.isEmpty) return true;
          return [c.ownerName, c.phone, c.status, c.notes].whereType<String>().any((s) => s.toLowerCase().contains(q));
        }).toList();
        if (rows.isEmpty) {
          return Center(child: Text('لا توجد أمانات تفريد مسجّلة محلياً', style: TextStyle(color: context.mastoMutedFg)));
        }
        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: rows.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, i) {
            final c = rows[i];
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
                          Text('تفاصيل تفريد أمانة — ${c.ownerName}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary)),
                          const SizedBox(height: 10),
                          Text('الهاتف: ${c.phone.isEmpty ? '—' : c.phone}'),
                          Text('الوزن: ${fmt.format(c.weight)} كغ'),
                          Text('السماكة × العرض: ${c.thickness} × ${c.width}'),
                          Text('الحالة: ${c.status}'),
                          if (c.notes.isNotEmpty) Text('ملاحظات: ${c.notes}'),
                        ],
                      ),
                    ),
                  ),
                );
              },
              child: Row(
                children: [
                  const Icon(Icons.layers_outlined, color: MastoColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.ownerName, style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text('${c.thickness}×${c.width} · ${c.status}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                      ],
                    ),
                  ),
                  Text('${fmt.format(c.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.accent)),
                ],
              ),
            );
          },
        );
      },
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
        borderRadius: BorderRadius.circular(12),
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
