// Pfad im Backend-Modus (F2-4b1-5; Ergänzung 2 A5, A8, A9; B1-A10, B1-A11):
// Kopf „Woche N“ und „Phase P · Verletzung“ ohne Tag „Beispielpfad“, ohne
// Verletzung nur „Phase P“, Leerzustand mit „Aktualisieren“, „Nicht aktuell“
// mit „Aktualisieren“, Laden und Fehler ohne Plan. Nie der Beispielpfad.
// Home wird über `pumpBackendPath` gebaut (Sitzung, `SessionPathSource`), das
// Ziel Pfad über die Leiste erreicht (KONVENTIONEN 11).
import 'package:curaone/data/state_store.dart' show kFrameworkStorageKey;
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/path_derivation.dart';
import 'package:curaone/logic/display_settings.dart' as ds;
import 'package:curaone/state/display_controller.dart';
import 'package:curaone/ui/components/bottom_nav.dart';
import 'package:curaone/ui/components/plan_pending_card.dart';
import 'package:curaone/ui/components/probe_keys.dart';
import 'package:curaone/ui/components/stale_notice.dart';
import 'package:curaone/ui/path/iceberg/iceberg_path_view.dart';
import 'package:curaone/ui/path/path_empty_view.dart';
import 'package:curaone/ui/path/path_error_view.dart';
import 'package:curaone/ui/path/path_source.dart';
import 'package:curaone/ui/path/schedule/schedule_view.dart';
import 'package:curaone/ui/start/start_loading_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/app_harness.dart';
import '../support/backend_home.dart';
import '../support/backend_rig.dart';
import '../support/framework_builders.dart';

DisplayController _display(ds.PathView view) {
  final DisplayController d = DisplayController(
    initial: ds.DisplaySettings(pathView: view),
  );
  addTearDown(d.dispose);
  return d;
}

Framework _with(
  Framework f, {
  Injury? injury,
  Plan? plan,
  bool noPlan = false,
}) {
  return Framework(
    patient: f.patient,
    injury: injury,
    plan: noPlan ? null : (plan ?? f.plan),
    exercises: f.exercises,
    treaters: f.treaters,
    appointments: f.appointments,
    history: f.history,
  );
}

/// Der Fokus steht im Widget, das [f] findet.
bool _focusInside(Finder f) {
  final BuildContext? c = FocusManager.instance.primaryFocus?.context;
  if (c == null) return false;
  final Element target = f.evaluate().first;
  bool found = identical(c, target);
  c.visitAncestorElements((Element e) {
    if (identical(e, target)) found = true;
    return !found;
  });
  return found;
}

Plan _emptyPlan() => plan(phases: <Phase>[], items: <PlanItem>[]);

void main() {
  late Rig r;

  int week() => r.session.derivedPath().week;

  Future<void> bound(WidgetTester tester, {Framework? fw}) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    // Außerhalb der Fake-Zeit bauen: sonst laufen die Futures der Speicher nie.
    await tester.runAsync(() async {
      r = Rig(fw: fw);
      await r.bind();
      await r.controller.idle;
    });
    addTearDown(() => r.dispose());
  }

  void expectNoSample() {
    expect(find.text(S.samplePathLabel), findsNothing);
  }

  group('Kopf aus dem Plan', () {
    testWidgets(
      'Eisberg: „Woche N“, „Phase P · Verletzung“, kein Beispielpfad',
      (WidgetTester tester) async {
        await bound(tester);
        await pumpBackendPath(tester, r);
        expect(find.byType(IcebergPathView), findsOneWidget);
        expect(find.text(S.weekTitle(week())), findsOneWidget);
        expect(find.text(S.phaseLine(1, 'Kreuzband')), findsOneWidget);
        expectNoSample();
        // Kein Phasentitel des Plans in der Kopfzeile.
        expect(find.textContaining('Phase ph1'), findsNothing);
        await disposeApp(tester);
      },
    );

    testWidgets('Spielplan: dieselbe Kopfzeile, kein Beispielpfad', (
      WidgetTester tester,
    ) async {
      await bound(tester);
      await pumpBackendPath(tester, r, display: _display(ds.PathView.schedule));
      expect(find.byType(ScheduleView), findsOneWidget);
      expect(find.text(S.weekTitle(week())), findsWidgets);
      expect(find.text(S.phaseLine(1, 'Kreuzband')), findsOneWidget);
      expectNoSample();
      await disposeApp(tester);
    });

    testWidgets('ohne Verletzung entfällt der Zusatz (Eisberg und Spielplan)', (
      WidgetTester tester,
    ) async {
      await bound(tester, fw: _with(sampleFramework()));
      await pumpBackendPath(tester, r);
      expect(find.text(S.phaseLineNoInjury(1)), findsWidgets);
      expect(find.textContaining('Phase 1 · '), findsNothing);
      await disposeApp(tester);

      await pumpBackendPath(tester, r, display: _display(ds.PathView.schedule));
      expect(find.text(S.phaseLineNoInjury(1)), findsWidgets);
      expect(find.textContaining('Phase 1 · '), findsNothing);
      await disposeApp(tester);
    });
  });

  group('Leerzustand (A5)', () {
    testWidgets('Plan ohne Phasen: Karte mit „Aktualisieren“, kein Pfad', (
      WidgetTester tester,
    ) async {
      await bound(
        tester,
        fw: _with(
          sampleFramework(),
          injury: sampleFramework().injury,
          plan: _emptyPlan(),
        ),
      );
      await pumpBackendPath(tester, r);
      expect(find.byType(PathEmptyView), findsOneWidget);
      expect(find.byType(IcebergPathView), findsNothing);
      expect(find.byType(PlanPendingCard), findsOneWidget);
      expect(find.text(S.planPendingTitle), findsOneWidget);
      expect(find.text(S.planPendingBody), findsOneWidget);
      // Kopf ohne Woche und Phase: „Pfad“ und die Verletzung.
      expect(
        find.descendant(
          of: find.byType(PathEmptyView),
          matching: find.text(S.navPath),
        ),
        findsOneWidget,
      );
      expect(find.text('Kreuzband'), findsOneWidget);
      expect(find.textContaining('Woche'), findsNothing);
      expectNoSample();
      expect(find.byType(StaleNotice), findsNothing);
      // Knopf: mindestens 52 dp hoch.
      final Size button = tester.getSize(find.byKey(ProbeKeys.planRefresh));
      expect(button.height, greaterThanOrEqualTo(52));
      await disposeApp(tester);
    });

    testWidgets('kein Plan im Framework: dieselbe Karte, Untertitel entfällt', (
      WidgetTester tester,
    ) async {
      await bound(tester, fw: _with(sampleFramework(), noPlan: true));
      await pumpBackendPath(tester, r);
      expect(find.byType(PlanPendingCard), findsOneWidget);
      expect(find.text('Kreuzband'), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('„Aktualisieren“ lädt neu, Ansage, dann der Pfad', (
      WidgetTester tester,
    ) async {
      await bound(tester, fw: _with(sampleFramework(), plan: _emptyPlan()));
      await pumpBackendPath(tester, r);
      final int before = r.backend.calls
          .where((String c) => c == 'fetchFramework')
          .length;
      tester.takeAnnouncements();
      await tester.tap(find.byKey(ProbeKeys.planRefresh));
      await tester.pump();
      final List<String> said = <String>[
        for (final a in tester.takeAnnouncements()) a.message,
      ];
      expect(said, contains(S.planLoadingAnnouncement));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(
        r.backend.calls.where((String c) => c == 'fetchFramework').length,
        greaterThan(before),
      );
      said.addAll(<String>[
        for (final a in tester.takeAnnouncements()) a.message,
      ]);
      expect(said, contains(S.planNoneAnnouncement));
      expect(find.byType(PlanPendingCard), findsOneWidget);

      // Der Physio hat den Plan fertiggestellt: der nächste Versuch zeigt ihn.
      r.backend.framework = sampleFramework();
      await tester.tap(find.byKey(ProbeKeys.planRefresh));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PlanPendingCard), findsNothing);
      expect(find.byType(IcebergPathView), findsOneWidget);
      await disposeApp(tester);
    });
  });

  group('Nicht aktuell (A8)', () {
    Future<void> staleRig(WidgetTester tester) async {
      await bound(tester);
      await tester.runAsync(() async {
        await r.restart();
        r.backend.fetchFrameworkError = netFail;
        await r.session.start();
        await r.session.ensureFramework();
      });
      expect(r.session.frameworkStale, isTrue);
    }

    testWidgets('Hinweis unter dem Kopf, Pfad bleibt sichtbar', (
      WidgetTester tester,
    ) async {
      await staleRig(tester);
      await pumpBackendPath(tester, r);
      expect(find.byType(StaleNotice), findsOneWidget);
      expect(find.text(S.staleTitle(S.stampToday('12:00'))), findsOneWidget);
      expect(find.text(S.staleBody), findsOneWidget);
      expect(find.text(S.refresh), findsOneWidget);
      expect(find.text(S.weekTitle(week())), findsOneWidget);
      expectNoSample();
      // Treffer mindestens 48 dp.
      expect(
        tester.getSize(find.byKey(ProbeKeys.staleRefresh)).height,
        greaterThanOrEqualTo(48),
      );
      await disposeApp(tester);
    });

    testWidgets('Spielplan zeigt den Hinweis ebenfalls', (
      WidgetTester tester,
    ) async {
      await staleRig(tester);
      await pumpBackendPath(tester, r, display: _display(ds.PathView.schedule));
      expect(find.byType(StaleNotice), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Aktualisieren scheitert: Karte bleibt, Fokus am Knopf; '
        'gelingt: Karte weg, Ansage „Aktualisiert.“', (
      WidgetTester tester,
    ) async {
      await staleRig(tester);
      await pumpBackendPath(tester, r);
      await tester.tap(find.byKey(ProbeKeys.staleRefresh));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(StaleNotice), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(_focusInside(find.byKey(ProbeKeys.staleRefresh)), isTrue);
      tester.takeAnnouncements();

      r.backend.fetchFrameworkError = null;
      await tester.tap(find.byKey(ProbeKeys.staleRefresh));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(StaleNotice), findsNothing);
      expect(
        tester.takeAnnouncements().map((a) => a.message),
        contains(S.refreshedAnnouncement),
      );
      expect(find.text(S.weekTitle(week())), findsOneWidget);
      await disposeApp(tester);
    });
  });

  group('Laden und Fehler ohne Plan (A9)', () {
    testWidgets('Plan nicht da, Quelle meldet bereit: Laden, nie der '
        'Beispielpfad (DerivedPath.unavailable)', (WidgetTester tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      await tester.runAsync(() async {
        r = Rig();
        r.backend.fetchFrameworkError = netFail;
        await r.session.start();
        await r.session.redeem('ABCDE-FGHJK');
      });
      addTearDown(() => r.dispose());
      expect(r.session.framework, isNull);
      expect(r.session.derivedPath().available, isFalse);
      expect(
        identical(
          r.session.derivedPath().model,
          DerivedPath.unavailable().model,
        ),
        isTrue,
      );
      await pumpBackendPath(
        tester,
        r,
        source: const ImmediatePathSource(),
        openPath: false,
      );
      // Die Ladeansicht hat einen Ring in Dauerschleife: nicht ausschwingen.
      await tester.tap(
        find.descendant(
          of: find.byType(BottomNav),
          matching: find.text(S.navPath),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(StartLoadingScreen), findsOneWidget);
      expect(find.byType(IcebergPathView), findsNothing);
      expectNoSample();
      expect(find.textContaining('Woche'), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('Plan nicht ladbar, kein Zwischenspeicher: Fehlerkarte mit '
        '„Nochmal versuchen“, danach der Pfad', (WidgetTester tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      await tester.runAsync(() async {
        r = Rig();
        await r.bind();
        await r.controller.idle;
        await r.restart();
        r.kv.values.remove(kFrameworkStorageKey);
        r.backend.fetchFrameworkError = netFail;
        await r.session.start();
      });
      addTearDown(() => r.dispose());
      await pumpBackendPath(tester, r);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PathErrorView), findsOneWidget);
      expect(find.text(S.pathLoadError), findsOneWidget);
      expect(find.text(S.retry), findsOneWidget);
      expectNoSample();
      expect(find.byType(BottomNav), findsOneWidget);

      r.backend.fetchFrameworkError = null;
      await tester.tap(find.text(S.retry));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PathErrorView), findsNothing);
      expect(find.byType(IcebergPathView), findsOneWidget);
      await disposeApp(tester);
    });
  });
}
