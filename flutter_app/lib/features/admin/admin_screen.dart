import 'package:flutter/material.dart';
import '../../core/sync/connectivity_service.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_shell.dart';
import '../../data/local/app_database.dart' hide Material;

/// واجهة الإدارة المركزية (مطابقة لـ `src/routes/_authenticated/admin.tsx`).
class AdminScreen extends StatelessWidget {
  const AdminScreen({
    super.key,
    required this.db,
    required this.syncState,
    required this.pendingCount,
    required this.onSyncTap,
    required this.onToggleTheme,
    required this.onLogout,
    required this.onOpenKeeperHome,
    required this.onOpenManager,
    required this.onOpenAccountant,
    required this.onOpenInvoices,
    required this.onOpenRolling,
    required this.onOpenTransfers,
    required this.onOpenReturns,
    required this.onOpenQr,
    required this.onOpenInventory,
  });

  final AppDatabase db;
  final NetworkSyncState syncState;
  final int pendingCount;
  final VoidCallback onSyncTap;
  final VoidCallback onToggleTheme;
  final VoidCallback onLogout;
  final VoidCallback onOpenKeeperHome;
  final VoidCallback onOpenManager;
  final VoidCallback onOpenAccountant;
  final VoidCallback onOpenInvoices;
  final VoidCallback onOpenRolling;
  final VoidCallback onOpenTransfers;
  final VoidCallback onOpenReturns;
  final VoidCallback onOpenQr;
  final VoidCallback onOpenInventory;

  @override
  Widget build(BuildContext context) {
    final shortcuts = [
      ('لوحة المستودع', 'الواردات والصادرات اليومية', Icons.warehouse_outlined, onOpenKeeperHome),
      ('واجهة المدير', 'التسعير والمخزون والمرتجعات', Icons.badge_outlined, onOpenManager),
      ('واجهة المحاسب', 'التشييك وتقرير المركبات', Icons.fact_check_outlined, onOpenAccountant),
      ('سجل الفواتير', 'عرض وطباعة الفواتير A4', Icons.receipt_long_outlined, onOpenInvoices),
      ('الدرفلة والهالك', 'تحويل الرولات وسجل الهالك', Icons.layers_outlined, onOpenRolling),
      ('المناقلات', 'نقل بين المستودعات مع OTP', Icons.swap_horiz_rounded, onOpenTransfers),
      ('المرتجعات', 'إدارة جميع حركات المرتجع', Icons.undo_rounded, onOpenReturns),
      ('إدارة QR', 'مسح وبحث البطاقات', Icons.qr_code_2_rounded, onOpenQr),
      ('المخزون الكلي', 'أرصدة جميع المواد', Icons.inventory_2_outlined, onOpenInventory),
    ];

    return MastoAppShell(
      title: 'الإدارة المركزية',
      subtitle: 'مسطو ستيل — صلاحية الإدارة',
      syncState: syncState,
      pendingCount: pendingCount,
      onSyncTap: onSyncTap,
      onToggleTheme: onToggleTheme,
      onLogout: onLogout,
      bottomNavItems: [
        MastoNavItem(label: 'الإدارة', icon: Icons.shield_outlined, activeIcon: Icons.shield_rounded, active: true, onTap: () {}),
        MastoNavItem(label: 'المستودع', icon: Icons.warehouse_outlined, onTap: onOpenKeeperHome),
        MastoNavItem(label: 'الفواتير', icon: Icons.receipt_long_outlined, onTap: onOpenInvoices),
        MastoNavItem(label: 'مرتجع', icon: Icons.undo_rounded, onTap: onOpenReturns),
        MastoNavItem(label: 'المخزون', icon: Icons.inventory_2_outlined, onTap: onOpenInventory),
      ],
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          StreamBuilder<List<Warehouse>>(
            stream: db.select(db.warehouses).watch(),
            builder: (_, whSnap) => StreamBuilder<List<Movement>>(
              stream: db.select(db.movements).watch(),
              builder: (_, mSnap) => StreamBuilder<List<Invoice>>(
                stream: db.select(db.invoices).watch(),
                builder: (_, iSnap) {
                  return Row(
                    children: [
                      Expanded(
                        child: _StatMini(
                          label: 'المستودعات',
                          value: '${(whSnap.data ?? []).length}',
                          color: MastoColors.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _StatMini(
                          label: 'الحركات',
                          value: '${(mSnap.data ?? []).length}',
                          color: MastoColors.accent,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _StatMini(
                          label: 'الفواتير',
                          value: '${(iSnap.data ?? []).length}',
                          color: MastoColors.success,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 14),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.32,
            ),
            itemCount: shortcuts.length,
            itemBuilder: (_, i) {
              final (title, desc, icon, onTap) = shortcuts[i];
              return MastoPanel(
                onTap: onTap,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(icon, color: MastoColors.primary, size: 26),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                        Text(desc, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _StatMini extends StatelessWidget {
  const _StatMini({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return MastoPanel(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      child: Column(
        children: [
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: color)),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 11, color: context.mastoMutedFg)),
        ],
      ),
    );
  }
}
