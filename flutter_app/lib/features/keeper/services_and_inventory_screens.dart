import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/theme/masto_theme.dart';
import '../../data/local/app_database.dart';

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
      ('سجل الفواتير', 'مراجعة الفواتير الصادرة', Icons.receipt_long_outlined, onOpenInvoices),
      ('الدرفلة', 'تحويل الرول إلى ألواح وهالك', Icons.layers_outlined, onOpenRolling),
      ('إدارة QR', 'بحث وإعادة طباعة البطاقات', Icons.qr_code_2_rounded, onOpenQr),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('الخدمات')),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.2,
        ),
        itemCount: items.length,
        itemBuilder: (_, i) {
          final (title, desc, icon, onTap) = items[i];
          return Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(icon, size: 30, color: MastoColors.copper),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                        Text(desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// شاشة المخزون (Read-Local-First) — مجمّعة فورياً من SQLite المحلية مع بحث.
class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key, required this.db});
  final AppDatabase db;

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('المخزون')),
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
            child: StreamBuilder<List<Movement>>(
              stream: widget.db.select(widget.db.movements).watch(),
              builder: (_, snap) {
                final map = <String, double>{};
                for (final m in snap.data ?? []) {
                  if (m.stockClass == 'scrap') continue;
                  final key = '${m.material} · ${m.materialSpec ?? '—'}';
                  map[key] = (map[key] ?? 0) + (m.kind == 'import' ? m.weight : -m.weight);
                }
                final q = _query.trim().toLowerCase();
                final list = map.entries
                    .where((e) => e.value > 0.001 && (q.isEmpty || e.key.toLowerCase().contains(q)))
                    .toList()
                  ..sort((a, b) => b.value.compareTo(a.value));
                if (list.isEmpty) return const Center(child: Text('لا توجد أصناف مطابقة'));
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: list.length,
                  itemBuilder: (_, i) => Card(
                    child: ListTile(
                      title: Text(list[i].key, style: const TextStyle(fontWeight: FontWeight.w700)),
                      trailing: Text(
                        '${NumberFormat('#,##0.##').format(list[i].value)} كغ',
                        style: const TextStyle(fontWeight: FontWeight.w900, color: MastoColors.copper),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
