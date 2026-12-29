// Ziel-Tag „heute“ bei 200 % Text: Stern und Start-Dreieck wachsen in der
// festen Box nicht mit (sonst überdeckt der Stern das Dreieck).
import 'package:curaone/logic/path_view_model.dart' show UnitState;
import 'package:curaone/theme/cura_icons.dart';
import 'package:curaone/theme/cura_theme.dart';
import 'package:curaone/ui/path/schedule/day_box.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final double scale in <double>[1.0, 2.0]) {
    testWidgets('Ziel-Tag heute: Stern und Start-Dreieck überlappen nicht '
        'bei ${(scale * 100).round()} %', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CuraTheme.build(brightness: Brightness.light),
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: const Scaffold(
            body: Center(
              child: DayBox(
                state: UnitState.today,
                kind: DayBoxKind.goal,
                semanticLabel: 'ziel',
              ),
            ),
          ),
        ),
      );
      final Finder icons = find.descendant(
        of: find.byType(DayBox),
        matching: find.byType(CuraIcon),
      );
      expect(icons, findsNWidgets(2));
      final Rect play = tester.getRect(icons.at(0));
      final Rect star = tester.getRect(icons.at(1));
      // Die Symbole wachsen im Ziel-Tag nicht mit: Geometrie wie bei 100 %.
      expect(star.size, const Size(10, 10));
      expect(play.size, const Size(20, 20));
      expect(star.right - play.right, lessThanOrEqualTo(0));
    });
  }
}
