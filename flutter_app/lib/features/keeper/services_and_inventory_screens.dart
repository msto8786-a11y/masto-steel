import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/export/excel_exporter.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_shell.dart';
import '../../core/widgets/movement_details_sheet.dart';
import '../../data/local/app_database.dart' hide Material;

/// قسم الخدمات لأمين المستودع (المرتجعات أصبحت داخل الخدمات كما طُلب).
class KeeperServicesScreen extends StatelessWidget {
  const KeeperServicesScreen({
    super.key,
    required this.onOpenReturns,
    required this.onOpenInvoices,
    required this.onOpenRolling,
    required this.onOpenQr,
  });

  final VoidCallback onOpenReturns;
  final VoidCallback onOpenInvoices;
  final VoidCallback onOpenRolling;
  final VoidCallback onOpenQr;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('المرتجعات', 'إرجاع صادر من عميل للمخزون', Icons.undo_rounded, onOpenReturns),
      ('سجل الفواتير', 'مراجعة وطباعة الفواتير الصادرة', Icons.receipt_long_outlined, onOpenInvoices),
      ('الدرفلة والهالك', 'تحويل الرول إلى ألواح وهالك', Icons.layers_outlined, onOpenRolling),
      ('إدارة QR', 'مسح، بحث وطباعة البطاقات', Icons.qr_code_2_rounded, onOpenQr),
    ];

    return MastoAppShell(
      title: 'الخدمات',
      subtitle: 'الدرفلة، الفوترة، QR، المرتجعات',
      body: GridView.builder(
        padding: const EdgeInsets.all(14),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.18,
        ),
        itemCount: items.length,
        itemBuilder: (_, i) {
          final (title, desc, icon, onTap) = items[i];
          return MastoPanel(
            onTap: onTap,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: MastoColors.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 24, color: MastoColors.primary),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// شاشة المخزون (Read-Local-First) — مجمّعة فورياً من SQLite المحلية مع بحث وتصدير Excel.
class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key, required this.db});
  final AppDatabase db;

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  String _query = '';

  void _openStockHistory(String key, List<Movement> all) {
    final fmt = NumberFormat('#,##0.##');
    final related = all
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
              const SizedBox(height: 4),
              Text('${related.length} حركة مسجّلة — اضغط على أي حركة لعرض تفاصيلها', style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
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
                      leading: Icon(isImp ? Icons.south_rounded : Icons.north_rounded, color: isImp ? MastoColors.primary : MastoColors.accent),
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
    final fmt = NumberFormat('#,##0.##');
    return StreamBuilder<List<Movement>>(
      stream: widget.db.select(widget.db.movements).watch(),
      builder: (_, snap) {
        final allMovements = snap.data ?? [];
        final map = <String, double>{};
        for (final m in allMovements) {
          if (m.stockClass == 'scrap') continue;
          final key = '${m.material} · ${m.materialSpec ?? '—'}';
          map[key] = (map[key] ?? 0) + (m.kind == 'import' ? m.weight : -m.weight);
        }
        final q = _query.trim().toLowerCase();
        final list = map.entries
            .where((e) => e.value > 0.001 && (q.isEmpty || e.key.toLowerCase().contains(q)))
            .toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        final totalKg = list.fold<double>(0, (s, e) => s + e.value);

        return MastoAppShell(
          title: 'المخزون',
          subtitle: 'الإجمالي: ${fmt.format(totalKg)} كغ (${list.length} صنف)',
          extraActions: [
            IconButton(
              tooltip: 'تصدير Excel',
              onPressed: list.isEmpty
                  ? null
                  : () => MastoExcelExporter.exportAndShare(
                        fileName: 'inventory.xlsx',
                        sheetName: 'المخزون',
                        headers: ['الصنف والمواصفة', 'الرصيد (كغ)'],
                        rows: list.map((e) => [e.key, e.value]).toList(),
                      ),
              icon: const Icon(Icons.download_rounded, color: MastoColors.primary),
            ),
          ],
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(hintText: 'بحث بالمادة أو المواصفة...', prefixIcon: Icon(Icons.search)),
                ),
              ),
              Expanded(
                child: list.isEmpty
                    ? Center(child: Text('لا توجد أصناف مطابقة', style: TextStyle(color: context.mastoMutedFg)))
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) => MastoPanel(
                          onTap: () => _openStockHistory(list[i].key, allMovements),
                          child: Row(
                            children: [
                              Expanded(child: Text(list[i].key, style: const TextStyle(fontWeight: FontWeight.w700))),
                              Text(
                                '${fmt.format(list[i].value)} كغ',
                                style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.primary),
                              ),
                              const SizedBox(width: 4),
                              Icon(Icons.chevron_left_rounded, size: 18, color: context.mastoMutedFg),
                            ],
                          ),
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
