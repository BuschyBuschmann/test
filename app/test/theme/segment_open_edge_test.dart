// `segmentOpenEdge` (Brief E-V3-8, Abschnitt 11): die Kontur jedes leeren
// Segments hat ≥ 3:1 auf dem Untergrund der Leiste. Gemessen mit WCAG-2.x.
import 'package:curaone/theme/contrast.dart';
import 'package:curaone/theme/cura_colors.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final Map<String, CuraColors> themes = <String, CuraColors>{
    'hell': CuraColors.light,
    'dunkel': CuraColors.dark,
    'hell HC': CuraColors.lightHighContrast,
    'dunkel HC': CuraColors.darkHighContrast,
  };

  for (final MapEntry<String, CuraColors> t in themes.entries) {
    final CuraColors c = t.value;
    // (Name, Untergrund, auf Moos?)
    final List<(String, Color, bool)> grounds = <(String, Color, bool)>[
      ('card', c.card, false),
      ('page', c.page, false),
      ('Tafel', c.board, !c.isDark),
      ('lead', c.lead, true),
    ];
    for (final (String name, Color bg, bool moss) in grounds) {
      test('${t.key}: Kontur auf $name ≥ 3:1', () {
        final Color edge = c.segmentOpenEdge(onMoss: moss);
        final double ratio = contrastOver(edge, bg);
        // ignore: avoid_print
        print(
          'segmentOpenEdge ${t.key} auf $name: ${ratio.toStringAsFixed(2)}',
        );
        expect(ratio, greaterThanOrEqualTo(3), reason: '${t.key} $name');
      });
    }
  }

  test('Hoher Kontrast: control auf card ≥ 4,5:1', () {
    expect(
      contrastOver(
        CuraColors.lightHighContrast.control,
        CuraColors.lightHighContrast.card,
      ),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      contrastOver(
        CuraColors.darkHighContrast.control,
        CuraColors.darkHighContrast.card,
      ),
      greaterThanOrEqualTo(4.5),
    );
  });
}
