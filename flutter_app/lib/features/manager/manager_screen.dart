import 'package:drift/drift.dart' show BooleanExpressionOperators, OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/catalog/steel_catalog.dart';
import '../../core/export/excel_exporter.dart';
import '../../core/sync/connectivity_service.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/date_range_filter.dart';
import '../../core/widgets/masto_shell.dart';
import '../../core/widgets/movement_details_sheet.dart';
import '../../data/local/app_database.dart' hide Material;
import '../../data/sync/sync_engine.dart';

/// واجهة المدير المطابقة 100% للموقع (`src/routes/_authenticated/manager.tsx`):
/// - الشريط السفلي: الرئيسية | المخزون | تسعير الفواتير | تسعير البضاعة (بدون المرتجعات).
/// - القسم العلوي في الرئيسية يضم جميع التبويبات بدون تكرار مع الشريط السفلي:
///   المساعد الذكي | الفواتير | سجل الدرفلة | سجل الهالك | التقرير اليومي | سجل الوارد والصادر | المرتجعات | تفريد أمانات.
/// - الضغط على أي بطاقة يعرض تفاصيلها الكاملة.
class ManagerScreen extends StatefulWidget {
  const ManagerScreen({
    super.key,
    required this.db,
    required this.syncEngine,
    required this.syncState,
    required this.pendingSyncCount,
    required this.onOpenReturns,
    required this.onOpenLedger,
    this.onToggleTheme,
    this.onLogout,
  });

  final AppDatabase db;
  final SyncEngine syncEngine;
  final NetworkSyncState syncState;
  final int pendingSyncCount;
  final VoidCallback onOpenReturns;
  final VoidCallback onOpenLedger;
  final VoidCallback? onToggleTheme;
  final VoidCallback? onLogout;

  @override
  State<ManagerScreen> createState() => _ManagerScreenState();
}

class _ManagerScreenState extends State<ManagerScreen> {
  int _navIndex = 0; // 0 home | 1 inventory | 2 invoice pricing | 3 purchase pricing
  String _homeTab = 'assistant'; // assistant | invoices | rolling | scrap | daily | coils
  String _query = '';
  String _invCategory = 'all';
  MastoDateRange _invDateRange = const MastoDateRange();
  DateTime _reportDay = DateTime.now();
  final _askCtrl = TextEditingController();
  final List<({String q, String a})> _chatHistory = [];

  static const _suggestions = [
    'شو عندي ألواح؟',
    'كم رصيد الرول الكلي؟',
    'إجمالي الهالك',
    'كم فاتورة بانتظار التسعير؟',
  ];

  @override
  void dispose() {
    _askCtrl.dispose();
    super.dispose();
  }

  void _answerLocalQuestion(String text, List<Movement> moves, List<Invoice> invoices) {
    final q = text.trim();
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
      final byCat = <String, double>{};
      for (final m in moves) {
        if (m.stockClass == 'scrap') continue;
        final cat = SteelCatalog.inventoryCategory(m.material, m.stockClass);
        byCat[cat] = (byCat[cat] ?? 0) + (m.kind == 'import' ? m.weight : -m.weight);
      }
      final matched = byCat.entries.where((e) => e.value > 0 && lower.contains(e.key.split(' ').first)).toList();
      if (matched.isNotEmpty) {
        answer = matched.map((e) => '${e.key}: ${fmt.format(e.value)} كغ (${fmt.format(e.value / 1000)} طن)').join('\n');
      } else {
        final top = (byCat.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value))).take(6);
        final total = byCat.values.where((v) => v > 0).fold<double>(0, (s, v) => s + v);
        answer = 'الرصيد الكلي: ${fmt.format(total)} كغ (${fmt.format(total / 1000)} طن).\nالأصناف:\n${top.map((e) => '• ${e.key}: ${fmt.format(e.value)} كغ').join('\n')}';
      }
    }

    setState(() {
      _chatHistory.insert(0, (q: q, a: answer));
      _askCtrl.clear();
    });
  }

  Future<void> _showInvoiceDetails(Invoice inv) async {
    final items = await (widget.db.select(widget.db.invoiceItems)..where((t) => t.invoiceId.equals(inv.id))).get();
    final fmt = NumberFormat('#,##0.##');
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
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
              Text('الوزن: ${fmt.format(inv.total)} كغ · ${inv.priced ? 'مسعّرة (${fmt.format(inv.pricedTotal ?? 0)})' : 'بانتظار التسعير'}'),
              Text('السائق: ${inv.driverName ?? '—'} · المركبة: ${inv.vehicleNumber ?? '—'}'),
              Text('التاريخ: ${DateFormat('dd/MM/yyyy HH:mm').format(inv.createdAt.toLocal())}'),
              const Divider(height: 18),
              if (items.isEmpty)
                Text('لا توجد بنود محفوظة محلياً', style: TextStyle(color: context.mastoMutedFg))
              else
                for (final it in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('• ${it.material} (${it.materialSpec ?? '—'}): ${fmt.format(it.weight ?? 0)} كغ${it.unitPrice != null ? ' × ${fmt.format(it.unitPrice)}' : ''}'),
                  ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  _priceInvoiceDialog(inv);
                },
                icon: const Icon(Icons.price_check_rounded),
                label: Text(inv.priced ? 'تعديل التسعير' : 'تسعير الفاتورة الآن'),
              ),
            ],
          ),
        ),
      ),
    );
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

  void _openStockHistory(String key, List<Movement> filteredMovements) {
    final fmt = NumberFormat('#,##0.##');
    final related = filteredMovements
        .where((m) => m.stockClass != 'scrap' && '${m.material} · ${m.materialSpec ?? '—'}' == key)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.mastoCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(key, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary)),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 340),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: related.length,
                  separatorBuilder: (_, __) => Divider(height: 1, color: context.mastoBorder),
                  itemBuilder: (_, i) {
                    final m = related[i];
                    final isImp = m.kind == 'import';
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      onTap: () {
                        Navigator.pop(ctx);
                        MastoMovementDetailsSheet.show(context, m);
                      },
                      title: Text('${isImp ? 'وارد' : 'صادر'} · ${m.partyName ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(DateFormat('dd/MM/yyyy HH:mm').format(m.createdAt.toLocal()), style: const TextStyle(fontSize: 11)),
                      trailing: Text('${isImp ? '+' : '-'}${fmt.format(m.weight)} كغ', style: TextStyle(fontWeight: FontWeight.w900, color: isImp ? MastoColors.success : MastoColors.accent)),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
      subtitle: 'المخزون والفواتير والتقارير والمساعد الذكي',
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
    return StreamBuilder<List<Movement>>(
      stream: widget.db.select(widget.db.movements).watch(),
      builder: (_, mSnap) => StreamBuilder<List<Invoice>>(
        stream: (widget.db.select(widget.db.invoices)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
        builder: (_, iSnap) => StreamBuilder<List<CustomerCoilOrder>>(
          stream: (widget.db.select(widget.db.customerCoilOrders)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
          builder: (_, cSnap) {
            final moves = mSnap.data ?? [];
            final invoices = iSnap.data ?? [];
            final coils = cSnap.data ?? [];

            final topTabs = [
              ('assistant', 'المساعد الذكي', Icons.auto_awesome_rounded, () => setState(() => _homeTab = 'assistant')),
              ('invoices', 'الفواتير', Icons.receipt_long_outlined, () => setState(() => _homeTab = 'invoices')),
              ('rolling', 'سجل الدرفلة', Icons.layers_outlined, () => setState(() => _homeTab = 'rolling')),
              ('scrap', 'سجل الهالك', Icons.delete_sweep_outlined, () => setState(() => _homeTab = 'scrap')),
              ('daily', 'التقرير اليومي', Icons.today_rounded, () => setState(() => _homeTab = 'daily')),
              ('ledger', 'الوارد والصادر', Icons.table_chart_outlined, widget.onOpenLedger),
              ('returns', 'المرتجعات', Icons.undo_rounded, widget.onOpenReturns),
              ('coils', 'تفريد أمانات', Icons.inventory_outlined, () => setState(() => _homeTab = 'coils')),
            ];

            return Column(
              children: [
                // الشبكة العلوية المطابقة 100% للموقع (بدون تكرار المخزون والتسعير الموجودين بالشريط السفلي)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      mainAxisSpacing: 6,
                      crossAxisSpacing: 6,
                      childAspectRatio: 1.45,
                    ),
                    itemCount: topTabs.length,
                    itemBuilder: (_, i) {
                      final (key, label, icon, onTap) = topTabs[i];
                      final active = _homeTab == key;
                      return Material(
                        color: active ? MastoColors.primary : context.mastoCard,
                        borderRadius: BorderRadius.circular(10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(color: active ? MastoColors.primary : context.mastoBorder),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: onTap,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(icon, size: 17, color: active ? const Color(0xFF14161A) : MastoColors.primary),
                              const SizedBox(height: 2),
                              Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: active ? const Color(0xFF14161A) : context.mastoFg,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Expanded(
                  child: switch (_homeTab) {
                    'invoices' => _buildManagerInvoices(invoices),
                    'rolling' => _buildManagerRolling(moves),
                    'scrap' => _buildManagerScrap(moves),
                    'daily' => _buildManagerDailyReport(moves),
                    'coils' => _buildManagerCoils(coils),
                    _ => _buildAssistant(moves, invoices),
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildAssistant(List<Movement> moves, List<Invoice> invoices) {
    final fmt = NumberFormat('#,##0.##');
    final unpricedInv = invoices.where((i) => !i.priced).length;
    final totalStock = moves.where((m) => m.stockClass != 'scrap').fold<double>(0, (s, m) => s + (m.kind == 'import' ? m.weight : -m.weight));
    final totalScrap = moves.where((m) => m.stockClass == 'scrap').fold<double>(0, (s, m) => s + m.weight);

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
      children: [
        Row(
          children: [
            Expanded(
              child: MastoPanel(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الرصيد الحالي', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                    Text('${fmt.format(totalStock)} كغ', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MastoPanel(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('بانتظار التسعير', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                    Text('$unpricedInv فاتورة', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.accent)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MastoPanel(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الهالك', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                    Text('${fmt.format(totalScrap)} كغ', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.danger)),
                  ],
                ),
              ),
            ),
          ],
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
                  Text('المساعد الذكي للمدير (فوري وأوفلاين)', style: TextStyle(fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: _suggestions
                    .map((s) => ActionChip(label: Text(s, style: const TextStyle(fontSize: 11)), onPressed: () => _answerLocalQuestion(s, moves, invoices)))
                    .toList(),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _askCtrl,
                      decoration: const InputDecoration(hintText: 'اكتب سؤالك عن المخزون أو الفواتير...'),
                      onSubmitted: (v) => _answerLocalQuestion(v, moves, invoices),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: MastoColors.primary, foregroundColor: const Color(0xFF14161A)),
                    onPressed: () => _answerLocalQuestion(_askCtrl.text, moves, invoices),
                    icon: const Icon(Icons.send_rounded, size: 18),
                  ),
                ],
              ),
              if (_chatHistory.isNotEmpty) ...[
                const SizedBox(height: 12),
                for (final item in _chatHistory.take(6)) ...[
                  Text('س: ${item.q}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: MastoColors.primary)),
                  const SizedBox(height: 2),
                  Text(item.a, style: TextStyle(fontSize: 12, color: context.mastoFg)),
                  const Divider(height: 14),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildManagerInvoices(List<Invoice> invoices) {
    final fmt = NumberFormat('#,##0.##');
    if (invoices.isEmpty) return Center(child: Text('لا توجد فواتير', style: TextStyle(color: context.mastoMutedFg)));
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
      itemCount: invoices.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final inv = invoices[i];
        return MastoPanel(
          onTap: () => _showInvoiceDetails(inv),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${inv.invoiceNumber ?? 'محلي'} · ${inv.customerName}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('${fmt.format(inv.total)} كغ · ${inv.priced ? 'مسعّرة (${fmt.format(inv.pricedTotal ?? 0)})' : 'غير مسعّرة'}', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                  ],
                ),
              ),
              Icon(Icons.chevron_left_rounded, color: context.mastoMutedFg),
            ],
          ),
        );
      },
    );
  }

  Widget _buildManagerRolling(List<Movement> moves) {
    final fmt = NumberFormat('#,##0.##');
    final rows = moves.where((m) => m.stockClass == 'sheet' || m.stockClass == 'rolled_sheet').toList();
    if (rows.isEmpty) return Center(child: Text('لا توجد عمليات درفلة مسجلة', style: TextStyle(color: context.mastoMutedFg)));
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
      itemCount: rows.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final m = rows[i];
        return MastoPanel(
          onTap: () => MastoMovementDetailsSheet.show(context, m),
          child: Row(
            children: [
              const Icon(Icons.layers_outlined, color: MastoColors.primary),
              const SizedBox(width: 10),
              Expanded(child: Text('${m.material} · ${m.materialSpec ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w700))),
              Text('${fmt.format(m.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildManagerScrap(List<Movement> moves) {
    final fmt = NumberFormat('#,##0.##');
    final rows = moves.where((m) => m.stockClass == 'scrap').toList();
    final total = rows.fold<double>(0, (s, m) => s + m.weight);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: MastoPanel(
            borderColor: MastoColors.danger.withValues(alpha: 0.4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('إجمالي الهالك', style: TextStyle(fontWeight: FontWeight.w800)),
                Text('${fmt.format(total)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.danger)),
              ],
            ),
          ),
        ),
        Expanded(
          child: rows.isEmpty
              ? Center(child: Text('لا يوجد هالك مسجّل', style: TextStyle(color: context.mastoMutedFg)))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final m = rows[i];
                    return MastoPanel(
                      onTap: () => MastoMovementDetailsSheet.show(context, m),
                      child: Row(
                        children: [
                          Expanded(child: Text('${m.material} · ${DateFormat('dd/MM/yyyy').format(m.createdAt.toLocal())}', style: const TextStyle(fontWeight: FontWeight.w700))),
                          Text('${fmt.format(m.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.danger)),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildManagerDailyReport(List<Movement> moves) {
    final fmt = NumberFormat('#,##0.##');
    final start = DateTime(_reportDay.year, _reportDay.month, _reportDay.day);
    final end = DateTime(_reportDay.year, _reportDay.month, _reportDay.day, 23, 59, 59, 999);
    final dayMoves = moves.where((m) {
      final d = m.createdAt.toLocal();
      return !d.isBefore(start) && !d.isAfter(end);
    }).toList();
    final impW = dayMoves.where((m) => m.kind == 'import' && m.stockClass != 'scrap').fold<double>(0, (s, m) => s + m.weight);
    final expW = dayMoves.where((m) => m.kind == 'export').fold<double>(0, (s, m) => s + m.weight);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _reportDay,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) setState(() => _reportDay = picked);
                  },
                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: Text('يوم التقرير: ${DateFormat('dd/MM/yyyy').format(_reportDay)}'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'تصدير Excel',
                onPressed: dayMoves.isEmpty
                    ? null
                    : () => MastoExcelExporter.exportAndShare(
                          fileName: 'daily_report_${DateFormat('yyyy-MM-dd').format(_reportDay)}.xlsx',
                          sheetName: 'التقرير اليومي',
                          headers: ['النوع', 'المادة', 'المواصفة', 'الوزن (كغ)', 'الطرف', 'الوقت'],
                          rows: dayMoves
                              .map((m) => [m.kind == 'import' ? 'وارد' : 'صادر', m.material, m.materialSpec ?? '', m.weight, m.partyName ?? '', DateFormat('HH:mm').format(m.createdAt.toLocal())])
                              .toList(),
                        ),
                icon: const Icon(Icons.download_rounded, color: MastoColors.primary),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: MastoPanel(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Text('حركات اليوم: ${dayMoves.length}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                Text('وارد: ${fmt.format(impW)} كغ', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: MastoColors.primary)),
                Text('صادر: ${fmt.format(expW)} كغ', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: MastoColors.accent)),
              ],
            ),
          ),
        ),
        Expanded(
          child: dayMoves.isEmpty
              ? Center(child: Text('لا توجد حركات في هذا اليوم', style: TextStyle(color: context.mastoMutedFg)))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  itemCount: dayMoves.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final m = dayMoves[i];
                    return MastoPanel(
                      onTap: () => MastoMovementDetailsSheet.show(context, m),
                      child: Row(
                        children: [
                          Expanded(child: Text('${m.kind == 'import' ? 'وارد' : 'صادر'} · ${m.material} (${m.partyName ?? '—'})', style: const TextStyle(fontWeight: FontWeight.w700))),
                          Text('${fmt.format(m.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w900)),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildManagerCoils(List<CustomerCoilOrder> coils) {
    final fmt = NumberFormat('#,##0.##');
    if (coils.isEmpty) return Center(child: Text('لا توجد أمانات تفريد', style: TextStyle(color: context.mastoMutedFg)));
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
      itemCount: coils.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final c = coils[i];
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
                      Text('تفريد أمانة — ${c.ownerName}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: MastoColors.primary)),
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
  }

  Widget _buildInventory() {
    final fmt = NumberFormat('#,##0.##');
    return StreamBuilder<List<Movement>>(
      stream: widget.db.select(widget.db.movements).watch(),
      builder: (_, snap) {
        final dateFiltered = (snap.data ?? []).where((m) => _invDateRange.contains(m.createdAt)).toList();
        final grouped = <String, Map<String, double>>{};
        for (final m in dateFiltered) {
          if (m.stockClass == 'scrap') continue;
          final cat = SteelCatalog.inventoryCategory(m.material, m.stockClass);
          final key = '${m.material} · ${m.materialSpec ?? '—'}';
          final bucket = grouped.putIfAbsent(cat, () => {});
          bucket[key] = (bucket[key] ?? 0) + (m.kind == 'import' ? m.weight : -m.weight);
        }
        final q = _query.trim().toLowerCase();
        final cleanGroups = <String, List<MapEntry<String, double>>>{};
        for (final entry in grouped.entries) {
          final pos = entry.value.entries
              .where((e) => e.value > 0.001 && (q.isEmpty || e.key.toLowerCase().contains(q) || entry.key.toLowerCase().contains(q)))
              .toList()
            ..sort((a, b) => b.value.compareTo(a.value));
          if (pos.isNotEmpty) cleanGroups[entry.key] = pos;
        }
        final visibleGroups = _invCategory == 'all'
            ? cleanGroups.entries.toList()
            : cleanGroups.entries.where((e) => e.key == _invCategory).toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(hintText: 'بحث بالمادة، التصنيف أو المواصفة...', prefixIcon: Icon(Icons.search)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: MastoDateRangeBar(range: _invDateRange, onChanged: (r) => setState(() => _invDateRange = r)),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(label: const Text('الكل'), selected: _invCategory == 'all', onSelected: (_) => setState(() => _invCategory = 'all')),
                  ),
                  for (final cat in cleanGroups.keys)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ChoiceChip(label: Text(cat), selected: _invCategory == cat, onSelected: (_) => setState(() => _invCategory = cat)),
                    ),
                ],
              ),
            ),
            Expanded(
              child: visibleGroups.isEmpty
                  ? Center(child: Text('لا يوجد مخزون مطابق', style: TextStyle(color: context.mastoMutedFg)))
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                      itemCount: visibleGroups.length,
                      itemBuilder: (_, gi) {
                        final g = visibleGroups[gi];
                        final catTotal = g.value.fold<double>(0, (s, e) => s + e.value);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                decoration: BoxDecoration(
                                  color: MastoColors.primary.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('${g.key} (${g.value.length})', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
                                    Text('${fmt.format(catTotal)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              for (final it in g.value)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: MastoPanel(
                                    onTap: () => _openStockHistory(it.key, dateFiltered),
                                    child: Row(
                                      children: [
                                        Expanded(child: Text(it.key, style: const TextStyle(fontWeight: FontWeight.w700))),
                                        Text('${fmt.format(it.value)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary)),
                                      ],
                                    ),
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
              onTap: () => _showInvoiceDetails(inv),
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
