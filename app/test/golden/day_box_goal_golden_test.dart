// Golden „Ziel-Tag heute“ (F2-13): Stern und Start-Dreieck der Tagesbox bei
// 100 % und 200 % Text. Referenz ist ausschließlich diese Linux-Umgebung.
@Tags(<String>['golden'])
library;

import 'package:curaone/logic/path_view_model.dart' show UnitState;
import 'package:curaone/theme/cura_colors.dart';
import 'package:curaone/theme/cura_theme.dart';
import 'package:curaone/ui/path/schedule/day_box.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

void main() {
  for (final (String, Brightness, bool) v in <(String, Brightness, bool)>[
    ('hell', Brightness.light, false),
    ('dunkel', Brightness.dark, false),
    ('kontrast', Brightness.light, true),
  ]) {
    testWidgets('Ziel-Tag heute, 100 % und 200 %, ${v.$1}', (
      WidgetTester tester,
    ) async {
      setViewport(tester, const Size(240, 120));
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: CuraTheme.build(brightness: v.$2, highContrast: v.$3),
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) => ColoredBox(
                color: CuraColors.of(context).page,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: <Widget>[
                    for (final double s in <double>[1.0, 2.0])
                      MediaQuery(
                        data: MediaQuery.of(context)
                            .copyWith(textScaler: TextScaler.linear(s)),
                        child: const DayBox(
                          state: UnitState.today,
                          kind: DayBoxKind.goal,
                          semanticLabel: 'ziel',
                          width: 80,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('goldens/day_box_goal_${v.$1}.png'),
      );
    });
  }
}
