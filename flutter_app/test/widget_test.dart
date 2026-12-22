import 'package:flutter_test/flutter_test.dart';
import 'package:masto_steel_app/core/theme/masto_theme.dart';

void main() {
  test('Masto Steel theme initializes with RTL navy & copper colors', () {
    final light = MastoTheme.light();
    expect(light.colorScheme.primary, MastoColors.navy);
    expect(light.colorScheme.secondary, MastoColors.copper);
  });
}
