import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/network/dio_client.dart';
import '../../core/sync/connectivity_service.dart';
import '../../core/theme/masto_theme.dart';
import '../../data/local/app_database.dart' hide Material;
import '../../data/sync/sync_engine.dart';

/// واجهة المحاسب (Offline-First):
/// - تقرأ من قاعدة بيانات Drift SQLite المحلية أولاً.
/// - تسمي المرتجع «وارد مرتجع» بشارة وأيقونة مميزة.
/// - تعرض عدّادات إشعارات حية (Badges) على كل تبويب.
/// - تضم تقرير المركبات (مرفقات الواردات) مع عرض الصور المحلية/المرفوعة والتأكيد.
/// - أي تشييك بدون إنترنت يُحفظ في SyncQueue ويُزامن تلقائياً عند عودة النت.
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
  });

  final AppDatabase db;
  final DioClient dio;
  final SyncEngine syncEngine;
  final NetworkSyncState syncState;
  final int pendingSyncCount;
  final bool canUnverify;
  final VoidCallback onOpenReturns;

  @override
  State<AccountantScreen> createState() => _AccountantScreenState();
}

class _AccountantScreenState extends State<AccountantScreen> {
  String _tab = 'daily'; // daily | vehicles | invoices | coils
  String _query = '';
  String _statusFilter = 'all'; // all | pending | done
  String _typeFilter = 'all'; // all | import | export | return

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
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 8, crossAxisSpacing: 8),
                  itemCount: localPaths.length,
                  itemBuilder: (_, i) => Image.file(File(localPaths[i]), fit: BoxFit.cover),
                ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('واجهة المحاسب', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Center(
              child: SyncStatusBadge(
                state: widget.syncState,
                pendingCount: widget.pendingSyncCount,
                onTap: () => widget.syncEngine.syncNow(),
              ),
            ),
          ),
        ],
      ),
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
                        _TabPill(label: 'المرتجعات', icon: Icons.undo_rounded, count: retBadge, active: false, onTap: widget.onOpenReturns),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: TextField(
                      onChanged: (v) => setState(() => _query = v),
                      decoration: const InputDecoration(hintText: 'بحث سريع...', prefixIcon: Icon(Icons.search)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: _tab == 'vehicles'
                        ? _buildVehicles(batches)
                        : _tab == 'invoices'
                            ? _buildInvoices(invoices)
                            : _buildMovements(moves),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildMovements(List<Movement> all) {
    final q = _query.trim().toLowerCase();
    final rows = all.where((m) {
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
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: rows.length,
            itemBuilder: (_, i) {
              final m = rows[i];
              final isRet = m.returnOf != null && m.returnOf!.isNotEmpty;
              final badge = isRet ? 'وارد مرتجع' : (m.kind == 'import' ? 'وارد' : 'صادر');
              final color = isRet ? MastoColors.returnAmber : (m.kind == 'import' ? MastoColors.navy : MastoColors.copper);
              return Card(
                child: ListTile(
                  leading: IconButton(
                    icon: Icon(m.verified ? Icons.check_circle : Icons.radio_button_unchecked, color: m.verified ? MastoColors.success : Colors.grey),
                    onPressed: () => _verifyMovement(m, !m.verified),
                  ),
                  title: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(6)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isRet) Icon(Icons.undo_rounded, size: 12, color: color),
                            if (isRet) const SizedBox(width: 3),
                            Text(badge, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(child: Text(m.material, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
                      Text('${NumberFormat('#,##0.##').format(m.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w800)),
                    ],
                  ),
                  subtitle: Text('${m.partyName ?? '—'} · ${m.driverName ?? '—'} / ${m.vehicleNumber ?? '—'}\n${DateFormat('dd/MM/yyyy HH:mm').format(m.createdAt.toLocal())}', style: const TextStyle(fontSize: 11)),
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
      if (q.isEmpty) return true;
      return [b.batchCode, b.vehicleNumber, b.driverName, b.notes]
          .whereType<String>()
          .any((v) => v.toLowerCase().contains(q));
    }).toList();
    if (rows.isEmpty) return const Center(child: Text('لا توجد مرفقات واردات بعد'));
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: rows.length,
      itemBuilder: (_, i) {
        final b = rows[i];
        return Card(
          child: ListTile(
            leading: IconButton(
              icon: Icon(b.reviewed ? Icons.check_circle : Icons.radio_button_unchecked, color: b.reviewed ? MastoColors.success : Colors.grey),
              onPressed: () => _verifyBatch(b, !b.reviewed),
            ),
            title: Text('${b.vehicleNumber.isEmpty ? '—' : b.vehicleNumber} · ${b.driverName.isEmpty ? '—' : b.driverName}', style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text('${b.batchCode ?? 'محلي'} · ${NumberFormat('#,##0.##').format(b.totalWeight)} كغ · ${DateFormat('dd/MM/yyyy HH:mm').format(b.createdAt.toLocal())}'),
            trailing: IconButton(icon: const Icon(Icons.photo_library_outlined, color: MastoColors.copper), onPressed: () => _showBatchImages(b)),
          ),
        );
      },
    );
  }

  Widget _buildInvoices(List<Invoice> all) {
    final q = _query.trim().toLowerCase();
    final rows = all.where((inv) {
      if (q.isEmpty) return true;
      return [inv.invoiceNumber, inv.customerName].whereType<String>().any((v) => v.toLowerCase().contains(q));
    }).toList();
    if (rows.isEmpty) return const Center(child: Text('لا توجد فواتير مسعّرة بعد'));
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: rows.length,
      itemBuilder: (_, i) {
        final inv = rows[i];
        return Card(
          child: ListTile(
            leading: IconButton(
              icon: Icon(inv.verified ? Icons.check_circle : Icons.radio_button_unchecked, color: inv.verified ? MastoColors.success : Colors.grey),
              onPressed: () => _verifyInvoice(inv, !inv.verified),
            ),
            title: Text('${inv.invoiceNumber ?? 'محلي'} · ${inv.customerName}', style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text('الوزن: ${NumberFormat('#,##0.##').format(inv.total)} كغ'),
            trailing: Text(NumberFormat('#,##0.##').format(inv.pricedTotal ?? 0), style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.copper)),
          ),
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
        color: active ? MastoColors.navy : Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 17, color: active ? Colors.white : MastoColors.copper),
                const SizedBox(width: 6),
                Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: active ? Colors.white : null)),
                if (count > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(color: MastoColors.danger, borderRadius: BorderRadius.circular(12)),
                    child: Text('$count', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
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
