import 'package:flutter/material.dart';
import '../widgets/masto_animations.dart';

/// الهوية البصرية المطابقة تماماً للموقع الإلكتروني (`src/styles.css`):
/// أسطح معدنية داكنة (Industrial Charcoal) + برتقالي أمان (Safety Orange) + كهرماني (Amber)
/// مع دعم الوضع الفاتح/الداكن (ThemeMode) وخط شركة ثمانية (ThmanyahSans).
class MastoColors {
  MastoColors._();

  // Brand accents (مطابقة لـ oklch(--primary), oklch(--accent), ...)
  static const Color primary = Color(0xFFEF6C12); // safety orange
  static const Color primaryGlow = Color(0xFFF59E3D);
  static const Color accent = Color(0xFFF2A93B); // warm amber
  static const Color success = Color(0xFF2CB56E);
  static const Color warning = Color(0xFFF5B724);
  static const Color danger = Color(0xFFDF413C);
  static const Color steel = Color(0xFF8C929C);
  static const Color muted = steel;

  // Dark tokens (default like website :root)
  static const Color darkBg = Color(0xFF14161A);
  static const Color darkCard = Color(0xFF1F2228);
  static const Color darkSecondary = Color(0xFF2B2F37);
  static const Color darkMuted = Color(0xFF252930);
  static const Color darkMutedFg = Color(0xFFA6ACB5);
  static const Color darkBorder = Color(0xFF363B45);
  static const Color darkInput = Color(0xFF2E333C);
  static const Color darkFg = Color(0xFFFAFAFA);

  // Light tokens (matching :root.light)
  static const Color lightBg = Color(0xFFF4F5F7);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightSecondary = Color(0xFFE7E9EE);
  static const Color lightMuted = Color(0xFFECEDF1);
  static const Color lightMutedFg = Color(0xFF5E6673);
  static const Color lightBorder = Color(0xFFCBD0D8);
  static const Color lightFg = Color(0xFF1E242D);

  // Official A4 invoice colors (matching invoice mockup PDF)
  static const Color navy = Color(0xFF0D2537);
  static const Color navyDark = Color(0xFF081824);
  static const Color copper = primary;
  static const Color copperLight = primaryGlow;
  static const Color returnAmber = Color(0xFFD97706);
}

class MastoTheme {
  MastoTheme._();

  static const String fontFamily = 'ThmanyahSans';

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: MastoColors.primary,
      onPrimary: Color(0xFF121417),
      secondary: MastoColors.accent,
      onSecondary: Color(0xFF121417),
      surface: MastoColors.darkCard,
      onSurface: MastoColors.darkFg,
      error: MastoColors.danger,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: fontFamily,
      colorScheme: scheme,
      scaffoldBackgroundColor: MastoColors.darkBg,
      dividerColor: MastoColors.darkBorder,
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xEB1F2228),
        foregroundColor: MastoColors.darkFg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: MastoColors.darkCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: MastoColors.darkBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: MastoColors.darkInput,
        labelStyle: const TextStyle(color: MastoColors.darkMutedFg),
        hintStyle: const TextStyle(color: MastoColors.darkMutedFg),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: MastoColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: MastoColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: MastoColors.primary, width: 1.6),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: MastoColors.primary,
          foregroundColor: const Color(0xFF121417),
          minimumSize: const Size.fromHeight(48),
          textStyle: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w800, fontSize: 15),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: MastoColors.darkFg,
          side: const BorderSide(color: MastoColors.darkBorder),
          minimumSize: const Size.fromHeight(44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: MastoColors.darkCard,
        indicatorColor: MastoColors.darkSecondary,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: fontFamily,
            fontSize: 11,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? MastoColors.primary : MastoColors.darkMutedFg,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(color: selected ? MastoColors.primary : MastoColors.darkMutedFg, size: 22);
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: MastoColors.darkSecondary,
        selectedColor: MastoColors.primary.withValues(alpha: 0.22),
        side: const BorderSide(color: MastoColors.darkBorder),
        labelStyle: const TextStyle(fontFamily: fontFamily, fontSize: 12, fontWeight: FontWeight.w700),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: MastoPageTransitionsBuilder(),
          TargetPlatform.iOS: MastoPageTransitionsBuilder(),
          TargetPlatform.windows: MastoPageTransitionsBuilder(),
        },
      ),
    );
  }

  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: MastoColors.primary,
      onPrimary: Color(0xFF14161A),
      secondary: MastoColors.accent,
      onSecondary: Color(0xFF14161A),
      surface: MastoColors.lightCard,
      onSurface: MastoColors.lightFg,
      error: MastoColors.danger,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: fontFamily,
      colorScheme: scheme,
      scaffoldBackgroundColor: MastoColors.lightBg,
      dividerColor: MastoColors.lightBorder,
      appBarTheme: const AppBarTheme(
        backgroundColor: MastoColors.lightCard,
        foregroundColor: MastoColors.lightFg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: MastoColors.lightCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: MastoColors.lightBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        labelStyle: const TextStyle(color: MastoColors.lightMutedFg),
        hintStyle: const TextStyle(color: MastoColors.lightMutedFg),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: MastoColors.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: MastoColors.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: MastoColors.primary, width: 1.6),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: MastoColors.primary,
          foregroundColor: const Color(0xFF14161A),
          minimumSize: const Size.fromHeight(48),
          textStyle: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w800, fontSize: 15),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: MastoColors.lightFg,
          side: const BorderSide(color: MastoColors.lightBorder),
          minimumSize: const Size.fromHeight(44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: MastoColors.lightCard,
        indicatorColor: MastoColors.lightSecondary,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: fontFamily,
            fontSize: 11,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? MastoColors.primary : MastoColors.lightMutedFg,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(color: selected ? MastoColors.primary : MastoColors.lightMutedFg, size: 22);
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: MastoColors.lightSecondary,
        selectedColor: MastoColors.primary.withValues(alpha: 0.16),
        side: const BorderSide(color: MastoColors.lightBorder),
        labelStyle: const TextStyle(fontFamily: fontFamily, fontSize: 12, fontWeight: FontWeight.w700),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: MastoPageTransitionsBuilder(),
          TargetPlatform.iOS: MastoPageTransitionsBuilder(),
          TargetPlatform.windows: MastoPageTransitionsBuilder(),
        },
      ),
    );
  }
}

extension MastoContextColors on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get mastoBg => isDark ? MastoColors.darkBg : MastoColors.lightBg;
  Color get mastoCard => isDark ? MastoColors.darkCard : MastoColors.lightCard;
  Color get mastoSecondary => isDark ? MastoColors.darkSecondary : MastoColors.lightSecondary;
  Color get mastoMuted => isDark ? MastoColors.darkMuted : MastoColors.lightMuted;
  Color get mastoMutedFg => isDark ? MastoColors.darkMutedFg : MastoColors.lightMutedFg;
  Color get mastoBorder => isDark ? MastoColors.darkBorder : MastoColors.lightBorder;
  Color get mastoFg => isDark ? MastoColors.darkFg : MastoColors.lightFg;
}
