// `StartGate` im Backend-Modus (F2-4a1): Zweige nicht gebunden / gebunden,
// Laden, Fehler, „nicht aktuell“, unterbrochene Löschung, gelöste Bindung.
// Nie Onboarding, nie Home mit Beispielpfad (Review F2-3b-R MINOR-2).
import 'package:curaone/data/account_deleter.dart';
import 'package:curaone/data/state_store.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/state/session_sources.dart';
import 'package:curaone/ui/components/bottom_nav.dart';
import 'package:curaone/ui/components/stale_notice.dart';
import 'package:curaone/ui/home/home_shell.dart';
import 'package:curaone/ui/today/today_screen.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/app_harness.dart';
import '../support/backend_rig.dart';

void main() {
  late Rig r;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    r = Rig();
    addTearDown(() => r.dispose());
  });

  Future<void> pump(WidgetTester tester, {bool settle = true}) =>
      pumpCura(tester, r.controller, session: r.session, settle: settle);

  /// Die App war gebunden und wird neu gestartet (Zustand im Speicher).
  Future<void> boundAndRestarted(WidgetTester tester) async {
    await tester.runAsync(() async {
      await r.bind();
      await r.controller.idle;
      await r.restart();
    });
  }

  /// Nie Onboarding, nie Beispieldaten (Beispielpfad, Demo-Programm).
  void expectNoDemo() {
    expect(find.text('Schritt 1 von 5'), findsNothing);
    expect(find.text(S.samplePathLabel), findsNothing);
    expect(find.text(S.trainingLog), findsNothing);
  }

  /// Zusätzlich noch nicht Home (Laden, Fehler, Startsperre, Code-Start).
  void expectNoHome() {
    expectNoDemo();
    expect(find.byType(BottomNav), findsNothing);
  }

  /// Der Plan ist da: Home (Leiste), Heute aus dem Plan.
  void expectBoundHome() {
    expectNoDemo();
    expect(find.byType(HomeShell), findsOneWidget);
    expect(find.byType(BottomNav), findsOneWidget);
    expect(find.byType(TodayScreen), findsOneWidget);
  }

  testWidgets('nicht gebunden: Code-Start, weder Onboarding noch Home', (
    WidgetTester tester,
  ) async {
    await pump(tester);
    expect(find.text(S.onboardingTitleLook), findsOneWidget);
    expectNoHome();
    expect(r.backend.calls, isNot(contains('fetchFramework')));
    await disposeApp(tester);
  });

  testWidgets('gebunden: Plan geladen, Home mit Heute aus dem Plan, nie der '
      'Beispielpfad', (WidgetTester tester) async {
    await boundAndRestarted(tester);
    await pump(tester);
    expectBoundHome();
    expect(find.text(S.planStale), findsNothing);
    expect(find.text(S.planLoadError), findsNothing);
    expect(r.backend.calls, contains('fetchFramework'));
    await disposeApp(tester);
  });

  testWidgets(
    'gebunden, Plan lädt noch: Ladezustand (nicht Beispielpfad); danach Plan',
    (WidgetTester tester) async {
      await boundAndRestarted(tester);
      await pump(tester, settle: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));
      // Der Plan ist entweder noch im Laden oder schon da; nie Demo.
      expectNoDemo();
      await tester.pumpAndSettle();
      expectBoundHome();
      await disposeApp(tester);
    },
  );

  testWidgets(
    'gebunden, Plan nicht ladbar, kein Zwischenspeicher: Fehlerzustand mit '
    '„Nochmal versuchen“; danach geladen',
    (WidgetTester tester) async {
      await boundAndRestarted(tester);
      r.kv.values.remove(kFrameworkStorageKey);
      r.backend.fetchFrameworkError = netFail;
      await pump(tester);
      expect(find.text(S.planLoadError), findsOneWidget);
      expect(find.text(S.retry), findsOneWidget);
      expect(find.byType(TodayScreen), findsNothing);
      expectNoHome();

      r.backend.fetchFrameworkError = null;
      await tester.tap(find.text(S.retry));
      await tester.pumpAndSettle();
      expect(find.text(S.planLoadError), findsNothing);
      expectBoundHome();
      await disposeApp(tester);
    },
  );

  testWidgets('gebunden, offline mit Zwischenspeicher: Plan „nicht aktuell“', (
    WidgetTester tester,
  ) async {
    await boundAndRestarted(tester);
    r.backend.fetchFrameworkError = netFail;
    await pump(tester);
    expectBoundHome();
    expect(find.byType(StaleNotice), findsOneWidget);
    expect(find.text(S.planLoadError), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('gehaltene Einträge: Hinweis mit Anzahl (Plan 8.11)', (
    WidgetTester tester,
  ) async {
    await boundAndRestarted(tester);
    await pump(tester);
    expect(find.text(S.syncNoticeTitle(2)), findsNothing);
    final Framework fw = r.session.framework!;
    r.backend.scriptedFailures.add(
      const BackendFailure(
        FailureKind.rejected,
        sqlState: '42501',
        message: 'foreign_plan',
      ),
    );
    await tester.runAsync(() async {
      await r.session.records!.markDone(
        plan: fw.plan!,
        item: fw.plan!.itemById('a')!,
        exercise: fw.exerciseById('ex-a'),
        localDay: const LocalDay(2026, 10, 7),
        todayItems: <PlanItem>[fw.plan!.itemById('a')!],
        framework: fw,
      );
      await r.session.sender.drain();
    });
    await tester.pumpAndSettle();
    expect(r.session.blockedCount, 2);
    expect(find.text(S.syncNoticeTitle(2)), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('Löschung steht aus: Fehleransicht, keine Daten, Wiederholung '
      'schließt ab', (WidgetTester tester) async {
    await boundAndRestarted(tester);
    await tester.runAsync(
      () => StoreDeletionMarkerStore(r.kv).write(DeletionPhase.requested),
    );
    r.backend.fetchAccountError = netFail;
    await pump(tester);
    expect(find.text(S.startDeletionPending), findsOneWidget);
    expect(find.byType(TodayScreen), findsNothing);
    expectNoHome();

    r.backend
      ..fetchAccountError = null
      ..bound = false;
    await tester.tap(find.text(S.retry));
    await tester.pump();
    // Das Aufräumen (`SharedPreferencesAsync.clear`) braucht echte Zeit.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    expect(find.text(S.startDeletionPending), findsNothing);
    // Ob der Server gelöscht hat, ist offen: neutraler Hinweis (F2-10g).
    expect(find.text(S.csDetachedTitle), findsOneWidget);
    expect(find.text(S.csDetachedText), findsOneWidget);
    expect(find.text(S.dataDeleted), findsNothing);
    await tester.tap(find.text(S.csNext));
    await tester.pumpAndSettle();
    expect(find.text(S.onboardingTitleLook), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('Bindung fällt weg: zurück zum Code-Start, lokale Daten '
      'gelöscht', (WidgetTester tester) async {
    await boundAndRestarted(tester);
    await pump(tester);
    expectBoundHome();
    r.backend.bound = false;
    await tester.runAsync(() async {
      try {
        await r.session.refreshFramework();
      } on Object catch (_) {}
    });
    await tester.pumpAndSettle();
    // Altes Gerät (A4): erst der Hinweis, dann der Code-Start bei Schritt 1.
    expect(find.text(S.csLostOtherTitle), findsOneWidget);
    await tester.tap(find.text(S.csNext));
    await tester.pumpAndSettle();
    expect(find.text(S.onboardingTitleLook), findsOneWidget);
    expect(find.byType(TodayScreen), findsNothing);
    expect(r.controller.state.account, isNull);
    await disposeApp(tester);
  });

  group('Quellen für Pfad und Heute', () {
    test(
      'bereit, sobald der Plan da ist; sonst Laden, Fehler mit Wiederholung',
      () async {
        await r.session.start();
        await r.session.redeem('ABCDE-FGHJK');
        await r.session.ensureFramework();
        final SessionPathSource path = SessionPathSource(r.session);
        final SessionTodaySource today = SessionTodaySource(r.session);
        expect(path.prepare(), isNull);
        expect(today.prepare(), isNull);

        // Neues Gerät: Plan noch nicht da, Netz fehlt.
        await r.restart();
        r.kv.values.remove(kFrameworkStorageKey);
        r.backend.fetchFrameworkError = netFail;
        await r.session.start();
        final SessionPathSource p2 = SessionPathSource(r.session);
        final Future<void>? pending = p2.prepare();
        expect(pending, isNotNull, reason: 'kein Plan: nie „sofort bereit“');
        await expectLater(pending, throwsA(anything));
        expect(r.session.framework, isNull);
        // „Nochmal versuchen“ ruft prepare erneut und lädt neu.
        r.backend.fetchFrameworkError = null;
        await p2.prepare();
        expect(r.session.framework, isNotNull);
        expect(p2.prepare(), isNull);
      },
    );
  });
}
