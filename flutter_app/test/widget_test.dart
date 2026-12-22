import 'package:flutter_test/flutter_test.dart';
import 'package:masto_steel_app/core/catalog/steel_catalog.dart';
import 'package:masto_steel_app/core/theme/masto_theme.dart';

void main() {
  test('Masto Steel theme initializes with industrial primary & accent colors', () {
    final light = MastoTheme.light();
    final dark = MastoTheme.dark();
    expect(light.colorScheme.primary, MastoColors.primary);
    expect(light.colorScheme.secondary, MastoColors.accent);
    expect(dark.colorScheme.primary, MastoColors.primary);
  });

  test('SteelCatalog.displaySpec formats sheet and coil specs clearly', () {
    expect(
      SteelCatalog.displaySpec('لوح حديد', '3×150×600'),
      'سماكة 3 مم × عرض 150 سم × طول 600 سم',
    );
    expect(
      SteelCatalog.displaySpec('رول حديد', '2.5×125'),
      'سماكة 2.5 مم × عرض 125 سم',
    );
    expect(SteelCatalog.displaySpec('جسر H', 'H30 · 12م · 240كغ'), 'H30 · 12م · 240كغ');
  });
}
