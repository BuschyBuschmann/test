// Übungsdetail, Tauschen und Entfernen im Backend-Modus (F2-4b2 B2-6;
// B2-A17): die echte `CuraApp` mit Sitzung und `FakePatientBackend`. Ziele
// erreichen die Tests über die Navigationsleiste bzw. den Start der App
// (KONVENTIONEN 11); Heute ist der Start-Tab.
import 'dart:async';

import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/display_settings.dart' as ds;
import 'package:curaone/logic/exercise_duration.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/plan_today_view.dart';
import 'package:curaone/state/display_controller.dart';
import 'package:curaone/ui/components/segmented.dart';
import 'package:curaone/ui/today/components/exercise_card.dart';
import 'package:curaone/ui/today/components/time_fields.dart';
import 'package:curaone/ui/today/components/exercise_detail_sheet.dart';
import 'package:curaone/ui/today/components/exercise_row.dart';
import 'package:curaone/ui/today/today_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/app_harness.dart';
import '../support/backend_rig.dart';
import '../support/framework_builders.dart';
import '../support/pump_app.dart';

const LocalDay d0 = LocalDay(2026, 10, 7);

final PlanItem itemA = item('a', position: 0, sets: 3, reps: 10);
final PlanItem itemE = item('e', position: 2, sets: 30);

/// Plan mit zwei Tausch-Kandidaten (e, f) hinter der Füllregel.
Framework swapFramework() => sampleFramework(
  plan0: plan(
    items: <PlanItem>[
      itemA,
      item('b', position: 1, durationSec: 30, sets: 2, pauseSec: 30),
      itemE,
      item('f', position: 3, sets: 30),
      item('d', phaseId: 'ph2', position: 4),
    ],
  ),
);

void main() {
  late Rig r;

  Future<void> pumpToday(
    WidgetTester tester, {
    Framework? fw,
    DisplayController? display,
    Size size = Viewports.phone,
    double textScale = 1,
  }) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.runAsync(() async {
      r = Rig(fw: fw ?? swapFramework());
      await r.bind();
      await r.controller.idle;
      await r.restart();
    });
    addTearDown(() => r.dispose());
    await pumpCura(
      tester,
      r.controller,
      session: r.session,
      display: display,
      size: size,
      textScale: textScale,
    );
    expect(find.byType(TodayScreen), findsOneWidget);
    r.backend.sent.clear();
  }

  Finder row(String id) => find.byKey(ValueKey<String>('exercise:$id'));

  Finder box(String name, {required bool checked}) =>
      find.bySemanticsLabel(S.exerciseCheckLabel(name, checked));

  Finder sheet() => find.byType(PlanExerciseDetailSheet);

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  /// Tipp auf die Zeile (auf den Namen, nicht auf das Kästchen).
  Future<void> openDetail(WidgetTester tester, String id, String name) =>
      tap(tester, find.descendant(of: row(id), matching: find.text(name)));

  Future<void> closeSheet(WidgetTester tester) =>
      tap(tester, find.byTooltip(S.close));

  /// Ende der Zeit: Snackbar-Takt läuft aus, der Test endet sauber.
  Future<void> closeLater(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 10));
    await disposeApp(tester);
  }

  void expectNothingSent() {
    expect(r.backend.sent, isEmpty);
    expect(r.session.sender.outbox.isEmpty, isTrue);
  }

  group('Detail aus dem Plan (B2-A17)', () {
    testWidgets('Heute A: Tipp auf die Zeile öffnet das Detail mit Name aus '
        '`Exercise`, Menge aus dem Plan, Tauschen und Entfernen', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      final ExerciseRow a = tester.widget<ExerciseRow>(row('a'));
      expect(a.onPressed, isNotNull);
      await openDetail(tester, 'a', 'Übung a');
      expect(sheet(), findsOneWidget);
      Finder inSheet(Finder f) => find.descendant(of: sheet(), matching: f);
      expect(inSheet(find.text('Übung a')), findsOneWidget);
      expect(
        inSheet(
          find.text(
            S.exerciseMeta(formatItemAmount(itemA), estimateItemMinutes(itemA)),
          ),
        ),
        findsOneWidget,
      );
      expect(inSheet(find.text(S.exerciseSwap)), findsOneWidget);
      expect(inSheet(find.text(S.exerciseRemove)), findsOneWidget);
      // Keine Demo-Elemente, kein Abhaken durch das Öffnen.
      expect(find.text(S.customAdd), findsNothing);
      expect(r.controller.state.day.checked, isEmpty);
      await closeSheet(tester);
      expect(sheet(), findsNothing);
      expectNothingSent();
      await disposeApp(tester);
    });

    testWidgets('Heute D: Tipp auf die Karte öffnet das Detail', (
      WidgetTester tester,
    ) async {
      await pumpToday(
        tester,
        display: DisplayController()..setTodayView(ds.TodayView.cards),
      );
      expect(
        tester.widget<ExerciseCard>(find.byType(ExerciseCard)).onOpenDetail,
        isNotNull,
      );
      await tap(
        tester,
        find.descendant(
          of: find.byType(ExerciseCard),
          matching: find.text('Übung a'),
        ),
      );
      expect(sheet(), findsOneWidget);
      expect(
        find.descendant(of: sheet(), matching: find.text(S.exerciseSwap)),
        findsOneWidget,
      );
      await closeSheet(tester);
      await disposeApp(tester);
    });

    testWidgets('ohne Kandidaten kein „Tauschen“', (WidgetTester tester) async {
      await pumpToday(tester, fw: sampleFramework());
      await openDetail(tester, 'a', 'Übung a');
      expect(find.text(S.exerciseSwap), findsNothing);
      expect(find.text(S.exerciseRemove), findsOneWidget);
      expect(find.text(S.exerciseCheckedHint), findsNothing);
      await closeSheet(tester);
      await disposeApp(tester);
    });

    testWidgets('abgehakte Übung: weder Tauschen noch Entfernen', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await tester.tap(box('Übung a', checked: false));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(r.controller.state.day.checked, <String>['a']);
      await openDetail(tester, 'a', 'Übung a');
      expect(sheet(), findsOneWidget);
      expect(find.text(S.exerciseSwap), findsNothing);
      expect(find.text(S.exerciseRemove), findsNothing);
      // Eine Zeile sagt, warum (ohne Aktion, ohne Punkt).
      expect(
        find.descendant(
          of: sheet(),
          matching: find.text(S.exerciseCheckedHint),
        ),
        findsOneWidget,
      );
      await closeSheet(tester);
      expect(r.controller.state.day.checked, <String>['a']);
      await disposeApp(tester);
    });
  });

  group('Heute D: Karte folgt dem ersten offenen Haken (UI-V3-26/-27)', () {
    Finder cardTitle(String name) => find.descendant(
      of: find.byType(ExerciseCard),
      matching: find.text(name),
    );

    Future<void> tick(WidgetTester tester, String name) async {
      await tester.ensureVisible(box(name, checked: false));
      await tester.pumpAndSettle();
      await tester.tap(box(name, checked: false));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('nach dem Haken zeigt die Karte die nächste offene Übung; '
        'nach „Vorige“ bleibt die Wahl des Nutzers', (
      WidgetTester tester,
    ) async {
      await pumpToday(
        tester,
        display: DisplayController()..setTodayView(ds.TodayView.cards),
      );
      expect(cardTitle('Übung a'), findsOneWidget);
      await tick(tester, 'Übung a');
      expect(r.controller.state.day.checked, <String>['a']);
      expect(cardTitle('Übung b'), findsOneWidget);
      expect(cardTitle('Übung a'), findsNothing);
      // Der Nutzer geht selbst zurück: die Karte bleibt dort.
      await tester.ensureVisible(find.text(S.prevExercise));
      await tap(tester, find.text(S.prevExercise));
      expect(cardTitle('Übung a'), findsOneWidget);
      await tick(tester, 'Übung b');
      expect(cardTitle('Übung a'), findsOneWidget);
      await closeLater(tester);
    });

    testWidgets('Haken zurücknehmen: die Karte springt auf die erste offene', (
      WidgetTester tester,
    ) async {
      await pumpToday(
        tester,
        display: DisplayController()..setTodayView(ds.TodayView.cards),
      );
      await tick(tester, 'Übung a');
      expect(cardTitle('Übung b'), findsOneWidget);
      await tester.tap(box('Übung a', checked: true));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(r.controller.state.day.checked, isEmpty);
      expect(cardTitle('Übung a'), findsOneWidget);
      await closeLater(tester);
    });
  });

  group('Heute D: Wahl der Karte und Markierung (Korrektur K3)', () {
    Finder cardTitle(String name) => find.descendant(
      of: find.byType(ExerciseCard),
      matching: find.text(name),
    );

    Future<void> tick(WidgetTester tester, String name) async {
      await tester.ensureVisible(box(name, checked: false));
      await tester.pump();
      await tester.tap(box(name, checked: false));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('neuer Tag: die Wahl des Nutzers verfällt, Karte startet bei '
        'der ersten offenen Übung', (WidgetTester tester) async {
      await pumpToday(
        tester,
        display: DisplayController()..setTodayView(ds.TodayView.cards),
      );
      await tester.ensureVisible(find.text(S.nextExercise));
      await tap(tester, find.text(S.nextExercise));
      expect(cardTitle('Übung b'), findsOneWidget);

      r.clock.set(DateTime(2026, 10, 8, 9));
      await openTab(tester, S.navPath);
      await openTab(tester, S.navToday);
      expect(r.controller.state.day.dayKey, d0.addDays(1));
      expect(cardTitle('Übung a'), findsOneWidget);
      expect(cardTitle('Übung b'), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('alle abgehakt, Tag offen: keine Zeile trägt „nächste“', (
      WidgetTester tester,
    ) async {
      await pumpToday(
        tester,
        display: DisplayController()..setTodayView(ds.TodayView.cards),
      );
      await tick(tester, 'Übung a');
      await tick(tester, 'Übung b');
      expect(r.controller.state.day.checked.length, 2);
      final List<ExerciseRow> rows = tester
          .widgetList<ExerciseRow>(find.byType(ExerciseRow))
          .toList();
      expect(rows, isNotEmpty);
      expect(rows.where((ExerciseRow x) => x.next), isEmpty);
      await closeLater(tester);
    });
  });

  group('Tauschen (B2-A17)', () {
    testWidgets('Sheet bleibt offen und zeigt die eingetauschte Übung; die '
        'Liste ersetzt an gleicher Stelle; Haken und Streak bleiben; Fokus '
        'auf der neuen Zeile', (WidgetTester tester) async {
      await pumpToday(tester);
      final int streak0 = r.controller.state.streak.count;
      await openDetail(tester, 'a', 'Übung a');
      await tap(tester, find.text(S.exerciseSwap));
      expect(sheet(), findsOneWidget);
      expect(
        find.descendant(of: sheet(), matching: find.text('Übung e')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: sheet(),
          matching: find.text(
            S.exerciseMeta(formatItemAmount(itemE), estimateItemMinutes(itemE)),
          ),
        ),
        findsOneWidget,
      );
      expect(r.controller.state.day.swapped, <String, String>{'a': 'e'});
      await closeSheet(tester);
      expect(row('a'), findsNothing);
      expect(row('e'), findsOneWidget);
      final List<ExerciseRow> rows = tester
          .widgetList<ExerciseRow>(find.byType(ExerciseRow))
          .toList();
      expect(
        <String>[for (final ExerciseRow x in rows) x.name],
        <String>['Übung e', 'Übung b'],
      );
      expect(find.text(S.countOfTotal(0, 2)), findsOneWidget);
      expect(r.controller.state.day.checked, isEmpty);
      expect(r.controller.state.streak.count, streak0);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'Übung e');
      expectNothingSent();
      await disposeApp(tester);
    });

    testWidgets('wiederholt: alle Kandidaten der Reihe nach, dann zurück', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await openDetail(tester, 'a', 'Übung a');
      Finder title(String n) =>
          find.descendant(of: sheet(), matching: find.text(n));
      await tap(tester, find.text(S.exerciseSwap));
      expect(title('Übung e'), findsOneWidget);
      await tap(tester, find.text(S.exerciseSwap));
      expect(title('Übung f'), findsOneWidget);
      await tap(tester, find.text(S.exerciseSwap));
      expect(title('Übung a'), findsOneWidget);
      expect(r.controller.state.day.swapped, isEmpty);
      await closeSheet(tester);
      await disposeApp(tester);
    });
  });

  group('Entfernen mit Rückgängig (B2-A17)', () {
    testWidgets('Sheet zu, „Entfernt“ mit Rückgängig, Fokus auf der '
        'nachrückenden Zeile; Rückgängig stellt die Zeile wieder her', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await openDetail(tester, 'a', 'Übung a');
      await tap(tester, find.text(S.exerciseRemove));
      expect(sheet(), findsNothing);
      expect(r.controller.state.day.removed, <String>['a']);
      expect(row('a'), findsNothing);
      expect(find.byType(ExerciseRow), findsOneWidget);
      expect(find.text(S.countOfTotal(0, 1)), findsOneWidget);
      expect(find.text(S.removedSnackbar), findsOneWidget);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'Übung b');

      await tap(tester, find.text(S.undo));
      expect(r.controller.state.day.removed, isEmpty);
      expect(row('a'), findsOneWidget);
      expect(find.byType(ExerciseRow), findsNWidgets(2));
      expectNothingSent();
      await closeLater(tester);
    });

    testWidgets('Haken und Streak bleiben beim Entfernen einer anderen Übung; '
        'alle abgehakt: „Fertig für heute“ erscheint', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await tester.tap(box('Übung b', checked: false));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      final int streak = r.controller.state.streak.count;
      expect(find.text(S.finishedToday), findsOneWidget, reason: 'Sekundär');

      await openDetail(tester, 'a', 'Übung a');
      await tap(tester, find.text(S.exerciseRemove));
      expect(r.controller.state.day.checked, <String>['b']);
      expect(r.controller.state.streak.count, streak);
      expect(find.text(S.countOfTotal(1, 1)), findsOneWidget);
      // Jetzt ist alles abgehakt: der Primärknopf steht (keiner zusätzlich).
      expect(find.text(S.finishedToday), findsOneWidget);
      await closeLater(tester);
    });

    for (final bool asCards in <bool>[false, true]) {
      testWidgets(
        'alle offenen Übungen entfernt (${asCards ? 'Heute D' : 'Heute A'}): '
        'eigener Text, Fokus auf dem Hinweis, keine Zeitwahl, Rückgängig '
        'erreichbar (R-MINOR 6, F5)',
        (WidgetTester tester) async {
          await pumpToday(
            tester,
            display: asCards
                ? (DisplayController()..setTodayView(ds.TodayView.cards))
                : null,
          );
          expect(
            find.byType(asCards ? TimeFields : Segmented<int>),
            findsOneWidget,
          );
          Future<void> removeShown(String name, String id) async {
            if (asCards) {
              await tap(
                tester,
                find.descendant(
                  of: find.byType(ExerciseCard),
                  matching: find.text(name),
                ),
              );
            } else {
              await openDetail(tester, id, name);
            }
            await tap(tester, find.text(S.exerciseRemove));
          }

          await removeShown('Übung a', 'a');
          await removeShown('Übung b', 'b');
          expect(r.controller.state.day.removed, <String>['a', 'b']);
          expect(find.byType(ExerciseRow), findsNothing);
          // Ehrlicher Text, nicht „noch nichts geplant“.
          expect(find.text(S.todayAllRemoved), findsOneWidget);
          expect(find.text(S.todayNothingPlanned), findsNothing);
          expect(find.text(S.customAdd), findsNothing);
          // Die Zeitwahl hat nichts zu wählen.
          expect(
            find.byType(asCards ? TimeFields : Segmented<int>),
            findsNothing,
          );
          // Fokusziel: der Hinweis.
          expect(
            FocusManager.instance.primaryFocus?.debugLabel,
            'Alles entfernt',
          );
          // „Rückgängig“ in der Snackbar stellt die letzte Übung wieder her.
          expect(find.text(S.removedSnackbar), findsOneWidget);
          await tap(tester, find.text(S.undo));
          expect(find.text(S.todayAllRemoved), findsNothing);
          expect(row('b'), findsOneWidget);
          expect(
            find.byType(asCards ? TimeFields : Segmented<int>),
            findsOneWidget,
          );
          await closeLater(tester);
        },
      );
    }

    testWidgets('Plan ohne Freigegebenes bleibt „Heute noch nichts geplant.“ '
        '(kein „alles entfernt“)', (WidgetTester tester) async {
      await pumpToday(
        tester,
        fw: sampleFramework(
          plan0: plan(
            items: <PlanItem>[
              item(
                'c',
                position: 0,
                release: Release.prepared,
                releaseOn: const LocalDay(2026, 10, 20),
              ),
            ],
          ),
        ),
      );
      expect(find.text(S.todayNothingPlanned), findsOneWidget);
      expect(find.text(S.todayAllRemoved), findsNothing);
      expect(find.byType(Segmented<int>), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('Schreibtor zu (Neubindung läuft): Entfernen ändert nichts, '
        'keine Snackbar', (WidgetTester tester) async {
      await pumpToday(tester);
      await openDetail(tester, 'a', 'Übung a');
      r.backend.redeemGate = Completer<void>();
      late Future<Object?> redeeming;
      await tester.runAsync(() async {
        redeeming = r.session.redeem('ABCDE-FGHJK');
        await Future<void>.delayed(const Duration(milliseconds: 10));
      });
      expect(r.session.canWrite, isFalse);
      final Object before = r.controller.state;
      await tap(tester, find.text(S.exerciseRemove));
      expect(identical(r.controller.state, before), isTrue);
      expect(find.text(S.removedSnackbar), findsNothing);
      await tester.runAsync(() async {
        r.backend.redeemGate!.complete();
        await redeeming;
      });
      await disposeApp(tester);
    });
  });

  group('Tageswechsel (B2-A15)', () {
    testWidgets('neuer Tag: Liste wieder aus der Füllregel, Tausch verfallen', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await openDetail(tester, 'a', 'Übung a');
      await tap(tester, find.text(S.exerciseSwap));
      await closeSheet(tester);
      expect(row('e'), findsOneWidget);

      r.clock.set(DateTime(2026, 10, 8, 9));
      // Über die Leiste: Pfad und zurück zu Heute (Tageswechsel beim
      // Tabwechsel).
      await openTab(tester, S.navPath);
      await openTab(tester, S.navToday);
      expect(r.controller.state.day.dayKey, d0.addDays(1));
      expect(r.controller.state.day.swapped, isEmpty);
      expect(row('a'), findsOneWidget);
      expect(row('e'), findsNothing);
      await disposeApp(tester);
    });
  });
}
