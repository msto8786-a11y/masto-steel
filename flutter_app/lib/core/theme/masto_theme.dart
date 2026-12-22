import 'package:flutter/material.dart';

/// الهوية البصرية الرسمية لشركة مسطو ستيل (RTL + خط ثمانية).
class MastoColors {
  MastoColors._();

  static const Color navy = Color(0xFF0D2537);
  static const Color navyDark = Color(0xFF081824);
  static const Color copper = Color(0xFFC25A1A);
  static const Color copperLight = Color(0xFFDD7430);
  static const Color surfaceLight = Color(0xFFF6F8FA);
  static const Color surfaceDark = Color(0xFF111922);
  static const Color cardDark = Color(0xFF1A2530);
  static const Color borderLight = Color(0xFFD5DCE2);
  static const Color borderDark = Color(0xFF2B3A4A);
  static const Color returnAmber = Color(0xFFD97706);
  static const Color success = Color(0xFF15803D);
  static const Color danger = Color(0xFFDC2626);
}

class MastoTheme {
  MastoTheme._();

  static const String fontFamily = 'ThmanyahSans';

  static ThemeData light() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: fontFamily,
      colorScheme: const ColorScheme.light(
        primary: MastoColors.navy,
        onPrimary: Colors.white,
        secondary: MastoColors.copper,
        onSecondary: Colors.white,
        surface: Colors.white,
        onSurface: MastoColors.navy,
        error: MastoColors.danger,
      ),
      scaffoldBackgroundColor: MastoColors.surfaceLight,
    );
    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: MastoColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: MastoColors.borderLight),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: MastoColors.borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: MastoColors.borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: MastoColors.copper, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: MastoColors.copper,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }

  static ThemeData dark() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: fontFamily,
      colorScheme: const ColorScheme.dark(
        primary: MastoColors.copper,
        onPrimary: Colors.white,
        secondary: MastoColors.copperLight,
        onSecondary: Colors.white,
        surface: MastoColors.cardDark,
        onSurface: Colors.white,
        error: MastoColors.danger,
      ),
      scaffoldBackgroundColor: MastoColors.surfaceDark,
    );
    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: MastoColors.navyDark,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: MastoColors.cardDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: MastoColors.borderDark),
        ),
      ),
    );
  }
}
