// Abgeleitete Farbrollen der Bausteine (Brief v3 3.5).
import 'package:curaone/theme/cura_colors.dart';
import 'package:curaone/theme/cura_roles.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final CuraColors c in <CuraColors>[
    CuraColors.light,
    CuraColors.dark,
    CuraColors.lightHighContrast,
    CuraColors.darkHighContrast,
  ]) {
    test('Rollen (${c.isDark ? 'Dunkel' : 'Hell'}, '
        '${c.highContrast ? 'Hoher Kontrast' : 'Normal'})', () {
      expect(c.pressedOverlay, c.text1.withValues(alpha: 0.10));
      expect(c.sheetHandle, c.text1.withValues(alpha: 0.28));
    });
  }

  test('Maße der Bausteine (Ablage der Brief-Werte)', () {
    expect(CuraComponent.iconSize, 24);
    expect(CuraComponent.bubbleMaxWidth, 280);
    expect(CuraComponent.bubbleMinSideSpace, 140);
    expect(CuraComponent.bubbleArrow, 8);
    expect(CuraComponent.snackbarPadding, 16);
  });
}
