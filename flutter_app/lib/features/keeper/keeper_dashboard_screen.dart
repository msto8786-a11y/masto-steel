import 'package:flutter/material.dart';
import '../../core/sync/connectivity_service.dart';
import '../../core/theme/masto_theme.dart';

/// لوحة أمين المستودع (مطابقة لآخر ترتيب: التفريد بالرئيسية، المرتجعات بالخدمات، بدون الأرشفة).
class KeeperDashboardScreen extends StatelessWidget {
  const KeeperDashboardScreen({
    super.key,
    required this.warehouseName,
    required this.syncState,
    required this.pendingCount,
    required this.onSyncTap,
    required this.onOpenImport,
    required this.onOpenExport,
    required this.onOpenCoils,
    required this.onOpenTransfers,
    required this.onOpenServices,
    required this.onOpenLedger,
    required this.onOpenInventory,
  });

  final String warehouseName;
  final NetworkSyncState syncState;
  final int pendingCount;
  final VoidCallback onSyncTap;
  final VoidCallback onOpenImport;
  final VoidCallback onOpenExport;
  final VoidCallback onOpenCoils;
  final VoidCallback onOpenTransfers;
  final VoidCallback onOpenServices;
  final VoidCallback onOpenLedger;
  final VoidCallback onOpenInventory;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      ('التفريد', 'استلام وتفريد رولات العملاء', Icons.layers_outlined, onOpenCoils),
      ('المناقلة', 'نقل بين المستودعات برمز OTP', Icons.swap_horiz_rounded, onOpenTransfers),
      ('الخدمات', 'الدرفلة، الفوترة، QR، المرتجعات', Icons.build_outlined, onOpenServices),
      ('سجل الحركات', 'تقرير تفاعلي وإرفاق صور', Icons.table_chart_outlined, onOpenLedger),
      ('المخزون', 'الأرصدة مجمّعة محلياً', Icons.inventory_2_outlined, onOpenInventory),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('لوحة التحكم', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            Text(warehouseName, style: const TextStyle(fontSize: 11, color: Colors.white70)),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Center(
              child: SyncStatusBadge(state: syncState, pendingCount: pendingCount, onTap: onSyncTap),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: _PrimaryActionCard(
                  title: 'وارد جديد',
                  subtitle: 'تسجيل + QR محلياً',
                  icon: Icons.south_rounded,
                  color: MastoColors.navy,
                  onTap: onOpenImport,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _PrimaryActionCard(
                  title: 'صادر جديد',
                  subtitle: 'حفظ مباشر',
                  icon: Icons.north_rounded,
                  color: MastoColors.copper,
                  onTap: onOpenExport,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.25,
            ),
            itemCount: tiles.length,
            itemBuilder: (_, i) {
              final (title, desc, icon, onTap) = tiles[i];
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
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: MastoColors.copper.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(icon, color: MastoColors.copper),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                            Text(desc, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PrimaryActionCard extends StatelessWidget {
  const _PrimaryActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            height: 98,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, color: Colors.white, size: 30),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                    Text(subtitle, style: const TextStyle(color: Colors.white70, fontSize: 11)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
