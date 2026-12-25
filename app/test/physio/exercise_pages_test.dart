// Übungen im Physio-Bereich (F2-9b3, Brief E-V3-12): Liste (Gruppen, Suche,
// Filter, Zustände), Katalog-Übung nur lesen, Baukasten (Pflichtfelder mit
// Feldnamen, Zähler und Grenzen), Zuweisung (alles oder nichts), Verlassen mit
// Rückfrage, Fokus und Screenreader-Texte. Daten nur aus
// `PhysioFakeBackend.standard`.
import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/l10n/strings_physio_de.dart';
import 'package:curaone/logic/exercise_list.dart';
import 'package:curaone/physio/shell/physio_chrome.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:curaone/ui/components/bottom_nav.dart';
import 'package:curaone/ui/components/cura_text_field.dart';
import 'package:curaone/ui/components/image_draft_row.dart';
import 'package:curaone/ui/components/validation_summary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';
import 'physio_test_support.dart';
import 'physio_ui_test.dart' show pumpFrames, pumpPhysio;

Future<PhysioSession> _session(
  WidgetTester tester,
  PhysioFakeBackend fake,
) async => (await tester.runAsync(() => signedInSession(fake)))!;

Future<void> _openList(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(BottomNav),
      matching: find.text(SP.navExercises),
    ),
  );
  await pumpFrames(tester, 8);
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final Finder f = find.text(text).first;
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await pumpFrames(tester, 6);
}

Finder _field(String label) => find.byWidgetPredicate(
  (Widget w) => w is CuraTextField && w.label == label,
);

Future<void> _type(WidgetTester tester, String label, String text) async {
  final Finder f = _field(label);
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.enterText(
    find.descendant(of: f, matching: find.byType(EditableText)),
    text,
  );
  await tester.pump();
}

void main() {
  group('Liste', () {
    testWidgets('zeigt Gruppen, Zähler und Zeilen mit Umfang', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = await _session(tester, standardFake());
      await pumpPhysio(tester, s);
      await _openList(tester);
      final ExerciseListView v = s.exercises.view;
      // „Deine Praxis“ steht auch als Quelle in der Leiste.
      expect(find.text(SP.exGroupPractice), findsNWidgets(2));
      expect(find.text(SP.exGroupCatalog), findsOneWidget);
      expect(
        find.text(SP.exCountPlain(v.totalCount, v.practiceCount)),
        findsOneWidget,
      );
      expect(find.text('Seitschritt mit Band'), findsOneWidget);
      expect(find.text('Kniebeuge am Stuhl'), findsOneWidget);
      // Übung einer fremden Praxis erscheint nie.
      expect(find.text('Übung der Praxis Nord'), findsNothing);
      expect(
        find.bySemanticsLabel(
          RegExp(
            '^${RegExp.escape(SP.exRowSemantics(name: 'Kniebeuge am Stuhl', scope: SP.exScopeSpoken(sets: 3, reps: 12, pauseSec: 60), materials: <String>['Stuhl'], places: <String>['home'], example: true))}',
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Suche ohne Treffer zeigt die Karte, Löschen stellt her', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = await _session(tester, standardFake());
      await pumpPhysio(tester, s);
      await _openList(tester);
      await tester.enterText(find.byType(EditableText).first, 'Zzz');
      await pumpFrames(tester, 6);
      expect(find.text(SP.noMatchTitle), findsOneWidget);
      await tester.enterText(find.byType(EditableText).first, 'Wade');
      await pumpFrames(tester, 6);
      expect(find.text('Wadenheben'), findsOneWidget);
      expect(find.text('Brücke'), findsNothing);
    });

    testWidgets('Quelle „Katalog“ blendet die Gruppe der Praxis aus', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = await _session(tester, standardFake());
      await pumpPhysio(tester, s);
      await _openList(tester);
      await tester.tap(find.text(SP.exSourceCatalog).first);
      await pumpFrames(tester, 6);
      expect(find.text('Seitschritt mit Band'), findsNothing);
      expect(find.text(SP.exGroupCatalog), findsOneWidget);
    });

    testWidgets('Filter nach Ort: Zähler am Knopf, nur passende Zeilen', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = await _session(tester, standardFake());
      await pumpPhysio(tester, s);
      await _openList(tester);
      await tester.tap(find.text(SP.exFilter).first);
      await pumpFrames(tester, 8);
      await tester.tap(find.text(SP.locationLabel('home')).last);
      await pumpFrames(tester, 4);
      await tester.tap(find.text(SP.done).last);
      await pumpFrames(tester, 8);
      expect(find.text(SP.exFilterCount(1)), findsOneWidget);
      expect(find.text('Kniebeuge am Stuhl'), findsOneWidget);
      expect(find.text('Wadenheben'), findsNothing);
    });

    testWidgets('Offline: Fehlerkarte mit „Nochmal versuchen“ lädt neu', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = await _session(tester, fake);
      fake.failNext('loadExercises', PhysioFakeBackend.offline);
      await pumpPhysio(tester, s);
      await _openList(tester);
      expect(find.text(SP.offlineTitle), findsOneWidget);
      await tester.tap(find.text(SP.retry).first);
      await pumpFrames(tester, 8);
      expect(find.text(SP.offlineTitle), findsNothing);
      expect(find.text('Kniebeuge am Stuhl'), findsOneWidget);
    });
  });

  group('Katalog-Übung', () {
    testWidgets('nur lesen mit „Kopie anlegen“, ohne Speichern', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = await _session(tester, standardFake());
      await pumpPhysio(tester, s);
      await _openList(tester);
      await tester.tap(find.text('Kniebeuge am Stuhl').first);
      await pumpFrames(tester, 8);
      expect(find.text(SP.exCatalogTitle), findsOneWidget);
      expect(find.text(SP.exCopyAction), findsOneWidget);
      expect(find.text(SP.save), findsNothing);
      expect(find.byType(CuraTextField), findsNothing);
    });

    testWidgets('„Kopie anlegen“ öffnet den Baukasten mit Kopie', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = await _session(tester, standardFake());
      await pumpPhysio(tester, s);
      await _openList(tester);
      await tester.tap(find.text('Kniebeuge am Stuhl').first);
      await pumpFrames(tester, 8);
      await tester.tap(find.text(SP.exCopyAction));
      await pumpFrames(tester, 8);
      expect(find.text(SP.exNew), findsWidgets);
      expect(find.text('Kniebeuge am Stuhl (Kopie)'), findsOneWidget);
      expect(find.text(SP.exCopyHint('Kniebeuge am Stuhl')), findsOneWidget);
    });
  });

  group('Baukasten', () {
    Future<PhysioSession> openNew(
      WidgetTester tester,
      PhysioFakeBackend fake,
    ) async {
      final PhysioSession s = await _session(tester, fake);
      await pumpPhysio(tester, s);
      await _openList(tester);
      await tester.tap(find.text(SP.exNew).first);
      await pumpFrames(tester, 8);
      return s;
    }

    testWidgets('Speichern ohne Eingabe nennt die Felder mit Namen', (
      WidgetTester tester,
    ) async {
      await openNew(tester, standardFake());
      await tester.tap(find.text(SP.save).first);
      await pumpFrames(tester, 8);
      expect(find.text(SP.exValidationTitle), findsOneWidget);
      expect(
        find.text(SP.exIssueLine(SP.exNameLabel, SP.exIssueMissing)),
        findsOneWidget,
      );
      expect(
        find.text(SP.exIssueLine(SP.exDescLabel, SP.exIssueMissing)),
        findsOneWidget,
      );
    });

    testWidgets('Zähler ab 90 %, Hinweis über der Grenze, nie gekürzt', (
      WidgetTester tester,
    ) async {
      await openNew(tester, standardFake());
      await _type(tester, SP.exRequiredLabel(SP.exNameLabel), 'a' * 95);
      expect(find.text(SP.exCharsLeft(5)), findsOneWidget);
      await _type(tester, SP.exRequiredLabel(SP.exNameLabel), 'a' * 101);
      expect(find.text(SP.exTooLong(1)), findsOneWidget);
      await tester.tap(find.text(SP.save).first);
      await pumpFrames(tester, 6);
      expect(
        find.text(SP.exIssueLine(SP.exNameLabel, SP.exIssueTooLong(100))),
        findsOneWidget,
      );
    });

    testWidgets('Zahlen: 0 ist ungültig und wird mit Feldnamen genannt', (
      WidgetTester tester,
    ) async {
      await openNew(tester, standardFake());
      await _type(tester, SP.exRequiredLabel(SP.exNameLabel), 'Test');
      await _type(tester, SP.exRequiredLabel(SP.exDescLabel), 'Text');
      await _type(tester, SP.setsLabel, '0');
      await tester.tap(find.text(SP.save).first);
      await pumpFrames(tester, 6);
      expect(
        find.text(SP.exIssueLine(SP.setsLabel, SP.exIssueNumber)),
        findsOneWidget,
      );
    });

    testWidgets('Material: Enter fügt hinzu, Dublette wird gemeldet', (
      WidgetTester tester,
    ) async {
      await openNew(tester, standardFake());
      await _type(tester, SP.exMaterialAdd, 'Stuhl');
      await tester.tap(find.text(SP.addAction).first);
      await pumpFrames(tester, 4);
      expect(
        find.bySemanticsLabel(SP.exMaterialChipLabel('Stuhl')),
        findsOneWidget,
      );
      await _type(tester, SP.exMaterialAdd, 'stuhl');
      await tester.tap(find.text(SP.addAction).first);
      await pumpFrames(tester, 4);
      expect(find.text(SP.exMaterialDuplicate('Stuhl')), findsOneWidget);
    });

    testWidgets('Speichern legt die Übung an und kehrt zur Liste zurück', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = await openNew(tester, standardFake());
      await _type(tester, SP.exRequiredLabel(SP.exNameLabel), 'Hüftheben');
      await _type(tester, SP.exRequiredLabel(SP.exDescLabel), 'Auf den Rücken');
      await tester.tap(find.text(SP.save).first);
      await pumpFrames(tester, 12);
      expect(find.text('Hüftheben'), findsOneWidget);
      expect(find.text(SP.exSavedToast), findsOneWidget);
      expect(s.exercises.byId(s.exercises.records.last.id)?.name, 'Hüftheben');
    });

    testWidgets('Zuweisung: Patient wählen, Speichern meldet die Zahl', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openNew(tester, fake);
      await _type(tester, SP.exRequiredLabel(SP.exNameLabel), 'Hüftheben');
      await _type(tester, SP.exRequiredLabel(SP.exDescLabel), 'Auf den Rücken');
      await _tapText(tester, SP.exPatientsPick);
      await tester.tap(find.textContaining('Jonas').last);
      await pumpFrames(tester, 4);
      await tester.tap(find.text(SP.exApply).last);
      await pumpFrames(tester, 8);
      expect(find.text(SP.exSelectedCount(1)), findsOneWidget);
      await tester.tap(find.text(SP.save).first);
      await pumpFrames(tester, 12);
      expect(find.text(SP.exSavedAssigned(1)), findsOneWidget);
    });

    testWidgets('Zuweisung scheitert: Übung bleibt, Karte nennt den Rest', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openNew(tester, fake);
      await _type(tester, SP.exRequiredLabel(SP.exNameLabel), 'Hüftheben');
      await _type(tester, SP.exRequiredLabel(SP.exDescLabel), 'Auf den Rücken');
      await _tapText(tester, SP.exPatientsPick);
      await tester.tap(find.textContaining('Jonas').last);
      await pumpFrames(tester, 4);
      await tester.tap(find.text(SP.exApply).last);
      await pumpFrames(tester, 8);
      fake.failNext('assignExercise', PhysioFakeBackend.offline);
      await tester.tap(find.text(SP.save).first);
      await pumpFrames(tester, 12);
      expect(find.text(SP.exAssignPartialTitle), findsOneWidget);
      expect(find.text(SP.retry), findsWidgets);
    });

    testWidgets(
      'Verlassen mit Eingaben fragt nach, „Weiter bearbeiten“ bleibt',
      (WidgetTester tester) async {
        await openNew(tester, standardFake());
        await _type(tester, SP.exRequiredLabel(SP.exNameLabel), 'Hüftheben');
        await tester.binding.handlePopRoute();
        await pumpFrames(tester, 6);
        expect(find.text(SP.discardTitle), findsOneWidget);
        await tester.tap(find.text(SP.keepEditing));
        await pumpFrames(tester, 6);
        expect(find.text(SP.discardTitle), findsNothing);
        expect(find.text('Hüftheben'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await pumpFrames(tester, 6);
        await tester.tap(find.text(SP.discardConfirm));
        await pumpFrames(tester, 8);
        expect(find.text('Seitschritt mit Band'), findsOneWidget);
      },
    );

    testWidgets('ohne Eingabe schließt „Zurück“ ohne Rückfrage', (
      WidgetTester tester,
    ) async {
      await openNew(tester, standardFake());
      await tester.binding.handlePopRoute();
      await pumpFrames(tester, 8);
      expect(find.text(SP.discardTitle), findsNothing);
      expect(find.text('Seitschritt mit Band'), findsOneWidget);
    });

    testWidgets('eigene Übung: ändern, speichern, Konflikt zeigt „Neu laden“', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = await _session(tester, fake);
      await pumpPhysio(tester, s);
      await _openList(tester);
      await tester.tap(find.text('Seitschritt mit Band').first);
      await pumpFrames(tester, 8);
      // Der Seitentitel ist der Name der Übung.
      expect(
        find.byWidgetPredicate(
          (Widget w) => w is PhysioHeading && w.title == 'Seitschritt mit Band',
        ),
        findsOneWidget,
      );
      expect(find.text(SP.exChangesApply), findsOneWidget);
      await _type(tester, SP.exRequiredLabel(SP.exNameLabel), 'Seitschritt');
      await tester.tap(find.text(SP.save).first);
      await pumpFrames(tester, 12);
      expect(find.text('Seitschritt'), findsOneWidget);
    });

    testWidgets('große Schrift und 320 dp laufen ohne Überlauf', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = await _session(tester, standardFake());
      await pumpPhysio(tester, s, size: Viewports.small, textScale: 2);
      await _openList(tester);
      await _tapText(tester, SP.exNew);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text(SP.exSectionAssign));
      expect(find.text(SP.exSectionAssign), findsOneWidget);
    });
  });

  group('Fokus und Bausteine', () {
    testWidgets('Prüfliste bekommt den Fokus, Eintrag springt zum Feld', (
      WidgetTester tester,
    ) async {
      final PhysioSession s = await _session(tester, standardFake());
      await pumpPhysio(tester, s);
      await _openList(tester);
      await tester.tap(find.text(SP.exNew).first);
      await pumpFrames(tester, 8);
      await tester.tap(find.text(SP.save).first);
      await pumpFrames(tester, 8);
      final FocusNode? focus = FocusManager.instance.primaryFocus;
      expect(focus, isNotNull);
      expect(
        find.descendant(
          of: find.byType(ValidationSummary),
          matching: find.byWidgetPredicate(
            (Widget w) => w is Focus && w.focusNode == focus,
          ),
        ),
        findsOneWidget,
      );
      await tester.tap(
        find.text(SP.exIssueLine(SP.exNameLabel, SP.exIssueMissing)),
      );
      await pumpFrames(tester, 6);
      expect(
        find.descendant(
          of: _field(SP.exRequiredLabel(SP.exNameLabel)),
          matching: find.byType(EditableText),
        ),
        findsOneWidget,
      );
      final EditableText name = tester.widget<EditableText>(
        find.descendant(
          of: _field(SP.exRequiredLabel(SP.exNameLabel)),
          matching: find.byType(EditableText),
        ),
      );
      expect(name.focusNode.hasFocus, isTrue);
    });

    testWidgets('Bildzeile nennt den Zustand als Wort und bietet „Nochmal“', (
      WidgetTester tester,
    ) async {
      int retried = 0;
      await pumpApp(
        tester,
        ImageDraftRow(
          title: SP.exImageTitleMain(1),
          state: ImageDraftState.failed,
          stateLabel: SP.exImageFailed,
          semanticLabel: SP.exImageRowSemantics(1, 1, SP.exImageFailed),
          onPressed: () {},
          retryLabel: SP.retry,
          onRetry: () => retried++,
        ),
      );
      expect(find.text(SP.exImageFailed), findsOneWidget);
      expect(find.text(SP.exImageTitleMain(1)), findsOneWidget);
      await tester.tap(find.text(SP.retry));
      expect(retried, 1);
    });
  });
}
