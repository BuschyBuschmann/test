// Plan-Editor (Ergänzung 6, 9; F2-7d1): Zustände, Verschieben, Speichern,
// Konflikt, Sitzungsablauf, Verlassen-Dialog, abgeschlossener Plan, Rechner und
// Handy. Daten nur aus `PhysioFakeBackend.standard` (Jonas Keller: Phasen
// „Aufbau“ und „Belastung“, aktuelle Phase „Belastung“).
import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/l10n/strings_physio_de.dart';
import 'package:curaone/physio/shell/physio_chrome.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';
import 'physio_test_support.dart';
import 'physio_ui_test.dart' show pumpFrames, pumpPhysio;

const String kKniebeuge = 'Kniebeuge am Stuhl';
const String kWaden = 'Wadenheben';
const String kBruecke = 'Brücke';

Future<void> openPlan(
  WidgetTester tester,
  PhysioSession session, {
  Size size = Viewports.phone,
  String patient = 'Jonas Keller',
  double textScale = 1,
}) async {
  await pumpPhysio(tester, session, size: size, textScale: textScale);
  final Finder who = find.textContaining(patient).first;
  await tester.ensureVisible(who);
  await tester.pump();
  await tester.tap(who);
  await pumpFrames(tester, 6);
  final Finder plan = find.text(SP.editPlan);
  await tester.ensureVisible(plan);
  await tester.pump();
  await tester.tap(plan);
  await pumpFrames(tester, 8);
}

Future<PhysioSession> session(
  PhysioFakeBackend fake,
  WidgetTester tester,
) async => (await tester.runAsync(() => signedInSession(fake)))!;

Finder button(String label) => find.widgetWithText(PrimaryButton, label);

double top(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text).first).dy;

void main() {
  group('Laden und Zustände', () {
    testWidgets('zeigt Phasen, Positionen und die aktuelle Phase', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openPlan(tester, await session(fake, tester));
      expect(find.text('Aufbau'), findsOneWidget);
      expect(find.text('Belastung'), findsOneWidget);
      expect(find.text(kKniebeuge), findsOneWidget);
      expect(find.text(SP.currentPhaseMark), findsOneWidget);
      expect(find.text(SP.planUnsaved), findsNothing);
      final Finder save = find.widgetWithText(PrimaryButton, SP.save);
      expect(tester.widget<PrimaryButton>(save).onPressed, isNull);
    });

    testWidgets('Ladefehler: Hinweis und Nochmal versuchen', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = await session(fake, tester);
      fake.failNext('loadPlanForEdit', PhysioFakeBackend.offline);
      await openPlan(tester, s);
      expect(find.text(SP.offlineTitle), findsOneWidget);
      await tester.tap(find.text(SP.retry));
      await pumpFrames(tester, 6);
      expect(find.text(kKniebeuge), findsOneWidget);
    });

    testWidgets('leerer Plan: Phase hinzufügen und Vorlage übernehmen', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openPlan(tester, await session(fake, tester), patient: 'Lea');
      expect(find.text(SP.planEmptyTitle), findsOneWidget);
      expect(find.text(SP.addPhase), findsOneWidget);
      await tester.tap(find.text(SP.applyTemplate));
      await pumpFrames(tester, 8);
      await tester.tap(find.textContaining('Kreuzband Basis').first);
      await pumpFrames(tester, 8);
      expect(find.text('Aufbau'), findsOneWidget);
      expect(find.text(SP.planEmptyTitle), findsNothing);
      // „Vorlage übernehmen“ gibt es nur bei leerem Plan.
      expect(find.text(SP.applyTemplate), findsNothing);
      expect(find.text(SP.planUnsaved), findsOneWidget);
    });

    testWidgets('Verletzung abgeschlossen: kein Plan, nichts zu bearbeiten', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await pumpPhysio(tester, await session(fake, tester));
      await tester.tap(find.textContaining('Ida').first);
      await pumpFrames(tester, 6);
      // E-V3-11: ohne aktive Verletzung gibt es nichts zu bearbeiten, die
      // Übersicht zeigt Hinweis und Historie statt „Plan bearbeiten“.
      expect(find.text(SP.noInjury), findsWidgets);
      expect(find.text(SP.editPlan), findsNothing);
      expect(find.text(SP.openHistory), findsOneWidget);
    });

    testWidgets(
      'plan_closed beim Speichern: nur lesen, Entwurf bleibt sichtbar',
      (WidgetTester tester) async {
        final PhysioFakeBackend fake = standardFake();
        await openPlan(tester, await session(fake, tester));
        await tester.tap(find.text(kKniebeuge));
        await pumpFrames(tester, 8);
        await tester.tap(find.widgetWithText(SecondaryButton, SP.moveDown));
        await pumpFrames(tester, 6);
        await tester.tap(find.text(SP.done));
        await pumpFrames(tester, 8);
        fake.plans['plan-pat-jonas']!.closed = true;
        await tester.tap(find.widgetWithText(PrimaryButton, SP.save));
        await pumpFrames(tester, 10);
        expect(find.text(SP.closedTitle), findsOneWidget);
        expect(find.text(SP.save), findsNothing);
        expect(find.text(SP.addPhase), findsNothing);
        expect(find.text(kKniebeuge), findsOneWidget);
      },
    );
  });

  group('Lesemodus: Panel ohne leere Felder', () {
    testWidgets('abgeschlossener Plan: kein leeres Pausen- und Hinweisfeld', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openPlan(
        tester,
        await session(fake, tester),
        size: const Size(1280, 800),
      );
      await tester.tap(find.text(kKniebeuge).first);
      await pumpFrames(tester, 8);
      // Bearbeitbar: beide Felder und der Eingabehinweis stehen da.
      expect(find.text(SP.pauseLabel), findsOneWidget);
      expect(find.text(SP.loadNoteLabel), findsOneWidget);
      await tester.tap(find.widgetWithText(SecondaryButton, SP.moveDown));
      await pumpFrames(tester, 6);
      fake.plans['plan-pat-jonas']!.closed = true;
      await tester.tap(find.widgetWithText(PrimaryButton, SP.save).first);
      await pumpFrames(tester, 10);
      expect(find.text(SP.closedTitle), findsOneWidget);
      expect(find.text(SP.setsLabel), findsOneWidget, reason: 'Panel offen');
      expect(find.text(SP.pauseLabel), findsNothing);
      expect(find.text(SP.loadNoteLabel), findsNothing);
      expect(find.text(SP.leaveEmptyHint), findsNothing);
    });
  });

  group('Verschieben', () {
    testWidgets('Nach unten im Panel ändert die Reihenfolge', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openPlan(tester, await session(fake, tester));
      expect(top(tester, kKniebeuge), lessThan(top(tester, kWaden)));
      await tester.tap(find.text(kKniebeuge));
      await pumpFrames(tester, 8);
      await tester.tap(find.widgetWithText(SecondaryButton, SP.moveDown));
      await pumpFrames(tester, 8);
      await tester.tap(find.text(SP.done));
      await pumpFrames(tester, 8);
      expect(top(tester, kWaden), lessThan(top(tester, kKniebeuge)));
      expect(find.text(SP.planUnsaved), findsOneWidget);
    });

    testWidgets(
      'Tastatur: Leertaste greift, Pfeil verschiebt, Escape bricht ab',
      (WidgetTester tester) async {
        final PhysioFakeBackend fake = standardFake();
        await openPlan(tester, await session(fake, tester));
        final Finder grip = find.bySemanticsLabel(
          RegExp('^${RegExp.escape(kKniebeuge)} verschieben'),
        );
        expect(grip, findsOneWidget);
        await tester.tap(grip);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await pumpFrames(tester, 3);
        expect(top(tester, kWaden), lessThan(top(tester, kKniebeuge)));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await pumpFrames(tester, 3);
        expect(top(tester, kKniebeuge), lessThan(top(tester, kWaden)));
        expect(find.text(SP.planUnsaved), findsNothing);
      },
    );

    testWidgets('Ziehen am Griff ordnet um', (WidgetTester tester) async {
      final PhysioFakeBackend fake = standardFake();
      await openPlan(tester, await session(fake, tester));
      final Finder grip = find.bySemanticsLabel(
        RegExp('^${RegExp.escape(kKniebeuge)} verschieben'),
      );
      final TestGesture g = await tester.startGesture(tester.getCenter(grip));
      await tester.pump(const Duration(milliseconds: 100));
      await g.moveBy(const Offset(0, 40));
      await tester.pump(const Duration(milliseconds: 100));
      await g.moveBy(const Offset(0, 60));
      await tester.pump(const Duration(milliseconds: 100));
      await g.up();
      await pumpFrames(tester, 6);
      expect(top(tester, kWaden), lessThan(top(tester, kKniebeuge)));
    });
  });

  group('Speichern', () {
    Future<void> makeDirty(WidgetTester tester) async {
      await tester.tap(find.text(kKniebeuge));
      await pumpFrames(tester, 8);
      await tester.tap(find.widgetWithText(SecondaryButton, SP.moveDown));
      await pumpFrames(tester, 6);
      await tester.tap(find.text(SP.done));
      await pumpFrames(tester, 8);
    }

    testWidgets('Erfolg: Version steigt, Liste wird neu geladen', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openPlan(tester, await session(fake, tester));
      await makeDirty(tester);
      final int before = fake.calls['loadPatientList'] ?? 0;
      await tester.tap(find.widgetWithText(PrimaryButton, SP.save));
      await pumpFrames(tester, 10);
      expect(fake.plans['plan-pat-jonas']!.version, 2);
      expect(find.text(SP.planSaved), findsOneWidget);
      expect(find.text(SP.planUnsaved), findsNothing);
      expect(fake.calls['loadPatientList'] ?? 0, greaterThan(before));
    });

    testWidgets(
      'Phase ohne Titel: Prüfliste nennt das Feld und springt dorthin',
      (WidgetTester tester) async {
        final PhysioFakeBackend fake = standardFake();
        await openPlan(tester, await session(fake, tester));
        await tester.ensureVisible(find.text(SP.addPhase));
        await tester.pump();
        await tester.tap(find.text(SP.addPhase));
        await pumpFrames(tester, 8);
        await tester.tap(find.text(SP.done));
        await pumpFrames(tester, 8);
        await tester.tap(find.widgetWithText(PrimaryButton, SP.save));
        await pumpFrames(tester, 8);
        expect(find.text(SP.validationTitle), findsOneWidget);
        final Finder entry = find.textContaining(
          SP.issueLine(SP.issueWherePhase(3), SP.fieldTitle, SP.issueMissing),
        );
        expect(entry, findsOneWidget);
        expect(fake.plans['plan-pat-jonas']!.version, 1);
        await tester.tap(entry);
        await pumpFrames(tester, 8);
        expect(find.text(SP.editPhase), findsOneWidget);
      },
    );

    testWidgets('Konflikt: Hinweis, Neu laden warnt und verwirft', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openPlan(tester, await session(fake, tester));
      await makeDirty(tester);
      fake.plans['plan-pat-jonas']!.version = 5;
      await tester.tap(find.widgetWithText(PrimaryButton, SP.save));
      await pumpFrames(tester, 8);
      expect(find.text(SP.conflictTitle), findsOneWidget);
      expect(find.text(SP.planUnsaved), findsOneWidget);
      await tester.tap(find.widgetWithText(SecondaryButton, SP.reload));
      await pumpFrames(tester, 8);
      expect(find.text(SP.reloadDiscardBody), findsOneWidget);
      // „Weiter bearbeiten“ behält den Entwurf.
      await tester.tap(find.text(SP.keepEditing));
      await pumpFrames(tester, 8);
      expect(find.text(SP.planUnsaved), findsOneWidget);
      await tester.tap(find.widgetWithText(SecondaryButton, SP.reload));
      await pumpFrames(tester, 8);
      await tester.tap(find.widgetWithText(PrimaryButton, SP.reload));
      await pumpFrames(tester, 10);
      expect(find.text(SP.conflictTitle), findsNothing);
      expect(find.text(SP.planUnsaved), findsNothing);
    });

    testWidgets(
      'Antwort verloren: Bearbeiten bleibt möglich, Hinweis „unklar“',
      (WidgetTester tester) async {
        final PhysioFakeBackend fake = standardFake();
        await openPlan(tester, await session(fake, tester));
        await makeDirty(tester);
        fake.failNext('savePlan', PhysioFakeBackend.timeout, afterEffect: true);
        await tester.tap(find.widgetWithText(PrimaryButton, SP.save));
        await pumpFrames(tester, 10);
        expect(find.text(SP.planSaveUnclearBody), findsOneWidget);
        // Weiter bearbeiten ist nicht gesperrt.
        await tester.tap(find.text(kKniebeuge).first);
        await pumpFrames(tester, 8);
        final Finder up = find.widgetWithText(SecondaryButton, SP.moveUp);
        expect(tester.widget<SecondaryButton>(up).onPressed, isNotNull);
      },
    );

    testWidgets('Sitzung abgelaufen: Entwurf bleibt erhalten', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openPlan(tester, await session(fake, tester));
      await makeDirty(tester);
      fake.expireSession();
      await pumpFrames(tester, 8);
      await tester.tap(
        find.widgetWithText(PrimaryButton, SP.save),
        warnIfMissed: false,
      );
      await pumpFrames(tester, 10);
      // Die Anmeldung liegt darüber; der Plan darunter ist unverändert.
      expect(find.text(kWaden, skipOffstage: false), findsWidgets);
      expect(fake.plans['plan-pat-jonas']!.version, 1);
    });
  });

  group('Verlassen', () {
    testWidgets('Dialog: Weiter bearbeiten zuerst, Verwerfen verlässt', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openPlan(tester, await session(fake, tester));
      await tester.tap(find.text(kKniebeuge));
      await pumpFrames(tester, 8);
      await tester.tap(find.widgetWithText(SecondaryButton, SP.moveDown));
      await pumpFrames(tester, 6);
      await tester.tap(find.text(SP.done));
      await pumpFrames(tester, 8);
      final BuildContext ctx = tester.element(find.text(SP.planUnsaved).first);
      expect(
        PhysioShellScope.maybeOf(ctx)!.guard!.hasUnsavedChanges,
        isTrue,
        reason: 'Abmelden warnt',
      );
      await tester.tap(find.text('Jonas Keller'));
      await pumpFrames(tester, 8);
      expect(find.text(SP.discardTitle), findsOneWidget);
      await tester.tap(find.text(SP.keepEditing));
      await pumpFrames(tester, 8);
      expect(find.text(SP.planUnsaved), findsOneWidget);
      await tester.tap(find.text('Jonas Keller'));
      await pumpFrames(tester, 8);
      await tester.tap(find.text(SP.discardConfirm));
      await pumpFrames(tester, 8);
      expect(find.text(SP.planUnsaved), findsNothing);
      expect(find.text(SP.editPlan), findsOneWidget);
    });

    testWidgets('ohne Änderung kein Dialog', (WidgetTester tester) async {
      final PhysioFakeBackend fake = standardFake();
      await openPlan(tester, await session(fake, tester));
      await tester.tap(find.text('Jonas Keller'));
      await pumpFrames(tester, 8);
      expect(find.text(SP.discardTitle), findsNothing);
    });
  });

  group('Übung hinzufügen', () {
    testWidgets('Handy: Sheet, Vorgaben der Übung, Rückgängig', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openPlan(tester, await session(fake, tester));
      await tester.ensureVisible(find.text(SP.addExercise).last);
      await tester.pump();
      await tester.tap(find.text(SP.addExercise).last);
      await pumpFrames(tester, 8);
      await tester.tap(find.textContaining('Seitschritt mit Band').first);
      await pumpFrames(tester, 8);
      expect(find.text('Seitschritt mit Band'), findsOneWidget);
      expect(
        find.text(SP.exerciseAdded('Seitschritt mit Band')),
        findsOneWidget,
      );
      await tester.tap(find.text(SP.undo));
      await pumpFrames(tester, 8);
      expect(find.text('Seitschritt mit Band'), findsNothing);
    });
  });

  group('Rechner und Handy', () {
    testWidgets('1280 dp: zwei Spalten mit Übungsliste rechts', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openPlan(
        tester,
        await session(fake, tester),
        size: const Size(1280, 900),
      );
      expect(find.text(SP.addTo), findsOneWidget);
      expect(find.text(SP.searchExercise), findsWidgets);
      await tester.tap(
        find.widgetWithText(SecondaryButton, SP.addAction).first,
      );
      await pumpFrames(tester, 8);
      expect(find.text(SP.planUnsaved), findsOneWidget);
      // Eine Position öffnen: Spalte zeigt die Position.
      await tester.tap(find.text(kKniebeuge).first);
      await pumpFrames(tester, 8);
      expect(find.text(SP.backToCatalog), findsOneWidget);
    });

    testWidgets('1023 dp: eine Spalte', (WidgetTester tester) async {
      final PhysioFakeBackend fake = standardFake();
      await openPlan(
        tester,
        await session(fake, tester),
        size: const Size(1023, 900),
      );
      expect(find.text(SP.addTo), findsNothing);
      expect(find.text(SP.addAction), findsNothing);
    });

    testWidgets('320 dp und 200 % Schrift: kein Überlauf', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openPlan(
        tester,
        await session(fake, tester),
        size: Viewports.small,
        textScale: 2,
      );
      expect(find.text(kKniebeuge), findsOneWidget);
      await tester.tap(find.text(kKniebeuge));
      await pumpFrames(tester, 8);
      expect(tester.takeException(), isNull);
    });
  });

  group('Phasen und Felder', () {
    testWidgets('Phase vorrücken: Hinweis, welche Phase übersprungen wird', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openPlan(tester, await session(fake, tester));
      await tester.ensureVisible(find.text(SP.addPhase));
      await tester.pump();
      await tester.tap(find.text(SP.addPhase));
      await pumpFrames(tester, 8);
      await tester.tap(find.text(SP.currentPhaseLabel));
      await pumpFrames(tester, 8);
      expect(
        find.textContaining(SP.skipWarning(<String>['Belastung'])),
        findsOneWidget,
      );
    });

    testWidgets('Zahl 0 in „Sätze“: Fehler steht am Feld', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openPlan(tester, await session(fake, tester));
      await tester.tap(find.text(kKniebeuge));
      await pumpFrames(tester, 8);
      await tester.enterText(find.byType(EditableText).first, '0');
      await pumpFrames(tester, 4);
      expect(find.text(SP.issueNumber), findsOneWidget);
    });

    testWidgets(
      'fehlende aktuelle Phase im Plan: erste Phase gilt, Speichern geht',
      (WidgetTester tester) async {
        final PhysioFakeBackend fake = standardFake();
        fake.plans['plan-pat-jonas']!.currentPhaseId = null;
        await openPlan(tester, await session(fake, tester));
        await tester.tap(find.text(kKniebeuge));
        await pumpFrames(tester, 8);
        await tester.tap(find.widgetWithText(SecondaryButton, SP.moveDown));
        await pumpFrames(tester, 6);
        await tester.tap(find.text(SP.done));
        await pumpFrames(tester, 8);
        await tester.tap(find.widgetWithText(PrimaryButton, SP.save));
        await pumpFrames(tester, 8);
        // Der Entwurf nimmt bei fehlender aktueller Phase die erste: die
        // Prüfung „aktuelle Phase fehlt“ ist über die Oberfläche nicht auslösbar.
        expect(find.text(SP.needCurrentPhase), findsNothing);
        expect(fake.plans['plan-pat-jonas']!.version, 2);
      },
    );
  });
}
