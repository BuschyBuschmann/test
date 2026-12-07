// Übergang „Hinweis weg“ im Eisberg (F2-4b1-K2): Fällt der hineingescrollte
// Hinweis „Nicht aktuell“ nach „Aktualisieren“ weg, wird der Kopf festgesetzt
// und der Bereich neu aufgebaut; Manny muss dann wie beim Öffnen ohne Hinweis
// über der unteren Leiste stehen (320 × 568, drei Phasen à 4 Wochen).
import 'package:curaone/dev/scenario_core.dart' show ScenarioEnv;
import 'package:curaone/dev/scenarios_iceberg.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/manny_occasions.dart' show MannyPose;
import 'package:curaone/logic/path_view_model.dart';
import 'package:curaone/theme/cura_metrics.dart';
import 'package:curaone/theme/cura_theme.dart';
import 'package:curaone/ui/components/bottom_nav.dart';
import 'package:curaone/ui/path/iceberg/iceberg_path_view.dart';
import 'package:curaone/ui/path/path_host.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

final LocalDay _today = LocalDay.from(ScenarioEnv.defaultNow);
const Size _size = Size(320, 568);

void main() {
  testWidgets('Hinweis weg: Manny steht über der Leiste, wie ohne Hinweis', (
    WidgetTester tester,
  ) async {
    final PathViewModel model = const IcebergPhaseDemo(
      weeks: <int>[4, 4, 4],
      current: 2,
    ).model(_today);
    final GlobalKey manny = GlobalKey();
    final ValueNotifier<bool> stale = ValueNotifier<bool>(true);
    addTearDown(stale.dispose);
    setViewport(tester, _size);
    late double limit;

    Future<void> pump() async {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: CuraTheme.build(brightness: Brightness.light),
          home: MediaQuery(
            data: const MediaQueryData(size: _size),
            child: Builder(
              builder: (BuildContext context) {
                limit =
                    _size.height -
                    BottomNav.occupiedHeight(context) -
                    CuraSpace.s2;
                return Scaffold(
                  body: ValueListenableBuilder<bool>(
                    valueListenable: stale,
                    builder: (BuildContext _, bool isStale, Widget? _) =>
                        IcebergPathView(
                          model: model,
                          header: PathHeaderData(
                            title: S.weekTitle(5),
                            phaseLine: S.phaseLine(2, S.injuryShortAcl),
                            streakCount: 12,
                            streakFrozen: false,
                            freezes: 2,
                          ),
                          host: PathHost(
                            onOpenToday: () {},
                            onMannyTap: () {},
                            onHint: (String _, Rect _) {},
                            onUserScroll: () {},
                            mannyPose: MannyPose.neutral,
                            mannyKey: manny,
                            notice: isStale
                                ? const SizedBox(height: 150, width: 200)
                                : null,
                          ),
                        ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pump();
    // Hinweis da: der Anfang steht (Kopf und Hinweis sichtbar).
    expect(find.byKey(manny), findsOneWidget);

    stale.value = false;
    await tester.pumpAndSettle();
    final Rect after = tester.getRect(find.byKey(manny));
    expect(after.bottom, lessThanOrEqualTo(limit + 0.5));
    expect(tester.takeException(), isNull);

    // Vergleich: ohne Hinweis geöffnet steht Manny gleich.
    await tester.pumpWidget(const SizedBox());
    await pump();
    final Rect direct = tester.getRect(find.byKey(manny));
    expect(direct.bottom, lessThanOrEqualTo(limit + 0.5));
    expect(after.bottom, moreOrLessEquals(direct.bottom, epsilon: 1));
  });
}
