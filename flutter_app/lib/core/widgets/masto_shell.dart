import 'package:flutter/material.dart';
import '../sync/connectivity_service.dart';
import '../theme/masto_theme.dart';
import 'masto_animations.dart';

/// عنصر تنقل في الشريط السفلي المطابق لـ `src/components/MobileNav.tsx`.
class MastoNavItem {
  const MastoNavItem({
    required this.label,
    required this.icon,
    this.activeIcon,
    required this.onTap,
    this.active = false,
    this.badgeCount = 0,
  });

  final String label;
  final IconData icon;
  final IconData? activeIcon;
  final VoidCallback onTap;
  final bool active;
  final int badgeCount;
}

/// الغلاف المشترك (`AppShell`) المطابق تماماً لتصميم الموقع:
/// - شريط علوي مدمج فيه العنوان والعنوان الفرعي + شارة المزامنة + زر تبديل الوضع الليلي/الفاتح + تسجيل الخروج.
/// - شريط تنقل سفلي ثابت على الهاتف مطابق تماماً لكل دور.
class MastoAppShell extends StatelessWidget {
  const MastoAppShell({
    super.key,
    required this.title,
    this.subtitle,
    this.syncState,
    this.pendingCount = 0,
    this.onSyncTap,
    this.onToggleTheme,
    this.onLogout,
    this.extraActions = const [],
    this.bottomNavItems = const [],
    this.floatingActionButton,
    required this.body,
  });

  final String title;
  final String? subtitle;
  final NetworkSyncState? syncState;
  final int pendingCount;
  final VoidCallback? onSyncTap;
  final VoidCallback? onToggleTheme;
  final VoidCallback? onLogout;
  final List<Widget> extraActions;
  final List<MastoNavItem> bottomNavItems;
  final Widget? floatingActionButton;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Scaffold(
      appBar: AppBar(
        shape: Border(bottom: BorderSide(color: context.mastoBorder)),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              overflow: TextOverflow.ellipsis,
            ),
            if (subtitle != null && subtitle!.isNotEmpty)
              Text(
                subtitle!,
                style: TextStyle(fontSize: 11, color: context.mastoMutedFg, fontWeight: FontWeight.w600),
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
        actions: [
          ...extraActions,
          if (syncState != null && onSyncTap != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Center(
                child: SyncStatusBadge(
                  state: syncState!,
                  pendingCount: pendingCount,
                  onTap: onSyncTap!,
                ),
              ),
            ),
          if (onToggleTheme != null)
            IconButton(
              tooltip: isDark ? 'الوضع الفاتح' : 'الوضع الداكن',
              onPressed: onToggleTheme,
              icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, size: 20),
            ),
          if (onLogout != null)
            IconButton(
              tooltip: 'تسجيل الخروج',
              onPressed: onLogout,
              icon: const Icon(Icons.logout_rounded, size: 20),
            ),
        ],
      ),
      body: body,
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomNavItems.isEmpty
          ? null
          : MastoBottomNav(items: bottomNavItems),
    );
  }
}

class MastoBottomNav extends StatelessWidget {
  const MastoBottomNav({super.key, required this.items});
  final List<MastoNavItem> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.mastoCard.withValues(alpha: 0.96),
        border: Border(top: BorderSide(color: context.mastoBorder)),
      ),
      padding: EdgeInsets.fromLTRB(8, 6, 8, MediaQuery.of(context).padding.bottom + 6),
      child: Row(
        children: items.map((it) {
          final color = it.active ? MastoColors.primary : context.mastoMutedFg;
          final badgeText = it.badgeCount > 99 ? '99+' : '${it.badgeCount}';
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: it.onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                decoration: BoxDecoration(
                  color: it.active ? context.mastoSecondary : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Icon(it.active ? (it.activeIcon ?? it.icon) : it.icon, size: 22, color: color),
                        if (it.badgeCount > 0)
                          Positioned(
                            top: -6,
                            left: -10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              constraints: const BoxConstraints(minWidth: 18),
                              decoration: BoxDecoration(
                                color: MastoColors.danger,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: context.mastoCard, width: 1.4),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                badgeText,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w900,
                                  height: 1.1,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      it.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: it.active ? FontWeight.w800 : FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// بطاقة `.panel` المطابقة تماماً للموقع.
class MastoPanel extends StatelessWidget {
  const MastoPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      decoration: BoxDecoration(
        color: context.mastoCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor ?? context.mastoBorder),
      ),
      child: Padding(padding: padding, child: child),
    );
    return onTap == null ? box : MastoTapScale(onTap: onTap, child: box);
  }
}

/// شعار MS الصناعي المطابق لهيدر الموقع.
class MastoBrandMark extends StatelessWidget {
  const MastoBrandMark({super.key, this.size = 44});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [MastoColors.primary, Color(0xFFD1540C)],
        ),
        borderRadius: BorderRadius.circular(size * 0.25),
        boxShadow: [
          BoxShadow(
            color: MastoColors.primary.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        'MS',
        style: TextStyle(
          color: const Color(0xFF14161A),
          fontWeight: FontWeight.w900,
          fontSize: size * 0.38,
          letterSpacing: 1,
        ),
      ),
    );
  }
}
