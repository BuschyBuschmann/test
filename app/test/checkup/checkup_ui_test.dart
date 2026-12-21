// Abschluss und Check-up (F2-5c2; Plan L4-A17/A18, Brief v3-E4 Abschnitt 5 bis
// 7): echte `CuraApp` mit Sitzung und `FakePatientBackend`. Die Tests laufen
// über Heute, Session, Abschluss und Blatt; geschrieben wird nur über die
// Sitzung.

import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:curaone/logic/session_checkup_draft.dart';
import 'package:curaone/ui/checkup/checkup_entry_card.dart';
import 'package:curaone/ui/checkup/checkup_sheet.dart';
import 'package:curaone/ui/components/rating_scale.dart';
import 'package:curaone/ui/session/finish_screen.dart';
import 'package:curaone/ui/session/session_screen.dart';
import 'package:curaone/ui/today/today_screen.dart';
import 'package:flutter/material.dart';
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
      size: size,
      textScale: textScale,
    );
    expect(find.byType(TodayScreen), findsOneWidget);
    // Diese Tests prüfen den Check-up der Einheit: die Karte „Wie geht’s dir
    // heute?“ (Tag) ist weggeklickt (eigene Tests: daily_checkup_ui_test).
    await tester.runAsync(() => r.session.dismissDailyCheckup());
    await tester.pumpAndSettle();
  }

  Future<void> act(WidgetTester tester, Future<void> Function() tap) async {
    await tap();
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) =>
      act(tester, () async {
        await tester.ensureVisible(find.text(text).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text(text).first);
      });

  /// Session starten, beide Übungen überspringen: das Vollbild schließt, der
  /// Abschluss steht.
  Future<void> toAbschluss(WidgetTester tester) async {
    await tapText(tester, S.trainingStart);
    await tester.pumpAndSettle();
    await tapText(tester, S.packGo);
    await tester.pumpAndSettle();
    await tapText(tester, S.skipExercise);
    await tapText(tester, S.skipExercise);
    await tester.pumpAndSettle();
    expect(find.byType(SessionScreen), findsNothing);
    expect(find.byType(AbschlussScreen), findsOneWidget);
  }

  /// Der Hinweis „Wähle zuerst, wie es lief“ ist sichtbar (Visibility an).
  bool hintVisible(WidgetTester tester) => tester
      .widget<Visibility>(
        find.ancestor(
          of: find.text(S.cuNeedRating),
          matching: find.byType(Visibility),
        ),
      )
      .visible;

  Finder tile(int i, {bool selected = false}) {
    final List<String> words = <String>[
      S.rating1,
      S.rating2,
      S.rating3,
      S.rating4,
      S.rating5,
    ];
    return find.bySemanticsLabel(S.ratingLabel(words[i - 1], i, selected));
  }

  int submits() => <OutboxEntry>[
    ...r.backend.sent,
    ...r.session.sender.outbox.entries,
  ].where((OutboxEntry e) => e.kind == OutboxKind.sessionCheckupSubmit).length;

  group('Abschluss statt alter Zusammenfassung', () {
    testWidgets('Session zu Ende: Abschluss mit „Geschafft“, Check-up und '
        '„Später“', (WidgetTester tester) async {
      await pumpToday(tester);
      await toAbschluss(tester);
      expect(find.text(S.doneTitle), findsOneWidget);
      expect(find.text(S.toCheckup), findsOneWidget);
      expect(find.text(S.later), findsOneWidget);
      expect(tester.takeException(), isNull);
      await disposeApp(tester);
    });

    testWidgets('„Später“: nichts wird gesendet, der Eintrag erscheint auf '
        'Heute', (WidgetTester tester) async {
      await pumpToday(tester);
      await toAbschluss(tester);
      await tapText(tester, S.later);
      expect(find.byType(AbschlussScreen), findsNothing);
      expect(submits(), 0);
      expect(r.backend.sessionCheckups, isEmpty);
      expect(find.byType(CheckupEntryCard), findsOneWidget);
      expect(find.text(S.checkupGo), findsOneWidget);
      expect(r.session.checkupEntry()?.status, CheckupEntryStatus.offered);
      await disposeApp(tester);
    });

    testWidgets('X wirkt wie „Später“', (WidgetTester tester) async {
      await pumpToday(tester);
      await toAbschluss(tester);
      await act(tester, () => tester.tap(find.bySemanticsLabel(S.close)));
      expect(find.byType(AbschlussScreen), findsNothing);
      expect(submits(), 0);
      expect(find.byType(CheckupEntryCard), findsOneWidget);
      await disposeApp(tester);
    });
  });

  group('Check-up-Blatt', () {
    testWidgets('Speichern erst mit Bewertung, Details zu; Speichern sendet '
        'genau einmal', (WidgetTester tester) async {
      await pumpToday(tester);
      await toAbschluss(tester);
      await tapText(tester, S.toCheckup);
      expect(find.byType(CheckupSheet), findsOneWidget);
      expect(find.byType(RatingScale), findsOneWidget);
      expect(hintVisible(tester), isTrue);
      expect(find.text(S.cuDetailsOptional), findsOneWidget);
      // Details zu: keine Schwierigkeits-Skala, kein „Warum“.
      expect(find.text(S.cuWhySkipped), findsNothing);
      // Gewicht nur bei Positionen mit Gewicht.
      expect(find.text(S.weightIncreased), findsNothing);

      await tapText(tester, S.cuSave);
      expect(submits(), 0);
      expect(find.byType(CheckupSheet), findsOneWidget);

      await act(tester, () => tester.tap(tile(4)));
      expect(find.text(S.selectedValue(S.rating4)), findsOneWidget);
      expect(hintVisible(tester), isFalse);
      // Die Zeile behält ihre Höhe (kein Sprung beim ersten Tippen).
      expect(find.text(S.cuNeedRating), findsOneWidget);
      await tester.tap(find.text(S.cuSave));
      await tester.tap(find.text(S.cuSave), warnIfMissed: false);
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CheckupSheet), findsNothing);
      expect(find.byType(AbschlussScreen), findsNothing);
      expect(submits(), 1);
      expect(find.text(S.cuSaved), findsOneWidget);
      expect(find.text(S.checkupDone), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Details öffnen: übersprungene Übungen fragen „Warum“', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await toAbschluss(tester);
      await tapText(tester, S.toCheckup);
      await tapText(tester, S.cuDetails);
      expect(find.text(S.cuWhySkipped), findsWidgets);
      expect(find.text(S.skipMaterial), findsWidgets);
      await disposeApp(tester);
    });

    testWidgets('Zurück zum Abschluss: Entwurf bleibt, nichts gesendet', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await toAbschluss(tester);
      await tapText(tester, S.toCheckup);
      await act(tester, () => tester.tap(tile(2)));
      await act(tester, () => tester.tap(find.bySemanticsLabel(S.close).last));
      expect(find.byType(CheckupSheet), findsNothing);
      expect(find.byType(AbschlussScreen), findsOneWidget);
      expect(submits(), 0);
      await tapText(tester, S.toCheckup);
      expect(find.text(S.selectedValue(S.rating2)), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('„Später“ im Blatt schließt beides, nichts gesendet', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await toAbschluss(tester);
      await tapText(tester, S.toCheckup);
      await act(tester, () => tester.tap(find.text(S.later).last));
      expect(find.byType(CheckupSheet), findsNothing);
      expect(find.byType(AbschlussScreen), findsNothing);
      expect(submits(), 0);
      expect(find.byType(CheckupEntryCard), findsOneWidget);
      await disposeApp(tester);
    });
  });

  group('Heute-Eintrag', () {
    testWidgets('„Los“ öffnet das Blatt; Speichern zeigt „Check-up erledigt“', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await toAbschluss(tester);
      await tapText(tester, S.later);
      await tapText(tester, S.checkupGo);
      expect(find.byType(CheckupSheet), findsOneWidget);
      await act(tester, () => tester.tap(tile(5)));
      await tapText(tester, S.cuSave);
      expect(submits(), 1);
      expect(find.byType(CheckupSheet), findsNothing);
      expect(find.text(S.checkupDone), findsOneWidget);
      expect(find.text(S.checkupGo), findsNothing);
      await disposeApp(tester);
    });
  });

  group('Grenzfälle', () {
    for (final (Size size, double scale) in <(Size, double)>[
      (const Size(320, 568), 1),
      (const Size(390, 844), 2),
    ]) {
      testWidgets('Abschluss, Blatt und Eintrag bei $size x$scale: nichts '
          'läuft über, Knöpfe erreichbar', (WidgetTester tester) async {
        await pumpToday(tester, size: size, textScale: scale);
        await toAbschluss(tester);
        expect(tester.takeException(), isNull);
        await tapText(tester, S.toCheckup);
        expect(tester.takeException(), isNull);
        await act(tester, () => tester.tap(tile(3)));
        await tapText(tester, S.cuDetails);
        expect(tester.takeException(), isNull);
        await tapText(tester, S.cuSave);
        expect(submits(), 1);
        expect(tester.takeException(), isNull);
        await disposeApp(tester);
      });
    }
  });
}
