// Notiz, „besprochen“, Historie und neue Verletzung (E-V3-11, F2-8c): die
// Panels und die Seite über dem Fake-Backend. Nur Daten aus
// `PhysioFakeBackend.standard` (alle Namen erfunden).
import 'dart:async';

import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/l10n/strings_physio_de.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/daily_checkup_draft.dart' show DailyLimitation;
import 'package:curaone/logic/patient_board.dart' show CheckupDay;
import 'package:curaone/physio/history/history_page.dart';
import 'package:curaone/physio/shell/physio_chrome.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:curaone/ui/components/cura_dialog.dart';
import 'package:curaone/ui/components/cura_snackbar.dart' show CuraSnackbar;
import 'package:curaone/ui/components/pain_bars.dart';
import 'package:curaone/ui/components/side_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'physio_test_support.dart';
import 'physio_ui_test.dart' show pumpFrames, pumpPhysio;

const Size kDesk = Size(1280, 900);

Future<PhysioSession> _session(PhysioFakeBackend fake, WidgetTester t) async =>
    (await t.runAsync(() => signedInSession(fake)))!;

Future<void> _open(
  WidgetTester t,
  PhysioFakeBackend fake, {
  Size size = kDesk,
  double textScale = 1,
  String patient = 'Jonas Keller',
  bool practiceTab = false,
}) async {
  await pumpPhysio(
    t,
    await _session(fake, t),
    size: size,
    textScale: textScale,
  );
  if (practiceTab) {
    await t.tap(find.text(SP.tabPractice));
    await pumpFrames(t, 6);
  }
  final Finder who = find.textContaining(patient).first;
  await t.ensureVisible(who);
  await t.pump();
  await t.tap(who);
  await pumpFrames(t, 10);
}

Finder _primary(String label) => find.widgetWithText(PrimaryButton, label);
Finder _secondary(String label) => find.widgetWithText(SecondaryButton, label);

bool _enabled(WidgetTester t, Finder f) =>
    t.widget<PrimaryButton>(f.first).onPressed != null;

Future<void> _tap(WidgetTester t, Finder f, [int frames = 8]) async {
  await t.ensureVisible(f.first);
  await t.pump();
  await t.tap(f.first);
  await pumpFrames(t, frames);
}

Future<void> _openNotes(WidgetTester t) => _tap(t, find.text(SP.tileNote), 10);

Future<void> _type(WidgetTester t, String text) async {
  await t.enterText(find.byType(EditableText).last, text);
  await t.pump();
}

Future<void> _openHistory(WidgetTester t) async {
  await _tap(t, find.widgetWithText(SecondaryButton, SP.historyTitle), 10);
}

void main() {
  group('Notiz', () {
    testWidgets('Panel: Feld, Hinweis, bisherige Notizen; kein Fokus im Feld', (
      WidgetTester t,
    ) async {
      await _open(t, standardFake());
      await _openNotes(t);
      expect(find.text(SP.noteNew), findsWidgets);
      expect(find.text(SP.noteVisibleHint), findsOneWidget);
      expect(find.text(SP.previousNotes), findsOneWidget);
      expect(find.textContaining('Belastung steigern'), findsWidgets);
      expect(_enabled(t, _primary(SP.noteSave)), isFalse);
      final EditableText field = t.widget(find.byType(EditableText).last);
      expect(field.focusNode.hasFocus, isFalse);
    });

    testWidgets('nur Leerraum: Knopf bleibt deaktiviert', (
      WidgetTester t,
    ) async {
      await _open(t, standardFake());
      await _openNotes(t);
      await _type(t, '  \u00A0\u000B \n');
      expect(_enabled(t, _primary(SP.noteSave)), isFalse);
    });

    testWidgets('speichern: Panel zu, Snackbar, Kachel 8 zeigt die Notiz', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake);
      final int before = fake.notes.length;
      await _openNotes(t);
      await _type(t, 'Kniebeuge sauber.\nTreppe noch unsicher.');
      expect(_enabled(t, _primary(SP.noteSave)), isTrue);
      await t.tap(_primary(SP.noteSave));
      await pumpFrames(t, 12);
      expect(fake.notes.length, before + 1);
      expect(find.text(SP.noteSave), findsNothing);
      expect(find.text(SP.noteSaved), findsOneWidget);
      expect(find.textContaining('Kniebeuge sauber'), findsWidgets);
    });

    testWidgets('Fehler: Text bleibt, Wiederholung legt eine Notiz an', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake);
      final int before = fake.notes.length;
      await _openNotes(t);
      await _type(t, 'Antwort geht verloren');
      // Der Server hat die Notiz, die Antwort ging verloren.
      fake.failNext(
        'addNote',
        const BackendFailure(FailureKind.timeout),
        afterEffect: true,
      );
      await t.tap(_primary(SP.noteSave));
      await pumpFrames(t, 8);
      expect(find.text(SP.noteSaveFailed), findsOneWidget);
      expect(find.text(SP.inputsKept), findsOneWidget);
      expect(find.text('Antwort geht verloren'), findsOneWidget);
      expect(fake.notes.length, before + 1);
      await t.tap(_secondary(SP.retry));
      await pumpFrames(t, 12);
      expect(fake.notes.length, before + 1, reason: 'keine zweite Notiz');
      expect(find.text(SP.noteSaved), findsOneWidget);
    });

    testWidgets('Antwort verloren, Panel verworfen: Kachel 8 lädt neu', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake);
      await _openNotes(t);
      await _type(t, 'Antwort geht verloren');
      fake.failNext(
        'addNote',
        const BackendFailure(FailureKind.timeout),
        afterEffect: true,
      );
      final int loads = fake.calls['loadNotes'] ?? 0;
      await t.tap(_primary(SP.noteSave));
      await pumpFrames(t, 8);
      expect(find.text(SP.noteSaveFailed), findsOneWidget);
      // Panel schließen und die Eingabe verwerfen: Der Server hat die Notiz.
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await pumpFrames(t, 6);
      await t.tap(find.text(SP.discardConfirm));
      await pumpFrames(t, 12);
      expect(fake.calls['loadNotes'], loads + 1);
      expect(find.text(SP.noteSaved), findsNothing);
      expect(find.textContaining('Antwort geht verloren'), findsOneWidget);
    });

    testWidgets('Snackbar „Notiz gespeichert“: Seitenende bleibt frei', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake, size: const Size(390, 780));
      double extent() => t
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .maxScrollExtent;
      await _openNotes(t);
      await _type(t, 'Kurz.');
      await t.tap(_primary(SP.noteSave));
      await pumpFrames(t, 12);
      expect(find.text(SP.noteSaved), findsOneWidget);
      final double snack = t.getSize(find.byType(CuraSnackbar)).height;
      final double with_ = extent();
      await t.pump(const Duration(seconds: 7));
      await pumpFrames(t, 6);
      expect(find.text(SP.noteSaved), findsNothing);
      // Höhe der Snackbar und 12 dp Abstand bleiben unter dem letzten Inhalt
      // frei, solange sie steht.
      expect(with_ - extent(), closeTo(snack + 12, 0.5));
    });

    testWidgets('Snackbar mit Bedienhilfe: bleibt bis zum Scrollen', (
      WidgetTester t,
    ) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake, size: const Size(390, 780));
      await _openNotes(t);
      await _type(t, 'Kurz.');
      await t.tap(_primary(SP.noteSave));
      await pumpFrames(t, 12);
      expect(find.text(SP.noteSaved), findsOneWidget);
      // Kein Timer: Die Meldung bleibt auch nach der Standardzeit.
      await t.pump(const Duration(seconds: 10));
      expect(find.text(SP.noteSaved), findsOneWidget);
      await t.drag(find.byType(Scrollable).first, const Offset(0, -80));
      await pumpFrames(t, 6);
      expect(find.text(SP.noteSaved), findsNothing);
    });

    testWidgets('offline: Hinweis „Keine Verbindung“, Eingabe bleibt', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake);
      await _openNotes(t);
      await _type(t, 'Offline getippt');
      fake.failNext('addNote', PhysioFakeBackend.offline);
      await t.tap(_primary(SP.noteSave));
      await pumpFrames(t, 8);
      expect(find.text(SP.offlineTitle), findsOneWidget);
      expect(find.text('Offline getippt'), findsOneWidget);
    });

    testWidgets('Doppeltipp: ein Aufruf; Panel während des Speicherns zu', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake);
      await _openNotes(t);
      await _type(t, 'Nur einmal');
      final Completer<void> gate = fake.hold('addNote');
      await t.tap(_primary(SP.noteSave));
      await pumpFrames(t, 2);
      await t.tap(_primary(SP.noteSave));
      await pumpFrames(t, 2);
      expect(fake.calls['addNote'], 1);
      // Esc und Zurück schließen das Panel jetzt nicht.
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await pumpFrames(t, 6);
      expect(find.text(SP.discardTitle), findsNothing);
      expect(find.text(SP.noteNew), findsWidgets);
      gate.complete();
      await pumpFrames(t, 12);
      expect(fake.calls['addNote'], 1);
      expect(find.text(SP.noteSaved), findsOneWidget);
    });

    testWidgets('Schließen mit Text fragt nach; Weiter und Verwerfen', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake);
      final int before = fake.notes.length;
      await _openNotes(t);
      await _type(t, 'Nicht verlieren');
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await pumpFrames(t, 6);
      expect(find.text(SP.discardTitle), findsOneWidget);
      await t.tap(find.text(SP.keepEditing));
      await pumpFrames(t, 6);
      expect(find.text('Nicht verlieren'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await pumpFrames(t, 6);
      await t.tap(find.text(SP.discardConfirm));
      await pumpFrames(t, 8);
      expect(find.text(SP.noteSave), findsNothing);
      expect(fake.notes.length, before);
    });

    testWidgets('Zähler ab 1800, darüber „Zu lang“ und kein Speichern', (
      WidgetTester t,
    ) async {
      await _open(t, standardFake());
      await _openNotes(t);
      await _type(t, 'a' * 1799);
      expect(find.textContaining('Noch '), findsNothing);
      await _type(t, 'a' * 1850);
      expect(find.text(SP.noteCharsLeft(150)), findsOneWidget);
      await _type(t, 'a' * 2012);
      expect(find.text(SP.noteTooLong(12)), findsOneWidget);
      expect(_enabled(t, _primary(SP.noteSave)), isFalse);
    });

    testWidgets('Guard: Zielwechsel mit Text fragt, beim Speichern gesperrt', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake);
      await _openNotes(t);
      final PhysioUnsavedGuard guard = PhysioShellScope.maybeOf(
        t.element(find.text(SP.noteSave).first),
      )!.guard!;
      expect(guard.hasUnsavedChanges, isFalse);
      await _type(t, 'Entwurf');
      expect(guard.hasUnsavedChanges, isTrue);
      expect(guard.isBusy, isFalse);
      final Completer<void> gate = fake.hold('addNote');
      await t.tap(_primary(SP.noteSave));
      await pumpFrames(t, 2);
      expect(guard.isBusy, isTrue);
      gate.complete();
      await pumpFrames(t, 12);
      expect(guard.isBusy, isFalse);
      expect(guard.hasUnsavedChanges, isFalse);
    });

    testWidgets('große Schrift: Knopf steht im Inhalt, kein Überlauf', (
      WidgetTester t,
    ) async {
      await _open(t, standardFake(), size: const Size(390, 844), textScale: 2);
      await _openNotes(t);
      expect(t.takeException(), isNull);
      expect(find.text(SP.noteSave), findsOneWidget);
      await _type(t, 'Eine Notiz');
      await _tap(t, _primary(SP.noteSave), 12);
      expect(find.text(SP.noteSaved), findsOneWidget);
    });
  });

  group('Besprochen', () {
    testWidgets('Fehler: Frage bleibt offen, Text unter der Frage', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake);
      await _tap(t, find.text(SP.tileQuestions), 10);
      final int open = fake.questions.values.where((q) => !q.discussed).length;
      fake.failNext('setQuestionDiscussed', PhysioFakeBackend.offline);
      await t.tap(find.text(SP.markDiscussed).first);
      await pumpFrames(t, 8);
      expect(find.text(SP.questionSaveFailed), findsOneWidget);
      expect(
        fake.questions.values.where((q) => !q.discussed).length,
        open,
        reason: 'nichts gespeichert',
      );
      expect(find.text(SP.markDiscussed), findsNWidgets(open));
      // Nochmal: jetzt klappt es und die Zeile wechselt die Gruppe.
      await t.tap(find.text(SP.markDiscussed).first);
      await pumpFrames(t, 8);
      expect(find.text(SP.questionSaveFailed), findsNothing);
      expect(find.text(SP.markDiscussed), findsNWidgets(open - 1));
    });

    testWidgets('nur die betroffene Frage ist gesperrt, danach Wieder öffnen', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake);
      await _tap(t, find.text(SP.tileQuestions), 10);
      final Completer<void> gate = fake.hold('setQuestionDiscussed');
      await t.tap(find.text(SP.markDiscussed).first);
      await pumpFrames(t, 2);
      final Iterable<SecondaryButton> buttons = t.widgetList<SecondaryButton>(
        find.widgetWithText(SecondaryButton, SP.markDiscussed),
      );
      expect(buttons.where((b) => b.busy).length, 1);
      gate.complete();
      await pumpFrames(t, 8);
      expect(find.text(SP.reopen), findsWidgets);
      final int discussed = fake.questions.values
          .where((q) => q.discussed)
          .length;
      await t.tap(find.text(SP.reopen).first);
      await pumpFrames(t, 8);
      expect(
        fake.questions.values.where((q) => q.discussed).length,
        discussed - 1,
      );
    });
  });

  group('Historie', () {
    testWidgets('Jonas: eine aktive Karte mit allen Zeilen', (
      WidgetTester t,
    ) async {
      await _open(t, standardFake());
      await _openHistory(t);
      expect(find.byType(HistoryPage), findsOneWidget);
      expect(find.text('Kreuzband'), findsWidgets);
      expect(find.text(SP.injuryActive), findsOneWidget);
      expect(find.text(SP.histTraining), findsOneWidget);
      expect(find.text(SP.histPain), findsOneWidget);
      expect(find.text(SP.histPhases), findsOneWidget);
      expect(find.text(SP.histNotes), findsOneWidget);
      expect(find.textContaining('seit '), findsOneWidget);
      expect(find.text(SP.newInjuryTitle), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('Mia: aktive zuerst, die frühere abgeschlossen ohne Chip', (
      WidgetTester t,
    ) async {
      await _open(t, standardFake(), patient: 'Mia', practiceTab: true);
      await _openHistory(t);
      expect(find.text(SP.injuryActive), findsOneWidget);
      expect(find.text('Schulter'), findsOneWidget);
      final double active = t.getTopLeft(find.text(SP.injuryActive)).dy;
      final double old = t.getTopLeft(find.text('Schulter')).dy;
      expect(active, lessThan(old));
      expect(find.textContaining(' bis '), findsOneWidget);
    });

    testWidgets('Detail: Verlauf, Phasen, Notizen; Fokus kehrt zurück', (
      WidgetTester t,
    ) async {
      await _open(t, standardFake(), patient: 'Mia', practiceTab: true);
      await _openHistory(t);
      await _tap(t, find.text('Schulter'), 10);
      expect(find.text(SP.painCourse), findsOneWidget);
      expect(find.byType(PainBars), findsOneWidget);
      expect(find.text(SP.painCourseWeekly), findsOneWidget);
      // „Alle Werte“: je Woche eine Zeile (vier Wochen, weniger als sieben).
      await t.ensureVisible(find.text(SP.allValues));
      await t.pump();
      expect(find.text(SP.allValues), findsOneWidget);
      expect(find.textContaining('ab ', findRichText: true), findsNWidgets(4));
      expect(find.text(SP.showAll), findsNothing);
      expect(find.text(SP.phasesHeading), findsWidgets);
      expect(find.text('Mobilisation'), findsOneWidget);
      expect(find.text('Kräftigung'), findsOneWidget);
      expect(find.text(SP.notesHeading), findsWidgets);
      expect(find.text('Beweglichkeit wieder frei.'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await pumpFrames(t, 8);
      expect(find.text(SP.painCourse), findsNothing);
    });

    testWidgets('Detail: „Alle Werte“ je Tag, zuerst sieben, dann alle', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final LocalDay today = LocalDay.from(fixedClock());
      for (int i = 1; i <= 12; i++) {
        fake.checkups.add(
          FakeCheckupRow(
            id: 'dc-x$i',
            patientId: 'pat-jonas',
            injuryId: 'inj-pat-jonas',
            value: CheckupDay(
              day: today.addDays(-i - 3),
              pain: i % 10,
              wellbeing: 3,
              motivation: 3,
              swelling: 0,
              limitations: DailyLimitation.none,
              mood: 3,
            ),
          ),
        );
      }
      await _open(t, fake);
      await _openHistory(t);
      await _tap(t, find.text('Kreuzband').first, 10);
      await t.ensureVisible(find.text(SP.allValues));
      await t.pump();
      expect(find.text(SP.showAll), findsOneWidget);
      final int shown = find
          .textContaining(RegExp(r'^(Mo|Di|Mi|Do|Fr|Sa|So), '))
          .evaluate()
          .length;
      expect(shown, 7);
      await _tap(t, find.text(SP.showAll), 4);
      expect(find.text(SP.showAll), findsNothing);
      expect(
        find
            .textContaining(RegExp(r'^(Mo|Di|Mi|Do|Fr|Sa|So), '))
            .evaluate()
            .length,
        greaterThan(7),
      );
    });

    testWidgets('Fehler beim Laden: Karte mit „Nochmal versuchen“', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      fake.failNext('loadInjuryHistory', PhysioFakeBackend.offline);
      await _open(t, fake);
      await _openHistory(t);
      expect(find.text(SP.historyLoadFailed), findsOneWidget);
      // „Neue Verletzung“ ist ohne Liste nicht möglich.
      expect(
        t.widget<SecondaryButton>(_secondary(SP.newInjuryTitle)).onPressed,
        isNull,
      );
      await t.tap(_secondary(SP.retry));
      await pumpFrames(t, 10);
      expect(find.text(SP.historyLoadFailed), findsNothing);
      expect(find.text(SP.injuryActive), findsOneWidget);
    });

    testWidgets('Ida ohne aktive Verletzung: Karte ohne Chip, kein Fehler', (
      WidgetTester t,
    ) async {
      await _open(t, standardFake(), patient: 'Ida');
      await _openHistory(t);
      expect(find.text('Ellenbogen'), findsOneWidget);
      expect(find.text(SP.injuryActive), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('Zugang gelöscht: Hinweis, kein „Neue Verletzung“', (
      WidgetTester t,
    ) async {
      await _open(t, standardFake(), patient: 'Eva');
      await _openHistory(t);
      expect(find.text(SP.historyDataDeleted), findsOneWidget);
      expect(find.text(SP.newInjuryTitle), findsNothing);
    });

    testWidgets('Handy 320 dp bei 200 %: kein Überlauf', (
      WidgetTester t,
    ) async {
      await _open(
        t,
        standardFake(),
        size: const Size(320, 568),
        textScale: 2,
        patient: 'Mia',
        practiceTab: true,
      );
      await _openHistory(t);
      expect(t.takeException(), isNull);
      expect(find.text(SP.newInjuryTitle), findsOneWidget);
    });
  });

  group('Neue Verletzung', () {
    Future<void> openPanel(WidgetTester t) async {
      await _tap(t, _secondary(SP.newInjuryTitle), 10);
    }

    testWidgets('Panel: Fokus im Feld, Knopf aus bis Eingabe, Hinweis', (
      WidgetTester t,
    ) async {
      await _open(t, standardFake());
      await _openHistory(t);
      await openPanel(t);
      expect(find.text(SP.newInjuryCloses('Kreuzband')), findsOneWidget);
      expect(find.text(SP.referenceDateToday), findsOneWidget);
      expect(find.text(SP.referenceDateHint), findsOneWidget);
      expect(_enabled(t, _primary(SP.newInjuryCreate)), isFalse);
      final EditableText field = t.widget(find.byType(EditableText).last);
      expect(field.focusNode.hasFocus, isTrue);
      await _type(t, 'Schulter');
      expect(_enabled(t, _primary(SP.newInjuryCreate)), isTrue);
    });

    testWidgets('Rückfrage: Abbrechen legt nichts an, Anlegen wechselt', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake);
      await _openHistory(t);
      await openPanel(t);
      await _type(t, 'Schulter');
      await t.tap(_primary(SP.newInjuryCreate));
      await pumpFrames(t, 8);
      expect(find.text(SP.closeInjuryTitle('Kreuzband')), findsOneWidget);
      expect(find.text(SP.closeInjuryBody), findsOneWidget);
      await t.tap(find.text(SP.cancel));
      await pumpFrames(t, 8);
      expect(fake.calls['startNewInjury'], isNull);
      await t.tap(_primary(SP.newInjuryCreate));
      await pumpFrames(t, 8);
      await t.tap(
        find.descendant(
          of: find.byType(CuraDialog),
          matching: find.text(SP.newInjuryCreate),
        ),
      );
      await pumpFrames(t, 16);
      expect(fake.calls['startNewInjury'], 1);
      // Zurück in der Übersicht, mit Snackbar; die Kachel kennt die neue
      // Verletzung.
      expect(find.byType(HistoryPage), findsNothing);
      expect(find.text(SP.newInjuryCreated), findsOneWidget);
      expect(find.textContaining('Schulter'), findsWidgets);
      expect(t.takeException(), isNull);
    });

    testWidgets('Doppeltipp auf den Dialog: ein Aufruf', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake);
      await _openHistory(t);
      await openPanel(t);
      await _type(t, 'Schulter');
      final Completer<void> gate = fake.hold('startNewInjury');
      await t.tap(_primary(SP.newInjuryCreate));
      await pumpFrames(t, 8);
      await t.tap(
        find.descendant(
          of: find.byType(CuraDialog),
          matching: find.text(SP.newInjuryCreate),
        ),
      );
      await pumpFrames(t, 2);
      // Läuft: Knopf gesperrt, Panel nicht schließbar.
      await t.tap(_primary(SP.newInjuryCreate).first);
      await pumpFrames(t, 2);
      expect(fake.calls['startNewInjury'], 1);
      expect(find.text(SP.closeInjuryTitle('Kreuzband')), findsNothing);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await pumpFrames(t, 4);
      expect(find.text(SP.discardTitle), findsNothing);
      gate.complete();
      await pumpFrames(t, 16);
      expect(fake.calls['startNewInjury'], 1);
    });

    testWidgets('Fehler: Eingaben bleiben, Wiederholung ohne neue Rückfrage', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake);
      await _openHistory(t);
      await openPanel(t);
      await _type(t, 'Schulter');
      fake.failNext('startNewInjury', PhysioFakeBackend.offline);
      await t.tap(_primary(SP.newInjuryCreate));
      await pumpFrames(t, 8);
      await t.tap(
        find.descendant(
          of: find.byType(CuraDialog),
          matching: find.text(SP.newInjuryCreate),
        ),
      );
      await pumpFrames(t, 8);
      expect(find.text(SP.offlineTitle), findsOneWidget);
      expect(find.text('Schulter'), findsOneWidget);
      await t.tap(_secondary(SP.retry));
      await pumpFrames(t, 16);
      expect(fake.calls['startNewInjury'], 2);
      expect(find.byType(HistoryPage), findsNothing);
    });

    testWidgets('inzwischen gewechselt: Hinweis, Neu laden, Eingaben bleiben', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake);
      await _openHistory(t);
      await openPanel(t);
      await _type(t, 'Schulter');
      // Eine andere Person wechselt vorher.
      final LocalDay today = LocalDay.from(fixedClock());
      fake.injuries['inj-pat-jonas']!.closedOn = today;
      fake.injuries['inj-fremd'] = FakeInjuryRow(
        id: 'inj-fremd',
        patientId: 'pat-jonas',
        label: 'Sprunggelenk',
        referenceDate: today,
        startedOn: today,
      );
      await t.tap(_primary(SP.newInjuryCreate));
      await pumpFrames(t, 8);
      await t.tap(
        find.descendant(
          of: find.byType(CuraDialog),
          matching: find.text(SP.newInjuryCreate),
        ),
      );
      await pumpFrames(t, 8);
      expect(find.text(SP.injurySwitchedTitle), findsOneWidget);
      expect(find.text(SP.injurySwitchedBody), findsOneWidget);
      expect(find.text('Schulter'), findsOneWidget);
      await t.tap(_secondary(SP.reload));
      await pumpFrames(t, 12);
      expect(find.text(SP.injurySwitchedTitle), findsNothing);
      expect(find.text(SP.newInjuryCloses('Sprunggelenk')), findsOneWidget);
      expect(find.text('Schulter'), findsOneWidget);
      expect(_enabled(t, _primary(SP.newInjuryCreate)), isTrue);
    });

    testWidgets('große Schrift am Handy: Knopf im Inhalt, kein Überlauf', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake, size: const Size(390, 844), textScale: 2);
      await _openHistory(t);
      await openPanel(t);
      expect(t.takeException(), isNull);
      await _type(t, 'Schulter');
      expect(_primary(SP.newInjuryCreate), findsOneWidget);
      await _tap(t, _primary(SP.newInjuryCreate));
      expect(find.text(SP.closeInjuryTitle('Kreuzband')), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('Schließen mit Eingaben fragt nach', (WidgetTester t) async {
      await _open(t, standardFake());
      await _openHistory(t);
      await openPanel(t);
      await _type(t, 'Schulter');
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await pumpFrames(t, 6);
      expect(find.text(SP.discardTitle), findsOneWidget);
      await t.tap(find.text(SP.discardConfirm));
      await pumpFrames(t, 8);
      expect(find.text(SP.newInjuryCreate), findsNothing);
    });

    testWidgets('Vorlage füllt die Verletzung; Datum entfernen', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake);
      await _openHistory(t);
      await openPanel(t);
      await t.tap(find.text(SP.templateLabel));
      await pumpFrames(t, 10);
      final String name = fake.templates.first.name;
      await t.tap(find.text(name).first);
      await pumpFrames(t, 8);
      expect(find.text(SP.injuryFromTemplate), findsOneWidget);
      expect(_enabled(t, _primary(SP.newInjuryCreate)), isTrue);
    });

    testWidgets('Ohne aktive Verletzung: keine Rückfrage zum Abschließen', (
      WidgetTester t,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await _open(t, fake, patient: 'Ida');
      await _openHistory(t);
      await openPanel(t);
      expect(find.textContaining('wird heute abgeschlossen'), findsNothing);
      await _type(t, 'Handgelenk');
      await t.tap(_primary(SP.newInjuryCreate));
      await pumpFrames(t, 16);
      expect(fake.calls['startNewInjury'], 1);
      expect(find.byType(SideNav), findsOneWidget);
    });
  });
}
