import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/network/dio_client.dart';
import '../../core/sync/connectivity_service.dart';
import '../../core/inventory/movement_log.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_animations.dart';
import '../../core/widgets/masto_shell.dart';
import '../../core/widgets/movement_details_sheet.dart';
import '../../data/local/app_database.dart' hide Material;

/// لوحة أمين المستودع المطابقة 100% للموقع + أنيميشن سلس + عدّاد المناقلات الواردة + Pull-to-Refresh + فتح تفاصيل اليوم.
class KeeperDashboardScreen extends StatelessWidget {
  const KeeperDashboardScreen({
    super.key,
    required this.db,
    required this.warehouseName,
    required this.isAdmin,
    required this.syncState,
    required this.pendingCount,
    required this.onSyncTap,
    required this.onToggleTheme,
    required this.onLogout,
    required this.onOpenImport,
    required this.onOpenExport,
    required this.onOpenCoils,
    required this.onOpenTransfers,
    required this.onOpenServices,
    required this.onOpenLedger,
    required this.onOpenInventory,
    required this.onOpenReturns,
    this.onOpenCalculator,
    this.onOpenStatement,
    this.onOpenAdmin,
    this.onRefresh,
    this.dio,
    this.currentUserId,
    this.currentRole,
  });

  final AppDatabase db;
  final String warehouseName;
  final bool isAdmin;
  final NetworkSyncState syncState;
  final int pendingCount;
  final VoidCallback onSyncTap;
  final VoidCallback onToggleTheme;
  final VoidCallback onLogout;
  final VoidCallback onOpenImport;
  final VoidCallback onOpenExport;
  final VoidCallback onOpenCoils;
  final VoidCallback onOpenTransfers;
  final VoidCallback onOpenServices;
  final VoidCallback onOpenLedger;
  final VoidCallback onOpenInventory;
  final VoidCallback onOpenReturns;
  final VoidCallback? onOpenCalculator;
  final VoidCallback? onOpenStatement;
  final VoidCallback? onOpenAdmin;
  final Future<void> Function()? onRefresh;
  final DioClient? dio;
  final String? currentUserId;
  final String? currentRole;

  void _openTodayList(BuildContext context, String title, List<Movement> rows, Color accent) {
    final fmt = NumberFormat('#,##0.##');
    final sorted = [...rows]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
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
              Text('$title (${sorted.length})', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: accent)),
              const SizedBox(height: 8),
              if (sorted.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(child: Text('لا توجد حركات مسجلة اليوم', style: TextStyle(color: context.mastoMutedFg))),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 380),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: sorted.length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: context.mastoBorder),
                    itemBuilder: (_, i) {
                      final m = sorted[i];
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        onTap: () {
                          Navigator.pop(ctx);
                          MastoMovementDetailsSheet.show(
                            context,
                            m,
                            db: db,
                            dio: dio,
                            currentUserId: currentUserId,
                            currentRole: currentRole,
                          );
                        },
                        title: Text('${m.material} · ${m.partyName ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          '${m.qrCode ?? 'محلي'} · ${DateFormat('HH:mm').format(m.createdAt.toLocal())}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: Text('${fmt.format(m.weight)} كغ', style: TextStyle(fontWeight: FontWeight.w900, color: accent)),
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
    final numFmt = NumberFormat('#,##0.##');

    return MastoAppShell(
      title: 'لوحة التحكم',
      subtitle: warehouseName,
      syncState: syncState,
      pendingCount: pendingCount,
      onSyncTap: onSyncTap,
      onToggleTheme: onToggleTheme,
      onLogout: onLogout,
      bottomNavItems: [
        MastoNavItem(label: 'الرئيسية', icon: Icons.home_outlined, activeIcon: Icons.home_rounded, active: true, onTap: () {}),
        MastoNavItem(label: 'وارد', icon: Icons.south_rounded, onTap: onOpenImport),
        MastoNavItem(label: 'صادر', icon: Icons.north_rounded, onTap: onOpenExport),
        MastoNavItem(label: 'مرتجع', icon: Icons.undo_rounded, onTap: onOpenReturns),
        if (isAdmin && onOpenAdmin != null)
          MastoNavItem(label: 'الإدارة', icon: Icons.shield_outlined, onTap: onOpenAdmin!)
        else
          MastoNavItem(label: 'السجل', icon: Icons.table_chart_outlined, onTap: onOpenLedger),
      ],
      body: RefreshIndicator(
        color: MastoColors.primary,
        onRefresh: () async {
          if (onRefresh != null) {
            await onRefresh!();
          } else {
            onSyncTap();
          }
        },
        child: StreamBuilder<List<WarehouseTransfer>>(
          stream: db.select(db.warehouseTransfers).watch(),
          builder: (_, trSnap) {
            final pendingTransfers = (trSnap.data ?? []).where((t) => t.status == 'pending').length;

            final tiles = [
              ('تفريد أمانات', 'استلام وتفريد وتسليم رولات العملاء', Icons.layers_outlined, onOpenCoils, 0),
              ('المناقلة', 'نقل بين المستودعات مع رمز تحقق', Icons.swap_horiz_rounded, onOpenTransfers, pendingTransfers),
              ('الخدمات', 'الدرفلة (خاص بنا)، الفوترة، QR، المرتجعات', Icons.build_outlined, onOpenServices, 0),
              ('سجل الحركات', 'تقرير تفاعلي وتصفية', Icons.table_chart_outlined, onOpenLedger, 0),
              ('المخزون', 'رصيد المواد مجمّعاً بالتفاصيل', Icons.inventory_2_outlined, onOpenInventory, 0),
              if (onOpenCalculator != null)
                ('حاسبة الحديد', 'حساب الوزن النظري من الأبعاد', Icons.calculate_outlined, onOpenCalculator!, 0),
              if (onOpenStatement != null)
                ('كشف حساب', 'حركات وفواتير أي عميل أو مورّد', Icons.account_balance_wallet_outlined, onOpenStatement!, 0),
            ];

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(14),
              children: [
                // إحصائيات اليوم بأرقام متحركة ناعمة وقابلة للضغط لعرض التفاصيل
                MastoFadeSlideIn(
                  delayMs: 0,
                  child: StreamBuilder<List<Movement>>(
                    stream: db.select(db.movements).watch(),
                    builder: (_, snap) {
                      final now = DateTime.now();
                      final todayStart = DateTime(now.year, now.month, now.day);
                      final todayOps = (snap.data ?? []).where((m) {
                        if (!isOperationalMovement(m)) return false;
                        return !m.createdAt.toLocal().isBefore(todayStart);
                      }).toList();
                      final imports = todayOps.where((m) => m.kind == 'import').toList();
                      final exports = todayOps.where((m) => m.kind == 'export').toList();
                      final impW = imports.fold<double>(0, (s, m) => s + m.weight);
                      final expW = exports.fold<double>(0, (s, m) => s + m.weight);

                      return Row(
                        children: [
                          Expanded(
                            child: MastoPanel(
                              onTap: () => _openTodayList(context, 'واردات اليوم', imports, MastoColors.primary),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('واردات اليوم', style: TextStyle(fontSize: 12, color: context.mastoMutedFg)),
                                  const SizedBox(height: 4),
                                  MastoAnimatedNumber(
                                    value: imports.length.toDouble(),
                                    formatter: (v) => '${v.round()}',
                                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: MastoColors.primary),
                                  ),
                                  Text('${numFmt.format(impW)} كغ', style: TextStyle(fontSize: 12, color: context.mastoMutedFg, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: MastoPanel(
                              onTap: () => _openTodayList(context, 'صادرات اليوم', exports, MastoColors.accent),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('صادرات اليوم', style: TextStyle(fontSize: 12, color: context.mastoMutedFg)),
                                  const SizedBox(height: 4),
                                  MastoAnimatedNumber(
                                    value: exports.length.toDouble(),
                                    formatter: (v) => '${v.round()}',
                                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: MastoColors.accent),
                                  ),
                                  Text('${numFmt.format(expW)} كغ', style: TextStyle(fontSize: 12, color: context.mastoMutedFg, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                // أزرار الوارد والصادر الكبيرة مع انضغاط لمسي واهتزاز
                MastoFadeSlideIn(
                  delayMs: 60,
                  child: Row(
                    children: [
                      Expanded(
                        child: _HeroActionTile(
                          title: 'وارد جديد',
                          subtitle: 'تسجيل + بطاقة QR',
                          icon: Icons.south_rounded,
                          bgColor: MastoColors.primary,
                          fgColor: const Color(0xFF14161A),
                          onTap: onOpenImport,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _HeroActionTile(
                          title: 'صادر جديد',
                          subtitle: 'حفظ مباشر',
                          icon: Icons.north_rounded,
                          bgColor: MastoColors.accent,
                          fgColor: const Color(0xFF14161A),
                          onTap: onOpenExport,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // شبكة البطاقات بظهور متدرّج وعدّاد المناقلة
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.18,
                  ),
                  itemCount: tiles.length,
                  itemBuilder: (_, i) {
                    final (title, desc, icon, onTap, badge) = tiles[i];
                    return MastoFadeSlideIn(
                      delayMs: 90 + (i * 35),
                      child: MastoPanel(
                        onTap: onTap,
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  width: 46,
                                  height: 46,
                                  decoration: BoxDecoration(
                                    color: MastoColors.primary.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(icon, color: MastoColors.primary, size: 24),
                                ),
                                if (badge > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: MastoColors.danger,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      '$badge',
                                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900),
                                    ),
                                  ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                                const SizedBox(height: 2),
                                Text(
                                  desc,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11, color: context.mastoMutedFg, height: 1.3),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                if (isAdmin && onOpenAdmin != null) ...[
                  const SizedBox(height: 12),
                  MastoPanel(
                    borderColor: MastoColors.primary.withValues(alpha: 0.5),
                    onTap: onOpenAdmin,
                    child: const Row(
                      children: [
                        Icon(Icons.shield_outlined, color: MastoColors.primary),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'الانتقال إلى واجهة الإدارة',
                            style: TextStyle(fontWeight: FontWeight.w800, color: MastoColors.primary),
                          ),
                        ),
                        Icon(Icons.chevron_left_rounded, color: MastoColors.primary),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HeroActionTile extends StatelessWidget {
  const _HeroActionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.bgColor,
    required this.fgColor,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color bgColor;
  final Color fgColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MastoTapScale(
      onTap: onTap,
      child: Container(
        height: 122,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: fgColor, size: 34),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(color: fgColor, fontSize: 18, fontWeight: FontWeight.w900)),
                Text(subtitle, style: TextStyle(color: fgColor.withValues(alpha: 0.8), fontSize: 11, fontWeight: FontWeight.w600)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
