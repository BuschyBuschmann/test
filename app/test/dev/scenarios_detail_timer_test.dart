// Szenarien `sh-detail-timer*` (F2-5d): jedes Szenario zeigt den Zustand, den
// sein Name und Ergänzung 4, Abschnitt 10 verlangen. Die Szenarien laufen über
// die echten Wege (Tipp auf die Zeile, „Start“, „Pause“, Zähler); nur die Zeit
// (`previewAdvance`) ist vorbereitet.
import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/dev/scenarios.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/pump_app.dart';

void main() {
  Future<void> check(
    WidgetTester tester,
    String id, {
    List<String> shown = const <String>[],
    List<String> absent = const <String>[],
  }) async {
    setViewport(tester, Viewports.phone);
    await tester.pumpWidget(PreviewApp(config: PreviewConfig(scenarioId: id)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: id);
    for (final String t in shown) {
      expect(find.text(t), findsWidgets, reason: '$id zeigt "$t"');
    }
    for (final String t in absent) {
      expect(find.text(t), findsNothing, reason: '$id zeigt "$t" nicht');
    }
    await disposeApp(tester);
  }

  test('acht Kennungen sh-detail-timer*, einmal registriert', () {
    final List<String> ids = <String>[
      for (final Scenario s in kScenarios)
        if (s.id.startsWith('sh-detail-timer')) s.id,
    ];
    expect(ids, hasLength(8));
    expect(ids.toSet(), hasLength(8));
  });

  testWidgets('bereit', (WidgetTester tester) async {
    await check(
      tester,
      'sh-detail-timer',
      shown: <String>[
        S.detailTimer,
        '2:00',
        S.timerReady,
        S.timerStart,
        S.detailNotSaved,
      ],
      absent: <String>[S.pause, S.detailAgain],
    );
  });

  testWidgets('läuft', (WidgetTester tester) async {
    await check(
      tester,
      'sh-detail-timer-running',
      shown: <String>['1:30', S.timerRunning, S.pause, S.detailReset],
      absent: <String>[S.timerStart],
    );
  });

  testWidgets('letzte zehn Sekunden', (WidgetTester tester) async {
    await check(
      tester,
      'sh-detail-timer-ten',
      shown: <String>['0:08', S.timerTenLeft],
    );
  });

  testWidgets('pausiert', (WidgetTester tester) async {
    await check(
      tester,
      'sh-detail-timer-paused',
      shown: <String>['1:30', S.pausedTitle, S.resume, S.detailReset],
      absent: <String>[S.pause],
    );
  });

  testWidgets('abgelaufen', (WidgetTester tester) async {
    await check(
      tester,
      'sh-detail-timer-ended',
      shown: <String>['0:00', S.timerEnded, S.detailAgain],
      absent: <String>[S.detailReset],
    );
  });

  testWidgets('Zähler', (WidgetTester tester) async {
    await check(
      tester,
      'sh-detail-timer-count',
      shown: <String>[S.detailCount, '2 / 20', S.counterUndo, S.detailReset],
      absent: <String>[S.counterGoal, S.detailTimer],
    );
  });

  testWidgets('Zähler, Ziel erreicht', (WidgetTester tester) async {
    await check(
      tester,
      'sh-detail-timer-count-goal',
      shown: <String>['20 / 20', S.counterGoal],
    );
  });

  testWidgets('abgehakte Übung: Timer bleibt nutzbar, Hinweis bleibt', (
    WidgetTester tester,
  ) async {
    await check(
      tester,
      'sh-detail-timer-checked',
      shown: <String>['1:30', S.pause, S.exerciseCheckedHint],
      absent: <String>[S.exerciseRemove, S.exerciseSwap],
    );
  });
}
