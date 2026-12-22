import 'package:drift/drift.dart' show BooleanExpressionOperators, OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/sync/connectivity_service.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_shell.dart';
import '../../core/widgets/movement_details_sheet.dart';
import '../../data/local/app_database.dart' hide Material;
import '../../data/sync/sync_engine.dart';

/// واجهة المدير المطابقة للموقع (Offline-First):
/// - الشريط السفلي: الرئيسية | المخزون | تسعير الفواتير | تسعير البضاعة (بدون المرتجعات).
/// - القسم العلوي يضم المرتجعات بدون تكرار مع الشريط السفلي.
class ManagerScreen extends StatefulWidget {
  const ManagerScreen({
    super.key,
    required this.db,
    required this.syncEngine,
    required this.syncState,
    required this.pendingSyncCount,
    required this.onOpenReturns,
    this.onToggleTheme,
    this.onLogout,
  });

  final AppDatabase db;
  final SyncEngine syncEngine;
  final NetworkSyncState syncState;
  final int pendingSyncCount;
  final VoidCallback onOpenReturns;
  final VoidCallback? onToggleTheme;
  final VoidCallback? onLogout;

  @override
  State<ManagerScreen> createState() => _ManagerScreenState();
}

class _ManagerScreenState extends State<ManagerScreen> {
  int _navIndex = 0; // 0 home | 1 inventory | 2 invoice pricing | 3 purchase pricing
  String _query = '';
  final _askCtrl = TextEditingController();
  final List<({String q, String a})> _chatHistory = [];

  @override
  void dispose() {
    _askCtrl.dispose();
    super.dispose();
  }

  void _answerLocalQuestion(List<Movement> moves, List<Invoice> invoices) {
    final q = _askCtrl.text.trim();
    if (q.isEmpty) return;
    final fmt = NumberFormat('#,##0.##');
    final lower = q.toLowerCase();

    String answer;
    if (lower.contains('هالك') || lower.contains('سكراب')) {
      final scrap = moves.where((m) => m.stockClass == 'scrap').fold<double>(0, (s, m) => s + m.weight);
      answer = 'إجمالي الهالك المسجّل محلياً هو ${fmt.format(scrap)} كغ (معزول عن رصيد المواد).';
    } else if (lower.contains('فاتور') || lower.contains('تسعير')) {
      final unpriced = invoices.where((i) => !i.priced).length;
      final pricedTotal = invoices.where((i) => i.priced).fold<double>(0, (s, i) => s + (i.pricedTotal ?? 0));
      answer = 'لديك $unpriced فاتورة بانتظار التسعير، وإجمالي الفواتير المسعّرة ${fmt.format(pricedTotal)}.';
    } else if (lower.contains('مرتجع')) {
      final ret = moves.where((m) => (m.returnOf ?? '').isNotEmpty).toList();
      final retW = ret.fold<double>(0, (s, m) => s + m.weight);
      answer = 'عدد حركات المرتجع ${ret.length} بإجمالي وزن ${fmt.format(retW)} كغ.';
    } else {
      final byMat = <String, double>{};
      for (final m in moves) {
        if (m.stockClass == 'scrap') continue;
        byMat[m.material] = (byMat[m.material] ?? 0) + (m.kind == 'import' ? m.weight : -m.weight);
      }
      final matched = byMat.entries.where((e) => e.value > 0 && lower.contains(e.key.toLowerCase())).toList();
      if (matched.isNotEmpty) {
        answer = matched.map((e) => '${e.key}: ${fmt.format(e.value)} كغ').join('\n');
      } else {
        final top = (byMat.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value))).take(5);
        final total = byMat.values.where((v) => v > 0).fold<double>(0, (s, v) => s + v);
        answer = 'الرصيد الكلي: ${fmt.format(total)} كغ.\nأعلى الأصناف:\n${top.map((e) => '• ${e.key}: ${fmt.format(e.value)} كغ').join('\n')}';
      }
    }

    setState(() {
      _chatHistory.insert(0, (q: q, a: answer));
      _askCtrl.clear();
    });
  }

  Future<void> _priceInvoiceDialog(Invoice inv) async {
    final items = await (widget.db.select(widget.db.invoiceItems)..where((t) => t.invoiceId.equals(inv.id))).get();
    final allPricedItems = await (widget.db.select(widget.db.invoiceItems)..where((t) => t.unitPrice.isNotNull())).get();
    final lastPriceByMaterial = <String, double>{};
    for (final it in allPricedItems) {
      if (it.unitPrice != null && it.unitPrice! > 0) {
        lastPriceByMaterial[it.material] = it.unitPrice!;
      }
    }
    final controllers = {for (final it in items) it.id: TextEditingController(text: it.unitPrice?.toString() ?? '')};
    final reasonCtrl = TextEditingController();
    if (!mounted) return;

    final ok = await showModalBottomSheet<bool>(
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
              Text('تسعير فاتورة ${inv.invoiceNumber ?? ''} — ${inv.customerName}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              for (final it in items) ...[
                TextField(
                  controller: controllers[it.id],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: '${it.material} (${NumberFormat('#,##0.##').format(it.weight ?? 0)} كغ) — سعر الطن'),
                ),
                if (lastPriceByMaterial[it.material] != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: ActionChip(
                      label: Text('آخر سعر: ${NumberFormat('#,##0.##').format(lastPriceByMaterial[it.material])}'),
                      onPressed: () => controllers[it.id]!.text = lastPriceByMaterial[it.material]!.toString(),
                    ),
                  ),
                const SizedBox(height: 10),
              ],
              if (inv.priced)
                TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'سبب تعديل السعر *')),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(Icons.check_rounded),
                label: const Text('اعتماد التسعير وإرساله للمحاسب'),
              ),
            ],
          ),
        ),
      ),
    );

    if (ok == true) {
      double total = 0;
      final pricesPayload = <Map<String, dynamic>>[];
      for (final it in items) {
        final p = double.tryParse(controllers[it.id]!.text.trim()) ?? 0;
        final lineTotal = ((it.weight ?? 0) / 1000.0) * p;
        total += lineTotal;
        pricesPayload.add({'item_id': it.id, 'unit_price': p});
        await (widget.db.update(widget.db.invoiceItems)..where((t) => t.id.equals(it.id))).write(
          InvoiceItemsCompanion(unitPrice: Value(p), lineTotal: Value(lineTotal)),
        );
      }
      await (widget.db.update(widget.db.invoices)..where((t) => t.id.equals(inv.id))).write(
        InvoicesCompanion(priced: const Value(true), pricedTotal: Value(total), verified: const Value(false)),
      );
      await widget.syncEngine.enqueue(
        entityType: 'price_invoice',
        operation: 'rpc',
        rpcName: 'price_invoice',
        payload: {
          'p_invoice_id': inv.id,
          'p_prices': pricesPayload,
          'p_reason': inv.priced ? reasonCtrl.text.trim() : null,
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ التسعير محلياً وسيُزامن تلقائياً'), backgroundColor: MastoColors.success));
      }
    }
    for (final c in controllers.values) {
      c.dispose();
    }
    reasonCtrl.dispose();
  }

  Future<void> _pricePurchaseDialog(Movement m) async {
    final priceCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تسعير شراء ${m.qrCode ?? m.material}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${m.material} · ${NumberFormat('#,##0.##').format(m.weight)} كغ'),
            const SizedBox(height: 10),
            TextField(
              controller: priceCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'سعر شراء الطن *'),
            ),
            const SizedBox(height: 10),
            TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'ملاحظات (اختياري)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ السعر')),
        ],
      ),
    );
    if (ok == true) {
      final p = double.tryParse(priceCtrl.text.trim()) ?? -1;
      if (p >= 0) {
        await widget.syncEngine.enqueue(
          entityType: 'price_purchase',
          operation: 'rpc',
          rpcName: 'price_import_purchase',
          payload: {'p_movement_id': m.id, 'p_unit_price': p, 'p_notes': notesCtrl.text.trim(), 'p_reason': null},
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ سعر الشراء وإدراجه للمزامنة'), backgroundColor: MastoColors.success));
        }
      }
    }
    priceCtrl.dispose();
    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_navIndex) {
      1 => 'المخزون',
      2 => 'تسعير الفواتير',
      3 => 'تسعير البضاعة',
      _ => 'مدير الفرع',
    };

    return MastoAppShell(
      title: title,
      subtitle: 'مسطو ستيل — إدارة الفرع',
      syncState: widget.syncState,
      pendingCount: widget.pendingSyncCount,
      onSyncTap: () => widget.syncEngine.syncNow(),
      onToggleTheme: widget.onToggleTheme,
      onLogout: widget.onLogout,
      bottomNavItems: [
        MastoNavItem(label: 'الرئيسية', icon: Icons.home_outlined, activeIcon: Icons.home_rounded, active: _navIndex == 0, onTap: () => setState(() => _navIndex = 0)),
        MastoNavItem(label: 'المخزون', icon: Icons.inventory_2_outlined, activeIcon: Icons.inventory_2_rounded, active: _navIndex == 1, onTap: () => setState(() => _navIndex = 1)),
        MastoNavItem(label: 'تسعير الفواتير', icon: Icons.receipt_long_outlined, activeIcon: Icons.receipt_long_rounded, active: _navIndex == 2, onTap: () => setState(() => _navIndex = 2)),
        MastoNavItem(label: 'تسعير البضاعة', icon: Icons.price_check_outlined, activeIcon: Icons.price_check_rounded, active: _navIndex == 3, onTap: () => setState(() => _navIndex = 3)),
      ],
      body: switch (_navIndex) {
        1 => _buildInventory(),
        2 => _buildInvoicePricing(),
        3 => _buildPurchasePricing(),
        _ => _buildHome(),
      },
    );
  }

  Widget _buildHome() {
    final fmt = NumberFormat('#,##0.##');
    return StreamBuilder<List<Movement>>(
      stream: widget.db.select(widget.db.movements).watch(),
      builder: (_, mSnap) => StreamBuilder<List<Invoice>>(
        stream: widget.db.select(widget.db.invoices).watch(),
        builder: (_, iSnap) {
          final moves = mSnap.data ?? [];
          final invoices = iSnap.data ?? [];
          final unpricedInv = invoices.where((i) => !i.priced).length;
          final totalStock = moves
              .where((m) => m.stockClass != 'scrap')
              .fold<double>(0, (s, m) => s + (m.kind == 'import' ? m.weight : -m.weight));
          final totalScrap = moves
              .where((m) => m.stockClass == 'scrap')
              .fold<double>(0, (s, m) => s + m.weight);

          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Row(
                children: [
                  Expanded(
                    child: MastoPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('الرصيد الحالي', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                          const SizedBox(height: 4),
                          Text('${fmt.format(totalStock)} كغ', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: MastoColors.primary)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: MastoPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('فواتير بانتظار التسعير', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                          const SizedBox(height: 4),
                          Text('$unpricedInv', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: MastoColors.accent)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              MastoPanel(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('إجمالي الهالك المسجّل (معزول عن الرصيد)', style: TextStyle(fontSize: 12, color: context.mastoMutedFg)),
                    Text('${fmt.format(totalScrap)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.danger)),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // شريط علوي مطابق للموقع: المرتجعات فوق (وليست في الشريط السفلي)
              MastoPanel(
                onTap: widget.onOpenReturns,
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: MastoColors.returnAmber.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.undo_rounded, color: MastoColors.returnAmber),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('المرتجعات', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                          Text('متابعة جميع حركات المرتجع', style: TextStyle(fontSize: 12, color: context.mastoMutedFg)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_left_rounded),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              MastoPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.auto_awesome_rounded, color: MastoColors.primary, size: 18),
                        SizedBox(width: 6),
                        Text('مساعد المدير الذكي (فوري وأوفلاين)', style: TextStyle(fontWeight: FontWeight.w800)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _askCtrl,
                            decoration: const InputDecoration(hintText: 'اسأل عن المخزون، الهالك، الفواتير، المرتجعات...'),
                            onSubmitted: (_) => _answerLocalQuestion(moves, invoices),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton.filled(
                          style: IconButton.styleFrom(backgroundColor: MastoColors.primary, foregroundColor: const Color(0xFF14161A)),
                          onPressed: () => _answerLocalQuestion(moves, invoices),
                          icon: const Icon(Icons.send_rounded, size: 18),
                        ),
                      ],
                    ),
                    if (_chatHistory.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      for (final item in _chatHistory.take(4)) ...[
                        Text('س: ${item.q}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: MastoColors.primary)),
                        Text(item.a, style: TextStyle(fontSize: 12, color: context.mastoFg)),
                        const SizedBox(height: 6),
                      ],
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              MastoPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('حالة المزامنة المحلية', style: TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text(
                      'كل عمليات التسعير والمراجعة تُحفظ محلياً في SQLite وتُزامن تلقائياً مع السيرفر (${widget.pendingSyncCount} معلّقة).',
                      style: TextStyle(color: context.mastoMutedFg, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildInventory() {
    final fmt = NumberFormat('#,##0.##');
    return StreamBuilder<List<Movement>>(
      stream: widget.db.select(widget.db.movements).watch(),
      builder: (_, snap) {
        final map = <String, double>{};
        for (final m in snap.data ?? []) {
          if (m.stockClass == 'scrap') continue;
          final key = '${m.material} · ${m.materialSpec ?? '—'}';
          map[key] = (map[key] ?? 0) + (m.kind == 'import' ? m.weight : -m.weight);
        }
        final entries = map.entries.where((e) => e.value > 0.001).toList();
        if (entries.isEmpty) return Center(child: Text('لا يوجد مخزون محلي بعد', style: TextStyle(color: context.mastoMutedFg)));
        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: entries.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, i) => MastoPanel(
            child: Row(
              children: [
                Expanded(child: Text(entries[i].key, style: const TextStyle(fontWeight: FontWeight.w700))),
                Text('${fmt.format(entries[i].value)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInvoicePricing() {
    final fmt = NumberFormat('#,##0.##');
    return StreamBuilder<List<Invoice>>(
      stream: (widget.db.select(widget.db.invoices)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
      builder: (_, snap) {
        final list = snap.data ?? [];
        if (list.isEmpty) return Center(child: Text('لا توجد فواتير للتسعير', style: TextStyle(color: context.mastoMutedFg)));
        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: list.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, i) {
            final inv = list[i];
            return MastoPanel(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${inv.invoiceNumber ?? 'محلي'} · ${inv.customerName}', style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text(
                          'الوزن: ${fmt.format(inv.total)} كغ · ${inv.priced ? 'مسعّرة (${fmt.format(inv.pricedTotal ?? 0)})' : 'بانتظار التسعير'}',
                          style: TextStyle(fontSize: 11, color: context.mastoMutedFg),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 86,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(minimumSize: const Size(86, 38), padding: EdgeInsets.zero),
                      onPressed: () => _priceInvoiceDialog(inv),
                      child: Text(inv.priced ? 'تعديل' : 'تسعير', style: const TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPurchasePricing() {
    final fmt = NumberFormat('#,##0.##');
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: const InputDecoration(hintText: 'بحث بالمادة، المورّد أو المركبة...', prefixIcon: Icon(Icons.search)),
          ),
        ),
        Expanded(
          child: StreamBuilder<List<Movement>>(
            stream: (widget.db.select(widget.db.movements)
                  ..where((t) => t.kind.equals('import') & t.returnOf.isNull() & t.transferId.isNull())
                  ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
                .watch(),
            builder: (_, snap) {
              final q = _query.trim().toLowerCase();
              final list = (snap.data ?? []).where((m) {
                if (q.isEmpty) return true;
                return [m.material, m.partyName, m.driverName, m.vehicleNumber, m.qrCode]
                    .whereType<String>()
                    .any((v) => v.toLowerCase().contains(q));
              }).toList();
              if (list.isEmpty) return Center(child: Text('لا توجد واردات لتسعيرها', style: TextStyle(color: context.mastoMutedFg)));
              return ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final m = list[i];
                  return MastoPanel(
                    onTap: () => MastoMovementDetailsSheet.show(context, m),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${m.material} · ${fmt.format(m.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w800)),
                              Text('${m.partyName ?? '—'} · ${m.driverName ?? '—'} / ${m.vehicleNumber ?? '—'}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 86,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(minimumSize: const Size(86, 38), padding: EdgeInsets.zero),
                            onPressed: () => _pricePurchaseDialog(m),
                            child: const Text('تسعير', style: TextStyle(fontSize: 12)),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
