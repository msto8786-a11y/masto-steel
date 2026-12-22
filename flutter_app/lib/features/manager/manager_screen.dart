import 'package:drift/drift.dart' show BooleanExpressionOperators, OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/sync/connectivity_service.dart';
import '../../core/theme/masto_theme.dart';
import '../../data/local/app_database.dart';
import '../../data/sync/sync_engine.dart';

/// واجهة المدير (Offline-First):
/// - الشريط السفلي: الرئيسية | المخزون | تسعير الفواتير | تسعير البضاعة (بدون المرتجعات).
/// - القسم العلوي يضم المرتجعات وباقي الأدوات بدون تكرار مع الشريط السفلي.
/// - التسعير يُحفظ محلياً ويُدرج في SyncQueue (price_invoice / price_import_purchase).
class ManagerScreen extends StatefulWidget {
  const ManagerScreen({
    super.key,
    required this.db,
    required this.syncEngine,
    required this.syncState,
    required this.pendingSyncCount,
    required this.onOpenReturns,
  });

  final AppDatabase db;
  final SyncEngine syncEngine;
  final NetworkSyncState syncState;
  final int pendingSyncCount;
  final VoidCallback onOpenReturns;

  @override
  State<ManagerScreen> createState() => _ManagerScreenState();
}

class _ManagerScreenState extends State<ManagerScreen> {
  int _navIndex = 0; // 0 home | 1 inventory | 2 invoice pricing | 3 purchase pricing
  String _query = '';

  Future<void> _priceInvoiceDialog(Invoice inv) async {
    final items = await (widget.db.select(widget.db.invoiceItems)..where((t) => t.invoiceId.equals(inv.id))).get();
    final controllers = {for (final it in items) it.id: TextEditingController(text: it.unitPrice?.toString() ?? '')};
    final reasonCtrl = TextEditingController();
    if (!mounted) return;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(left: 16, right: 16, top: 18, bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('تسعير فاتورة ${inv.invoiceNumber ?? ''} — ${inv.customerName}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              for (final it in items) ...[
                TextField(
                  controller: controllers[it.id],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: '${it.material} (${NumberFormat('#,##0.##').format(it.weight ?? 0)} كغ) — سعر الطن'),
                ),
                const SizedBox(height: 10),
              ],
              if (inv.priced)
                TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'سبب تعديل السعر *')),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(Icons.check),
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

    return Scaffold(
      appBar: AppBar(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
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
      body: switch (_navIndex) {
        1 => _buildInventory(),
        2 => _buildInvoicePricing(),
        3 => _buildPurchasePricing(),
        _ => _buildHome(),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _navIndex,
        onDestinationSelected: (i) => setState(() => _navIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.inventory_2_outlined), selectedIcon: Icon(Icons.inventory_2), label: 'المخزون'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'تسعير الفواتير'),
          NavigationDestination(icon: Icon(Icons.price_check_outlined), selectedIcon: Icon(Icons.price_check), label: 'تسعير البضاعة'),
        ],
      ),
    );
  }

  Widget _buildHome() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.undo_rounded, color: MastoColors.returnAmber),
            title: const Text('المرتجعات', style: TextStyle(fontWeight: FontWeight.w800)),
            subtitle: const Text('متابعة جميع حركات المرتجع'),
            trailing: const Icon(Icons.chevron_left),
            onTap: widget.onOpenReturns,
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('العمل بدون إنترنت مفعّل', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text('كل عمليات التسعير والمراجعة تُحفظ محلياً في SQLite وتُزامن تلقائياً مع السيرفر (${widget.pendingSyncCount} معلّقة).'),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInventory() {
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
        if (entries.isEmpty) return const Center(child: Text('لا يوجد مخزون محلي بعد'));
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: entries.length,
          itemBuilder: (_, i) => Card(
            child: ListTile(
              title: Text(entries[i].key, style: const TextStyle(fontWeight: FontWeight.w700)),
              trailing: Text('${NumberFormat('#,##0.##').format(entries[i].value)} كغ', style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.copper)),
            ),
          ),
        );
      },
    );
  }

  Widget _buildInvoicePricing() {
    return StreamBuilder<List<Invoice>>(
      stream: (widget.db.select(widget.db.invoices)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch(),
      builder: (_, snap) {
        final list = snap.data ?? [];
        if (list.isEmpty) return const Center(child: Text('لا توجد فواتير للتسعير'));
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: list.length,
          itemBuilder: (_, i) {
            final inv = list[i];
            return Card(
              child: ListTile(
                title: Text('${inv.invoiceNumber ?? 'محلي'} · ${inv.customerName}', style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text('الوزن: ${NumberFormat('#,##0.##').format(inv.total)} كغ · ${inv.priced ? 'مسعّرة (${NumberFormat('#,##0.##').format(inv.pricedTotal ?? 0)})' : 'بانتظار التسعير'}'),
                trailing: ElevatedButton(
                  style: ElevatedButton.styleFrom(minimumSize: const Size(86, 38)),
                  onPressed: () => _priceInvoiceDialog(inv),
                  child: Text(inv.priced ? 'تعديل' : 'تسعير'),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPurchasePricing() {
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
              if (list.isEmpty) return const Center(child: Text('لا توجد واردات لتسعيرها'));
              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final m = list[i];
                  return Card(
                    child: ListTile(
                      title: Text('${m.material} · ${NumberFormat('#,##0.##').format(m.weight)} كغ', style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text('${m.partyName ?? '—'} · ${m.driverName ?? '—'} / ${m.vehicleNumber ?? '—'}'),
                      trailing: ElevatedButton(
                        style: ElevatedButton.styleFrom(minimumSize: const Size(86, 38)),
                        onPressed: () => _pricePurchaseDialog(m),
                        child: const Text('تسعير'),
                      ),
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
