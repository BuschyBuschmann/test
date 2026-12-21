// Heute im Backend-Modus (F2-4b2 B2-4; B2-A1, A2 (Oberfläche), A3, A5, A8, A9,
// A10, A11, A13 (Backend-Anteil), A15 (Oberfläche)): die echte `CuraApp` mit
// Sitzung und `FakePatientBackend`. Ziele erreichen die Tests über die
// Navigationsleiste oder den Start der App (KONVENTIONEN 11).
import 'dart:async';

import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/display_settings.dart' as ds;
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:curaone/state/display_controller.dart';
import 'package:curaone/ui/components/notice_card.dart';
import 'package:curaone/ui/components/plan_pending_card.dart';
import 'package:curaone/ui/components/probe_keys.dart';
import 'package:curaone/ui/components/segment_bar.dart';
import 'package:curaone/ui/components/stale_notice.dart';
import 'package:curaone/ui/components/sync_notice.dart';
import 'package:curaone/ui/path/schedule/day_box.dart';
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

Framework _with(
  Framework f, {
  Plan? plan,
  bool noPlan = false,
  List<Appointment>? appointments,
}) => Framework(
  patient: f.patient,
  injury: f.injury,
  plan: noPlan ? null : (plan ?? f.plan),
  exercises: f.exercises,
  treaters: f.treaters,
  appointments: appointments ?? f.appointments,
  history: f.history,
);

void main() {
  late Rig r;

  /// Gebunden, App neu gestartet, Plan geladen; die App steht auf Heute.
  Future<void> pumpToday(
    WidgetTester tester, {
    Framework? fw,
    DisplayController? display,
    Size size = Viewports.phone,
    double textScale = 1,
    Future<void> Function()? before,
  }) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.runAsync(() async {
      r = Rig(fw: fw);
      await r.bind();
      await r.controller.idle;
      await r.restart();
      if (before != null) await before();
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
  }

  DisplayController cards() =>
      DisplayController()..setTodayView(ds.TodayView.cards);

  Finder box(String name, {required bool checked}) =>
      find.bySemanticsLabel(S.exerciseCheckLabel(name, checked));

  /// Tippt ein Kästchen; der Schreibweg der Sitzung (Warteschlange) braucht
  /// echte Zeit, daher läuft er in `runAsync` zu Ende.
  Future<void> tapCheck(
    WidgetTester tester,
    String name, {
    required bool checked,
  }) async {
    await tester.ensureVisible(box(name, checked: checked));
    await tester.pumpAndSettle();
    await tester.tap(box(name, checked: checked));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  void expectNoDemoElements() {
    expect(find.text(S.trainingLog), findsNothing);
    expect(find.text(S.customAdd), findsNothing);
    expect(find.text(S.samplePathLabel), findsNothing);
    expect(find.text(S.newDaySnackbar), findsNothing);
  }

  group('Liste und Abhaken (B2-A1, A2)', () {
    testWidgets('Heute A: Zeilen aus dem Plan mit Kästchen, „0 von 2“, keine '
        'Demo-Elemente', (WidgetTester tester) async {
      await pumpToday(tester);
      expect(find.text('Übung a'), findsOneWidget);
      expect(find.text('Übung b'), findsOneWidget);
      // Position c ist noch nicht freigegeben, d gehört zur nächsten Phase.
      expect(find.text('Übung c'), findsNothing);
      expect(find.text('Übung d'), findsNothing);
      expect(find.text(S.countOfTotal(0, 2)), findsOneWidget);
      expect(find.byType(DayBox), findsNWidgets(2));
      expect(box('Übung a', checked: false), findsOneWidget);
      expect(box('Übung b', checked: false), findsOneWidget);
      // Treffer mindestens 48 dp.
      for (final Element e in find.byType(DayBox).evaluate()) {
        final Size size = tester.getSize(find.byWidget(e.widget));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }
      // Kein Demo-Programm, keine Beispieltermine, keine Leiste ohne Funktion.
      expectNoDemoElements();
      expect(find.text(S.finishedToday), findsNothing);
      expect(find.text(S.trainingStart), findsOneWidget);
      expect(find.text(S.noAppointments), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Tipp hakt ab und nimmt zurück; „N von M“, Streak und '
        'Einheit folgen dem Haken', (WidgetTester tester) async {
      await pumpToday(tester);
      final int streak0 = r.controller.state.streak.count;
      final int units0 = r.controller.state.path.completedUnitIds.length;

      await tester.tap(box('Übung a', checked: false));
      await tester.pumpAndSettle();
      expect(r.controller.state.day.checked, <String>['a']);
      expect(find.text(S.countOfTotal(1, 2)), findsOneWidget);
      expect(box('Übung a', checked: true), findsOneWidget);
      expect(box('Übung b', checked: false), findsOneWidget);
      expect(r.controller.state.streak.count, streak0 + 1);
      expect(r.controller.state.path.completedUnitIds.length, units0 + 1);

      await tester.tap(box('Übung b', checked: false));
      await tester.pumpAndSettle();
      expect(find.text(S.countOfTotal(2, 2)), findsOneWidget);
      // Der zweite Haken zählt weder Streak noch Einheit noch einmal.
      expect(r.controller.state.streak.count, streak0 + 1);

      await tester.tap(box('Übung b', checked: true));
      await tester.pumpAndSettle();
      await tester.tap(box('Übung a', checked: true));
      await tester.pumpAndSettle();
      expect(find.text(S.countOfTotal(0, 2)), findsOneWidget);
      expect(r.controller.state.day.checked, isEmpty);
      expect(r.controller.state.streak.count, streak0);
      expect(r.controller.state.path.completedUnitIds.length, units0);
      await disposeApp(tester);
    });

    testWidgets('Der Fokus bleibt nach dem Haken am Kästchen', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await tester.tap(box('Übung a', checked: false));
      await tester.pumpAndSettle();
      final Finder dayBox = find.descendant(
        of: find.byKey(const ValueKey<String>('exercise:a')),
        matching: find.byType(DayBox),
      );
      final Element target = dayBox.evaluate().first;
      final BuildContext? focus = FocusManager.instance.primaryFocus?.context;
      // Nach einem Tipp ohne Tastatur trägt das Feld ggf. keinen Fokus; sein
      // Knoten darf aber nicht verloren gehen: Wiederholung funktioniert.
      expect(target.mounted, isTrue);
      expect(focus == null || focus.mounted, isTrue);
      await tester.tap(box('Übung a', checked: true));
      await tester.pumpAndSettle();
      expect(r.controller.state.day.checked, isEmpty);
      await disposeApp(tester);
    });

    testWidgets('Heute D: Segmente der Karte zählen die Haken, Liste mit '
        'Kästchen, ohne „Training eintragen“', (WidgetTester tester) async {
      await pumpToday(tester, display: cards());
      expect(find.text(S.trainingLog), findsNothing);
      expect(find.text(S.customAdd), findsNothing);
      expect(find.text(S.countOfTotal(0, 2)), findsOneWidget);
      SegmentBar cardBar() => tester.widget<SegmentBar>(
        find.byWidgetPredicate(
          (Widget w) => w is SegmentBar && w.tone == SegmentBarTone.lead,
        ),
      );
      expect(cardBar().count, 2);
      expect(cardBar().filled, 0);

      await tester.ensureVisible(box('Übung a', checked: false));
      await tester.pumpAndSettle();
      await tester.tap(box('Übung a', checked: false));
      await tester.pumpAndSettle();
      expect(cardBar().filled, 1);
      expect(find.text(S.countOfTotal(1, 2)), findsOneWidget);
      expectNoDemoElements();
      await disposeApp(tester);
    });

    testWidgets('Zeilen mit Tipp nur in Heute D: Auswahl der Karte', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester, display: cards());
      final Iterable<ExerciseRow> rows = tester.widgetList<ExerciseRow>(
        find.byType(ExerciseRow),
      );
      expect(rows.length, 2);
      for (final ExerciseRow row in rows) {
        expect(row.check, isNotNull);
        expect(row.onPressed, isNotNull);
      }
      await disposeApp(tester);
    });

    testWidgets('große Schrift (200 %) und 320 dp: Zeilen und Kästchen '
        'bedienbar', (WidgetTester tester) async {
      await pumpToday(tester, size: const Size(320, 640), textScale: 2);
      await tester.ensureVisible(box('Übung a', checked: false));
      await tester.pumpAndSettle();
      await tester.tap(box('Übung a', checked: false));
      await tester.pumpAndSettle();
      expect(r.controller.state.day.checked, <String>['a']);
      expect(tester.takeException(), isNull);
      await disposeApp(tester);
    });
  });

  group('Zustände (B2-A5, A8, A9)', () {
    testWidgets('Plan ohne Phasen: Kopf „Heute“ und Karte, kein Knopf zum '
        'Abschluss, kein Demo', (WidgetTester tester) async {
      await pumpToday(
        tester,
        fw: _with(
          sampleFramework(),
          plan: plan(phases: <Phase>[], items: <PlanItem>[]),
        ),
      );
      expect(find.byType(PlanPendingCard), findsOneWidget);
      expect(find.text(S.planPendingTitle), findsOneWidget);
      expect(find.text(S.todayTitle), findsWidgets);
      expect(find.byType(DayBox), findsNothing);
      expect(find.text(S.finishedToday), findsNothing);
      expectNoDemoElements();
      await disposeApp(tester);
    });

    testWidgets('Plan ohne Freigegebenes für heute: „Heute noch nichts '
        'geplant.“ ohne „Eigene Übung“', (WidgetTester tester) async {
      await pumpToday(
        tester,
        fw: _with(
          sampleFramework(),
          plan: plan(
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
      expect(find.byType(DayBox), findsNothing);
      expect(find.text(S.customAdd), findsNothing);
      expect(find.text(S.emptyExercises), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('Heute D ohne Freigegebenes: dieselbe Zeile', (
      WidgetTester tester,
    ) async {
      await pumpToday(
        tester,
        display: cards(),
        fw: _with(
          sampleFramework(),
          plan: plan(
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
      expect(find.text(S.customAdd), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('Zwischenspeicher: „Nicht aktuell“ unter dem Kopf, Inhalt '
        'sofort sichtbar', (WidgetTester tester) async {
      await pumpToday(
        tester,
        before: () async {
          r.backend.fetchFrameworkError = const BackendFailure(
            FailureKind.unreachable,
          );
          await r.session.start();
          await r.session.ensureFramework();
        },
      );
      expect(r.session.frameworkStale, isTrue);
      expect(find.byType(StaleNotice), findsOneWidget);
      expect(find.text(S.staleBody), findsOneWidget);
      expect(find.text('Übung a'), findsOneWidget);
      expect(find.text(S.refresh), findsOneWidget);
      await disposeApp(tester);
    });
  });

  group('Reihenfolge von Hinweisen und Liste (F1)', () {
    /// „Nicht aktuell“ und „Eintrag nicht gesendet“ zugleich, ein Haken.
    Future<void> staleAndUnsent(
      WidgetTester tester, {
      DisplayController? display,
    }) async {
      await pumpToday(
        tester,
        display: display,
        size: const Size(390, 1600),
        before: () async {
          r.backend.fetchFrameworkError = const BackendFailure(
            FailureKind.unreachable,
          );
          await r.session.start();
          await r.session.ensureFramework();
        },
      );
      r.backend.scriptedFailures.add(
        const BackendFailure(
          FailureKind.rejected,
          sqlState: '22023',
          message: 'invalid_local_day',
        ),
      );
      await tapCheck(tester, 'Übung a', checked: false);
      await tester.runAsync(() async {
        await r.session.sender.drain();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(find.byType(StaleNotice), findsOneWidget);
      expect(find.byType(SyncNotice), findsOneWidget);
    }

    double y(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

    Finder row(String id) => find.byKey(ValueKey<String>('exercise:$id'));

    testWidgets('Heute A: Nicht aktuell oben, dann die Zeile „Übungen“ '
        'direkt über der Liste, die Sendekarte hinter der Liste', (
      WidgetTester tester,
    ) async {
      await staleAndUnsent(tester);
      final double stale = y(tester, find.byType(StaleNotice));
      final double heading = y(tester, find.text(S.countOfTotal(1, 2)));
      final double rowA = y(tester, row('a'));
      final double rowB = y(tester, row('b'));
      final double sync = y(tester, find.byType(SyncNotice));
      final double dates = y(tester, find.text(S.noAppointments));
      expect(stale, lessThan(heading));
      expect(heading, lessThan(rowA));
      // Zwischen Überschrift und Liste steht nur die Zeitwahl, keine Karte.
      expect(heading, greaterThan(stale + 40));
      expect(rowA, lessThan(rowB));
      expect(rowB, lessThan(sync));
      expect(sync, lessThan(dates));
      await disposeApp(tester);
    });

    testWidgets('Heute A ohne Hinweis „Nicht aktuell“: die Zeile „Übungen“ '
        'steht neben Manny, die Sendekarte hinter der Liste', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester, size: const Size(390, 1600));
      r.backend.scriptedFailures.add(
        const BackendFailure(
          FailureKind.rejected,
          sqlState: '22023',
          message: 'invalid_local_day',
        ),
      );
      await tapCheck(tester, 'Übung a', checked: false);
      await tester.runAsync(() async {
        await r.session.sender.drain();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(find.byType(StaleNotice), findsNothing);
      final double heading = y(tester, find.text(S.countOfTotal(1, 2)));
      expect(heading, lessThan(y(tester, row('a'))));
      expect(
        y(tester, find.byType(SyncNotice)),
        greaterThan(y(tester, row('b'))),
      );
      expect(
        y(tester, find.byType(SyncNotice)),
        lessThan(y(tester, find.text(S.noAppointments))),
      );
      await disposeApp(tester);
    });

    testWidgets('Heute D: Nicht aktuell oben, die Sendekarte hinter der Liste '
        'und vor „Termine“', (WidgetTester tester) async {
      await staleAndUnsent(tester, display: cards());
      final double stale = y(tester, find.byType(StaleNotice));
      final double heading = y(tester, find.text(S.allExercises));
      final double rowB = y(tester, row('b'));
      final double sync = y(tester, find.byType(SyncNotice));
      final double dates = y(tester, find.text(S.noAppointments));
      expect(stale, lessThan(heading));
      expect(heading, lessThan(y(tester, row('a'))));
      expect(rowB, lessThan(sync));
      expect(sync, lessThan(dates));
      await disposeApp(tester);
    });

    testWidgets(
      'Plan ohne Phasen (A5): der Text spricht von „heute“, nicht vom Pfad',
      (WidgetTester tester) async {
        await pumpToday(
          tester,
          fw: _with(
            sampleFramework(),
            plan: plan(phases: <Phase>[], items: <PlanItem>[]),
          ),
        );
        expect(find.byType(PlanPendingCard), findsOneWidget);
        // Text für Heute, nicht der des Pfads.
        expect(find.text(S.planPendingBodyToday), findsOneWidget);
        expect(find.text(S.planPendingBody), findsNothing);
        await disposeApp(tester);
      },
    );
  });

  group('Termine lesend (N8)', () {
    testWidgets('Termin des Tages aus der Akte, ohne „Beispiel“', (
      WidgetTester tester,
    ) async {
      await pumpToday(
        tester,
        fw: _with(
          sampleFramework(),
          appointments: <Appointment>[
            Appointment(
              id: 'ap-today',
              startsAt: DateTime(2026, 10, 7, 16, 30),
              title: 'Kontrolle',
              author: AppointmentAuthor.physio,
            ),
            Appointment(
              id: 'ap-later',
              startsAt: DateTime(2026, 10, 9, 8),
              title: 'Später',
              author: AppointmentAuthor.physio,
            ),
          ],
        ),
      );
      await tester.scrollUntilVisible(
        find.text('Kontrolle'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Kontrolle'), findsOneWidget);
      expect(find.text('16:30'), findsOneWidget);
      expect(find.text('Später'), findsNothing);
      expect(find.textContaining('Beispiel'), findsNothing);
      expect(find.text(S.noAppointments), findsNothing);
      await disposeApp(tester);
    });
  });

  group('Nicht gesendet (B2-A11)', () {
    /// Ein Haken, dessen Session der Server ablehnt: gehaltene Einträge.
    Future<void> blockedEntries(WidgetTester tester) async {
      await pumpToday(tester);
      r.backend.scriptedFailures.add(
        const BackendFailure(
          FailureKind.rejected,
          sqlState: '42501',
          message: 'foreign_plan',
        ),
      );
      await tapCheck(tester, 'Übung a', checked: false);
      await tester.runAsync(() async {
        await r.session.sender.drain();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
    }

    testWidgets('Karte mit Text für N Einträge, ohne Details; X blendet '
        'lokal aus, ein neuer Eintrag bringt sie zurück', (
      WidgetTester tester,
    ) async {
      await blockedEntries(tester);
      final int n = r.session.deferredCount + r.session.blockedCount;
      expect(n, greaterThanOrEqualTo(1));
      expect(find.byType(SyncNotice), findsOneWidget);
      expect(find.text(S.syncNoticeTitle(n)), findsOneWidget);
      expect(find.text(S.syncNoticeBody(n)), findsOneWidget);
      expect(find.text(S.syncRetry), findsOneWidget);
      // Keine Details oder Werte.
      expect(find.textContaining('foreign_plan'), findsNothing);
      expect(find.textContaining('42501'), findsNothing);

      await tester.ensureVisible(find.byTooltip(S.syncDismiss));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(S.syncDismiss));
      await tester.pumpAndSettle();
      expect(find.byType(SyncNotice), findsNothing);
      // Nur im Arbeitsspeicher: Der Eintrag bleibt in der Warteschlange.
      expect(r.session.deferredCount + r.session.blockedCount, n);

      // Ein weiterer Eintrag lässt sie wiederkehren.
      r.backend.scriptedFailures.add(
        const BackendFailure(
          FailureKind.rejected,
          sqlState: '42501',
          message: 'foreign_plan',
        ),
      );
      await tapCheck(tester, 'Übung b', checked: false);
      await tester.runAsync(() async {
        await r.session.sender.drain();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(r.session.deferredCount + r.session.blockedCount, greaterThan(n));
      expect(find.byType(SyncNotice), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('X bei 3, Zahl sinkt auf 1, dann ein neuer Eintrag: die Karte '
        'kehrt zurück (R-MINOR 3)', (WidgetTester tester) async {
      await pumpToday(tester);
      Future<void> failingTap(
        String name, {
        required bool checked,
        String sqlState = '22023',
        String message = 'invalid_local_day',
      }) async {
        r.backend.scriptedFailures.add(
          BackendFailure(
            FailureKind.rejected,
            sqlState: sqlState,
            message: message,
          ),
        );
        await tapCheck(tester, name, checked: checked);
        await tester.runAsync(() async {
          await r.session.sender.drain();
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pumpAndSettle();
      }

      int unsent() => r.session.deferredCount + r.session.blockedCount;
      await failingTap('Übung a', checked: false);
      await failingTap('Übung b', checked: false);
      final int atDismiss = unsent();
      expect(atDismiss, greaterThanOrEqualTo(3));
      await tester.ensureVisible(find.byTooltip(S.syncDismiss));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip(S.syncDismiss));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(S.syncDismiss));
      await tester.pumpAndSettle();
      expect(find.byType(SyncNotice), findsNothing);

      // Die zurückgestellten Einträge gehen jetzt durch: es bleibt weniger
      // als beim Ausblenden (der gehaltene bleibt).
      // (Wie „Nochmal senden“: im Takt der Oberfläche anstoßen, die
      // Warteschlange braucht echte Zeit.)
      // Beim Wiederholen scheitert nur das zweite Ergebnis erneut.
      int results = 0;
      r.backend.onSend = (OutboxEntry e) async {
        if (e.kind == OutboxKind.exerciseResultInsert && ++results == 2) {
          throw const BackendFailure(
            FailureKind.rejected,
            sqlState: '22023',
            message: 'invalid_local_day',
          );
        }
      };
      unawaited(r.session.drainNow(retryDeferred: true));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      r.backend.onSend = null;
      final int lowered = unsent();
      expect(lowered, lessThan(atDismiss));
      expect(lowered, greaterThan(0));
      expect(find.byType(SyncNotice), findsNothing);

      // Ein neuer Eintrag über der gesunkenen Zahl: die Karte kehrt zurück,
      // obwohl die Zahl die beim Ausblenden noch nicht wieder erreicht.
      r.backend.scriptedFailures.add(
        const BackendFailure(
          FailureKind.rejected,
          sqlState: '22023',
          message: 'invalid_local_day',
        ),
      );
      await tester.runAsync(() async {
        await r.session.sender.enqueue(
          questionEntry(
            entryId: 'new-q',
            now: DateTime.utc(2026, 10, 7),
            questionId: 'q-new',
            text: 'Frage',
          ),
        );
        await r.session.sender.drain();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(unsent(), lowered + 1);
      expect(unsent(), lessThanOrEqualTo(atDismiss));
      expect(find.byType(SyncNotice), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('„Nochmal senden“ stößt `drainNow(retryDeferred)` an; '
        'Erfolg: Karte weg, Ansage „Gesendet.“', (WidgetTester tester) async {
      await pumpToday(tester);
      r.backend.scriptedFailures.add(
        const BackendFailure(
          FailureKind.rejected,
          sqlState: '22023',
          message: 'invalid_local_day',
        ),
      );
      await tapCheck(tester, 'Übung a', checked: false);
      await tester.runAsync(() async {
        await r.session.sender.drain();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(r.session.deferredCount, greaterThanOrEqualTo(1));
      expect(find.byType(SyncNotice), findsOneWidget);

      tester.takeAnnouncements();
      // Die Karte steht hinter der Liste: erst in den Blick scrollen.
      await tester.ensureVisible(find.byKey(ProbeKeys.syncRetry));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ProbeKeys.syncRetry));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(r.session.deferredCount + r.session.blockedCount, 0);
      expect(find.byType(SyncNotice), findsNothing);
      final List<String> said = <String>[
        for (final a in tester.takeAnnouncements()) a.message,
      ];
      expect(said, contains(S.syncSentAnnouncement));
      await disposeApp(tester);
    });

    testWidgets('Treffer „Nochmal senden“ mindestens 48 dp, Notice-Art sync', (
      WidgetTester tester,
    ) async {
      await blockedEntries(tester);
      expect(
        tester.getSize(find.byKey(ProbeKeys.syncRetry)).height,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester
            .widget<NoticeCard>(
              find.descendant(
                of: find.byType(SyncNotice),
                matching: find.byType(NoticeCard),
              ),
            )
            .kind,
        NoticeKind.sync,
      );
      await disposeApp(tester);
    });
  });

  group('Tageswechsel (B2-A15)', () {
    testWidgets('neuer Tag: leere Haken, kein „Neuer Tag“-Hinweis, Plan wird '
        'neu geladen', (WidgetTester tester) async {
      await pumpToday(tester);
      await tester.tap(box('Übung a', checked: false));
      await tester.pumpAndSettle();
      expect(find.text(S.countOfTotal(1, 2)), findsOneWidget);
      final int loads = r.backend.calls
          .where((String c) => c == 'fetchFramework')
          .length;

      r.clock.advanceDays(1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(r.controller.state.day.checked, isEmpty);
      expect(find.text(S.countOfTotal(0, 2)), findsOneWidget);
      expect(find.text(S.newDaySnackbar), findsNothing);
      expect(
        r.backend.calls.where((String c) => c == 'fetchFramework').length,
        greaterThan(loads),
      );
      await disposeApp(tester);
    });
  });
}
