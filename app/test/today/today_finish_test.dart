// „Fertig für heute“ im Backend-Modus (F2-4b2 B2-5; B2-A5, A14, A16, N1, N2):
// die echte `CuraApp` mit Sitzung und `FakePatientBackend`. Ziele erreichen die
// Tests über den Start der App (KONVENTIONEN 11).
import 'dart:async';

import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/display_settings.dart' as ds;
import 'package:curaone/state/backend_session.dart' show PlanWrite;
import 'package:curaone/state/display_controller.dart';
import 'package:curaone/ui/components/manny_bubble.dart';
import 'package:curaone/ui/components/probe_keys.dart';
import 'package:curaone/ui/today/finish_summary_sheet.dart';
import 'package:curaone/ui/today/today_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/app_harness.dart';
import '../support/backend_rig.dart';
import '../support/pump_app.dart';

void main() {
  late Rig r;

  Future<void> pumpToday(
    WidgetTester tester, {
    DisplayController? display,
    Size size = Viewports.phone,
    double textScale = 1,
  }) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.runAsync(() async {
      r = Rig();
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
  }

  DisplayController cards() =>
      DisplayController()..setTodayView(ds.TodayView.cards);

  Finder box(String name, {required bool checked}) =>
      find.bySemanticsLabel(S.exerciseCheckLabel(name, checked));

  /// Eine Aktion mit Schreibweg (Warteschlange braucht echte Zeit).
  Future<void> act(WidgetTester tester, Future<void> Function() tap) async {
    await tap();
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> check(WidgetTester tester, String name) =>
      act(tester, () => tester.tap(box(name, checked: false)));

  Future<void> uncheck(WidgetTester tester, String name) =>
      act(tester, () => tester.tap(box(name, checked: true)));

  Finder secondary() => find.bySemanticsLabel(S.finishedTodayEarlyLabel(1));
  Finder primary() => find.byKey(ProbeKeys.primary);
  Finder finishPrimary() =>
      find.descendant(of: primary(), matching: find.text(S.finishedToday));

  Future<void> closeSheet(WidgetTester tester) async {
    await tester.tap(find.text(S.summaryClose));
    await tester.pumpAndSettle();
    expect(find.byType(FinishSummarySheet), findsNothing);
  }

  group('Knöpfe nach Zustand (B2-A5)', () {
    testWidgets('ohne Haken: weder Primär- noch Sekundärknopf, keine Leiste', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      expect(find.text(S.finishedToday), findsNothing);
      expect(secondary(), findsNothing);
      expect(finishPrimary(), findsNothing);
      expect(find.text(S.trainingStart), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('ein Haken von zwei: Sekundärknopf (48 dp), kein Primärknopf, '
        'Leiste fehlt', (WidgetTester tester) async {
      await pumpToday(tester);
      await check(tester, 'Übung a');
      await tester.ensureVisible(secondary());
      await tester.pumpAndSettle();
      expect(secondary(), findsOneWidget);
      expect(finishPrimary(), findsNothing);
      expect(finishPrimary(), findsNothing);
      expect(find.text(S.trainingStart), findsOneWidget);
      expect(tester.getSize(secondary()).height, greaterThanOrEqualTo(48));
      // Hinweis „Öffnet die Zusammenfassung“ für den Screenreader.
      final SemanticsNode node = tester.getSemantics(secondary());
      expect(node.hint, S.finishedTodayHint);
      expect(r.controller.state.day.done, isFalse);
      await disposeApp(tester);
    });

    testWidgets('alle abgehakt: Primärknopf (56 dp) in der Leiste, kein '
        'Sekundärknopf', (WidgetTester tester) async {
      await pumpToday(tester);
      await check(tester, 'Übung a');
      await check(tester, 'Übung b');
      expect(find.byKey(ProbeKeys.primaryRow), findsOneWidget);
      expect(primary(), findsOneWidget);
      expect(find.text(S.finishedToday), findsOneWidget);
      expect(tester.getSize(primary()).height, 56);
      expect(secondary(), findsNothing);
      expect(
        tester.getSemantics(find.bySemanticsLabel(S.finishedToday)).hint,
        S.finishedTodayHint,
      );
      await disposeApp(tester);
    });

    testWidgets('Haken zurück: Knopf verschwindet wieder', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await check(tester, 'Übung a');
      await check(tester, 'Übung b');
      await uncheck(tester, 'Übung b');
      expect(finishPrimary(), findsNothing);
      expect(secondary(), findsOneWidget);
      await uncheck(tester, 'Übung a');
      expect(secondary(), findsNothing);
      expect(finishPrimary(), findsNothing);
      expect(find.text(S.trainingStart), findsOneWidget);
      await disposeApp(tester);
    });
  });

  group('Abschluss und Zusammenfassung (B2-A5, A14, A16)', () {
    testWidgets('Primärknopf: Zusammenfassung ohne Rückfrage, danach „Heute '
        'erledigt“, Feier-Blase, Fokus am ersten Kästchen', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await check(tester, 'Übung a');
      await check(tester, 'Übung b');
      final int streak = r.controller.state.streak.count;
      final int outbox = r.session.sender.outbox.length;
      expect(find.byType(MannyBubble), findsNothing);

      await act(tester, () => tester.tap(primary()));
      // Genau eine Zusammenfassung, keine Rückfrage.
      expect(find.byType(FinishSummarySheet), findsOneWidget);
      expect(find.text(S.trainingDone), findsWidgets);
      expect(find.text(S.summaryDone(2, 2)), findsOneWidget);
      expect(find.text(S.summaryStreak(streak)), findsOneWidget);
      // Titel „Heute erledigt“ (kein eigener Titel), Wochenziel als
      // Momentaufnahme unter der Streak-Zeile.
      expect(
        find.descendant(
          of: find.byType(FinishSummarySheet),
          matching: find.text(S.trainingDone),
        ),
        findsWidgets,
      );
      final Finder goal = find.descendant(
        of: find.byType(FinishSummarySheet),
        matching: find.textContaining('Wochenziel'),
      );
      expect(goal, findsOneWidget);
      expect(
        tester.widget<Text>(goal).data,
        matches(RegExp(r'^Wochenziel · \d von 4 Trainings$')),
      );
      expect(
        tester.getTopLeft(goal).dy,
        greaterThan(tester.getTopLeft(find.text(S.summaryStreak(streak))).dy),
      );
      expect(r.controller.state.day.done, isTrue);
      // Der Abschluss schreibt nichts zum Server.
      expect(r.session.sender.outbox.length, outbox);

      await closeSheet(tester);
      expect(finishPrimary(), findsNothing);
      expect(find.text(S.finishedToday), findsNothing);
      expect(find.text(S.trainingDone), findsWidgets);
      // Streak und Einheit ändern sich mit dem Abschluss nicht (N1).
      expect(r.controller.state.streak.count, streak);
      // Nur die Feier-Blase (B2-A14), Manny feiernd.
      expect(find.byType(MannyBubble), findsOneWidget);
      // Fokus am ersten Abhakfeld.
      final BuildContext? focus = FocusManager.instance.primaryFocus?.context;
      expect(focus, isNotNull);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('exercise:a')),
          matching: find.byElementPredicate((Element e) => identical(e, focus)),
        ),
        findsOneWidget,
      );
      await disposeApp(tester);
    });

    testWidgets('nach der Zusammenfassung wird „Heute erledigt“ angesagt '
        '(R-MINOR 4)', (WidgetTester tester) async {
      await pumpToday(tester);
      await check(tester, 'Übung a');
      await check(tester, 'Übung b');
      await act(tester, () => tester.tap(primary()));
      expect(find.byType(FinishSummarySheet), findsOneWidget);
      tester.takeAnnouncements();
      await closeSheet(tester);
      final List<String> said = <String>[
        for (final a in tester.takeAnnouncements()) a.message,
      ];
      expect(said, contains(S.trainingDone));
      await disposeApp(tester);
    });

    testWidgets('Sekundärknopf: dieselbe Zusammenfassung mit „1 von 2“; die '
        'offene Übung bleibt offen', (WidgetTester tester) async {
      await pumpToday(tester);
      await check(tester, 'Übung a');
      await tester.ensureVisible(secondary());
      await tester.pumpAndSettle();
      await act(tester, () => tester.tap(secondary()));
      expect(find.byType(FinishSummarySheet), findsOneWidget);
      expect(find.text(S.summaryDone(1, 2)), findsOneWidget);
      // Bei „1 von 2“ steht nichts von „teilweise“ oder „unvollständig“.
      expect(find.textContaining('teilweise'), findsNothing);
      expect(find.textContaining('unvollständig'), findsNothing);
      expect(r.controller.state.day.done, isTrue);
      expect(r.controller.state.day.checked, <String>['a']);

      await closeSheet(tester);
      expect(secondary(), findsNothing);
      expect(box('Übung b', checked: false), findsOneWidget);
      expect(find.text(S.trainingDone), findsWidgets);
      await disposeApp(tester);
    });

    testWidgets('Doppeltipp öffnet nur eine Zusammenfassung', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await check(tester, 'Übung a');
      await check(tester, 'Übung b');
      await tester.tap(primary());
      await tester.tap(primary(), warnIfMissed: false);
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(FinishSummarySheet), findsOneWidget);
      await closeSheet(tester);
      expect(find.byType(FinishSummarySheet), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('Haken zurück nach dem Abschluss öffnet den Tag wieder (N2)', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await check(tester, 'Übung a');
      await check(tester, 'Übung b');
      await act(tester, () => tester.tap(primary()));
      await closeSheet(tester);
      expect(r.controller.state.day.done, isTrue);

      await uncheck(tester, 'Übung b');
      expect(r.controller.state.day.done, isFalse);
      expect(find.text(S.trainingDone), findsNothing);
      expect(secondary(), findsOneWidget);
      expect(find.text(S.countOfTotal(1, 2)), findsOneWidget);
      // Erneut abschließen ist möglich.
      await check(tester, 'Übung b');
      expect(primary(), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Tor zu: kein Abschluss, keine Zusammenfassung', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await check(tester, 'Übung a');
      await tester.ensureVisible(secondary());
      await tester.pumpAndSettle();
      // Während „Alles löschen“ läuft, ist das Tor zu.
      await tester.runAsync(() async {
        r.backend.deleteGate = Completer<void>();
        // ignore: unawaited_futures
        r.controller.deleteAll();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      expect(r.session.canWrite, isFalse);
      late PlanWrite direct;
      await tester.runAsync(() async => direct = await r.session.finishToday());
      expect(direct, PlanWrite.blocked);
      final Finder button = secondary();
      if (button.evaluate().isNotEmpty) {
        await tester.tap(button, warnIfMissed: false);
        await tester.pump();
      }
      expect(find.byType(FinishSummarySheet), findsNothing);
      expect(r.controller.state.day.done, isFalse);
      await tester.runAsync(() async {
        r.backend.deleteGate!.complete();
        await r.controller.idle;
      });
    });
  });

  group('Heute D und große Schrift', () {
    testWidgets('Heute D: Sekundärknopf am Listenende, Primärknopf nach dem '
        'letzten Haken, dieselbe Zusammenfassung', (WidgetTester tester) async {
      await pumpToday(tester, display: cards());
      await check(tester, 'Übung a');
      expect(secondary(), findsOneWidget);
      // Das Kästchen von b liegt unter der Navigationsleiste: hochscrollen.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      await check(tester, 'Übung b');
      expect(secondary(), findsNothing);
      expect(find.byKey(ProbeKeys.primaryRow), findsNothing);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.text(S.finishedToday), findsOneWidget);
      await act(tester, () => tester.tap(find.text(S.finishedToday)));
      expect(find.text(S.summaryDone(2, 2)), findsOneWidget);
      await closeSheet(tester);
      expect(find.text(S.finishedToday), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('200 % Schrift, 320 dp: Primärknopf läuft im Inhalt mit', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester, size: const Size(320, 640), textScale: 2);
      await tester.ensureVisible(box('Übung a', checked: false));
      await check(tester, 'Übung a');
      await tester.ensureVisible(box('Übung b', checked: false));
      await check(tester, 'Übung b');
      expect(find.byKey(ProbeKeys.primaryRow), findsNothing);
      await tester.ensureVisible(find.text(S.finishedToday));
      await tester.pumpAndSettle();
      await act(tester, () => tester.tap(find.text(S.finishedToday)));
      expect(find.byType(FinishSummarySheet), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeSheet(tester);
      await disposeApp(tester);
    });
  });
}
