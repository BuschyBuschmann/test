// Bound Home (F2-4b1-6): im Backend-Modus ist nach dem Plan-Laden die echte
// `HomeShell` da. Heute kommt aus dem Plan (ohne Demo-Programm), der Pfad kommt
// aus dem Plan, das Profil zeigt Kopf und „Deine Daten“ aus der Akte, und
// „Alles löschen“ ist über das Profil erreichbar. Ziele erreichen die Tests
// über die Leiste (KONVENTIONEN 11).
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/date_format.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/path_derivation.dart';
import 'package:curaone/ui/components/probe_keys.dart';
import 'package:curaone/ui/data_sheet/delete_dialog.dart';
import 'package:curaone/ui/home/home_shell.dart';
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

void main() {
  late Rig r;

  /// Die Rig entsteht in `setUp` (echte Zone), nicht im Testkörper.
  void makeRig({Framework? fw}) {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    r = Rig(fw: fw);
    addTearDown(() => r.dispose());
  }

  /// Gebundener Patient, App neu gestartet, Plan geladen: Home auf Heute.
  Future<void> pumpBoundHome(WidgetTester tester) async {
    await tester.runAsync(() async {
      await r.bind();
      await r.controller.idle;
      await r.restart();
    });
    await pumpCura(tester, r.controller, session: r.session);
    expect(find.byType(HomeShell), findsOneWidget);
  }

  void expectNoDemoToday() {
    expect(find.text(S.trainingLog), findsNothing);
    expect(find.text(S.samplePathLabel), findsNothing);
    expect(find.text(S.newDaySnackbar), findsNothing);
  }

  group('mit Verletzung in der Akte', () {
    setUp(makeRig);

    testWidgets('Heute: Liste aus dem Plan ohne Demo-Programm, Startreiter', (
      WidgetTester tester,
    ) async {
      await pumpBoundHome(tester);
      expect(r.controller.state.account, isNotNull);
      final HomeShellState shell = tester.state(find.byType(HomeShell));
      expect(shell.activeTab, HomeTab.today);
      expect(find.byType(TodayScreen), findsOneWidget);
      expect(find.text('Übung a'), findsOneWidget);
      expect(find.text(S.planPendingTitle), findsNothing);
      expectNoDemoToday();
      await disposeApp(tester);
    });

    testWidgets('Tageswechsel auf Heute: kein „Neuer Tag, neues Programm“', (
      WidgetTester tester,
    ) async {
      await pumpBoundHome(tester);
      r.clock.advanceDays(1);
      // Fortsetzen der App über Mitternacht, Heute ist aktiv.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      // Das Konto bleibt: weiterhin Home, kein Rückfall zum Code-Start.
      expect(r.controller.state.account, isNotNull);
      expect(find.byType(HomeShell), findsOneWidget);
      expectNoDemoToday();
      expect(find.byType(TodayScreen), findsOneWidget);
      expect(find.text('Übung a'), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets(
      'Pfad über die Leiste: aus dem Plan, ohne Beispielpfad und ohne '
      'Manny-Blase',
      (WidgetTester tester) async {
        await pumpBoundHome(tester);
        await openPathTab(tester);
        final DerivedPath d = r.session.derivedPath();
        expect(d.available, isTrue);
        expect(find.text(S.weekTitle(d.week)), findsOneWidget);
        expect(find.text(S.phaseLine(d.phase, 'Kreuzband')), findsOneWidget);
        expect(find.text(S.samplePathLabel), findsNothing);
        expect(find.byKey(ProbeKeys.bubble), findsNothing);
        expect(r.controller.state.manny.lastShown, isEmpty);
        await disposeApp(tester);
      },
    );

    testWidgets('Profil: Kopf aus dem Plan, Statistik ohne Beispieldaten', (
      WidgetTester tester,
    ) async {
      await pumpBoundHome(tester);
      await openTab(tester, S.navProfile);
      final DerivedPath d = r.session.derivedPath();
      expect(find.text('Lena'), findsOneWidget);
      expect(
        find.text(S.profileSubtitle('Kreuzband', d.phase, d.week)),
        findsOneWidget,
      );
      // Kein Demo-Stand: Streak, Trainingstage und Freezes beginnen bei null
      // bzw. dem Ausgangswert.
      expect(find.bySemanticsLabel(S.profileStreakLabel(0)), findsOneWidget);
      expect(
        find.bySemanticsLabel(S.profileTileLabel(S.profileTileDays, 0)),
        findsOneWidget,
      );
      await disposeApp(tester);
    });

    testWidgets('„Deine Daten“: nur lesbar, Angaben vom Physio, Löschen und '
        'Datenschutz bleiben', (WidgetTester tester) async {
      await pumpBoundHome(tester);
      await openTab(tester, S.navProfile);
      await tester.tap(find.text(S.profileRowData));
      await tester.pumpAndSettle();
      expect(find.text(S.dataSheetSubtitleBackend), findsOneWidget);
      expect(find.text(S.dataSheetSubtitle), findsNothing);
      // Name, Verletzung und Datum aus der Akte, ohne Eingabefelder.
      expect(find.text('Lena'), findsWidgets);
      expect(find.text('Kreuzband'), findsOneWidget);
      expect(
        find.text(formatDateFull(r.session.framework!.injury!.referenceDate)),
        findsOneWidget,
      );
      expect(find.byType(EditableText), findsNothing);
      expect(find.text(S.dataSave), findsNothing);
      expect(find.text(S.dataRecomputeNote), findsNothing);
      expect(find.text(S.dataDeleteTextBackend), findsOneWidget);
      expect(find.text(S.dataDeleteText), findsNothing);
      expect(find.text(S.dataDeleteButton), findsOneWidget);
      expect(find.text(S.dataPrivacyEntry), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets(
      '„Deine Daten“ bei 320 dp und 200 % Schrift: nichts läuft über, '
      '„Alles löschen“ bleibt erreichbar',
      (WidgetTester tester) async {
        await tester.runAsync(() async {
          await r.bind();
          await r.controller.idle;
          await r.restart();
        });
        await pumpCura(
          tester,
          r.controller,
          session: r.session,
          size: Viewports.small,
          textScale: 2,
        );
        await openTab(tester, S.navProfile);
        // Mit der Zeile „Frage an meinen Physio“ ist die Liste länger: die
        // Zeile „Deine Daten“ wird ins Bild gescrollt.
        await tester.ensureVisible(find.text(S.profileRowData));
        await tester.pumpAndSettle();
        await tester.tap(find.text(S.profileRowData));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(S.dataDeleteButton));
        await tester.pumpAndSettle();
        expect(find.text(S.dataDeleteButton), findsOneWidget);
        expect(find.text(S.dataSheetSubtitleBackend), findsOneWidget);
        expect(tester.takeException(), isNull);
        await disposeApp(tester);
      },
    );

    testWidgets('„Alles löschen“ ist vom Profil aus erreichbar', (
      WidgetTester tester,
    ) async {
      await pumpBoundHome(tester);
      await openTab(tester, S.navProfile);
      await tester.tap(find.text(S.profileRowData));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(S.dataDeleteButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.dataDeleteButton));
      await tester.pumpAndSettle();
      expect(find.byType(DeleteDialog), findsOneWidget);
      expect(find.text(S.deleteTextBackend), findsOneWidget);
      expect(find.text(S.cancel), findsOneWidget);
      await tester.tap(find.text(S.cancel));
      await tester.pumpAndSettle();
      expect(find.byType(DeleteDialog), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('Chats bleiben unverändert erreichbar', (
      WidgetTester tester,
    ) async {
      await pumpBoundHome(tester);
      await openTab(tester, S.navChats);
      final HomeShellState shell = tester.state(find.byType(HomeShell));
      expect(shell.activeTab, HomeTab.chats);
      await disposeApp(tester);
    });
  });

  group('ohne Verletzung in der Akte', () {
    setUp(() {
      final Framework base = sampleFramework();
      makeRig(
        fw: Framework(
          patient: base.patient,
          injury: null,
          plan: base.plan,
          exercises: base.exercises,
          treaters: base.treaters,
          appointments: base.appointments,
          history: base.history,
        ),
      );
    });

    testWidgets('Profil ohne Verletzung: Kopf nur mit Phase und Woche', (
      WidgetTester tester,
    ) async {
      await pumpBoundHome(tester);
      await openTab(tester, S.navProfile);
      final DerivedPath d = r.session.derivedPath();
      expect(
        find.text(S.profileSubtitleNoInjury(d.phase, d.week)),
        findsOneWidget,
      );
      await disposeApp(tester);
    });
  });
}
