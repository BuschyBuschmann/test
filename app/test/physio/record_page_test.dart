// Akte-Pflege (Ergänzung 6, 10; F2-7d2): Zustände, Pflichtfelder, Rennen und
// Doppeltipp, nur eigene Termine änderbar, Löschen mit Dialog, Verlassen mit
// Eingaben, Neuladen der Patientenliste nach Terminänderungen, Layouts. Daten
// nur aus `PhysioFakeBackend.standard` (Jonas Keller: Behandler Dr. Sommer,
// Termine Kontrolle (eigen), Krafttest (anderer Physio), Hausarzt (Patient),
// Eintrag „OP“).
import 'dart:async';

import 'package:curaone/backend/physio_backend.dart';
import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/l10n/strings_physio_de.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/physio/record/record_page.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:curaone/ui/components/choice_row.dart';
import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:curaone/ui/components/cura_icon_button.dart';
import 'package:curaone/ui/components/cura_text_field.dart';
import 'package:curaone/ui/components/info_chip.dart';
import 'package:curaone/ui/components/side_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';
import 'physio_test_support.dart';
import 'physio_ui_test.dart' show pumpFrames, pumpPhysio;

Future<PhysioSession> sessionOf(
  PhysioFakeBackend fake,
  WidgetTester tester,
) async => (await tester.runAsync(() => signedInSession(fake)))!;

Future<void> openRecord(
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
  final Finder row = find.text(SP.rowRecord);
  await tester.ensureVisible(row);
  await tester.pump();
  await tester.tap(row);
  await pumpFrames(tester, 8);
}

Future<void> tapText(WidgetTester tester, String text, {int frames = 8}) async {
  final Finder f = find.text(text).first;
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await pumpFrames(tester, frames);
}

Future<void> tapEdit(WidgetTester tester, String what) async {
  final Finder f = find.byTooltip(SP.editOf(what));
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await pumpFrames(tester, 8);
}

Future<void> tapButton(WidgetTester tester, String label) async {
  final Finder f = find.widgetWithText(PrimaryButton, label);
  await tester.tap(f);
  await pumpFrames(tester, 8);
}

Finder field(String label) => find.widgetWithText(CuraTextField, label);

Future<void> typeIn(WidgetTester tester, String label, String text) async {
  final Finder f = find.descendant(
    of: field(label),
    matching: find.byType(EditableText),
  );
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.enterText(f, text);
  await tester.pump();
}

int editButtons(WidgetTester tester) =>
    tester.widgetList(find.byType(CuraIconButton)).length;

double top(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text).first).dy;

void main() {
  group('Anzeige und Zustände', () {
    testWidgets('Handy: drei Karten in Reihenfolge, Termine mit Herkunft', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openRecord(tester, await sessionOf(fake, tester));
      expect(find.byType(RecordPage), findsOneWidget);
      expect(find.text(SP.recordTitle), findsWidgets);
      expect(find.text('Jonas Keller'), findsWidgets);
      final double treaters = top(tester, SP.treatersHeading);
      final double appointments = top(tester, SP.appointmentsHeading);
      final double history = top(tester, SP.historyHeading);
      expect(treaters, lessThan(appointments));
      expect(appointments, lessThan(history));
      expect(find.text('Dr. Sommer'), findsWidgets);
      expect(find.text('Kreuzbandplastik'), findsOneWidget);
      // Gruppen und Herkunft.
      expect(find.text(SP.groupUpcoming), findsOneWidget);
      expect(find.text(SP.groupPast), findsOneWidget);
      expect(find.text(SP.originPractice), findsOneWidget);
      expect(find.text(SP.originPracticeReadOnly), findsOneWidget);
      expect(find.text(SP.originPatientReadOnly), findsOneWidget);
      // Bearbeiten: Behandler, eigener Termin, Eintrag; nicht die fremden.
      expect(editButtons(tester), 3);
      for (final String t in <String>[
        SP.addTreater,
        SP.addAppointment,
        SP.addHistory,
      ]) {
        expect(find.text(t), findsOneWidget);
      }
    });

    testWidgets('Laden: Platzhalter, nach 300 ms der Ring mit Text', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = await sessionOf(fake, tester);
      final Completer<void> gate = fake.hold('loadRecord');
      await openRecord(tester, s);
      expect(find.text(SP.recordLoading), findsOneWidget);
      expect(find.text(SP.treatersHeading), findsNothing);
      gate.complete();
      await pumpFrames(tester, 6);
      expect(find.text(SP.recordLoading), findsNothing);
      expect(find.text(SP.treatersHeading), findsOneWidget);
    });

    testWidgets('Fehler offline: Hinweis statt Karten, Nochmal versuchen', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = await sessionOf(fake, tester);
      fake.failNext('loadRecord', PhysioFakeBackend.offline);
      await openRecord(tester, s);
      expect(find.text(SP.offlineTitle), findsOneWidget);
      expect(find.text(SP.treatersHeading), findsNothing);
      await tapText(tester, SP.retry);
      expect(find.text(SP.treatersHeading), findsOneWidget);
    });

    testWidgets('Fehler sonst: „Akte konnte nicht geladen werden“', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      final PhysioSession s = await sessionOf(fake, tester);
      fake.failNext('loadRecord', PhysioFakeBackend.timeout);
      await openRecord(tester, s);
      expect(find.text(SP.recordLoadFailed), findsOneWidget);
      expect(find.text(SP.retry), findsOneWidget);
    });

    testWidgets('leer: drei Hinweise mit dem Wortlaut aus Brief 11', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openRecord(tester, await sessionOf(fake, tester), patient: 'Lea');
      expect(find.text(SP.emptyTreaters), findsOneWidget);
      expect(find.text(SP.emptyAppointments), findsOneWidget);
      expect(find.text(SP.emptyHistory), findsOneWidget);
      expect(editButtons(tester), 0);
    });
  });

  group('Behandler', () {
    testWidgets('Pflichtfelder: leer und nur Leerraum, kein Aufruf', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openRecord(tester, await sessionOf(fake, tester));
      await tapText(tester, SP.addTreater);
      expect(find.text(SP.treaterPanelTitle), findsWidgets);
      await tapButton(tester, SP.save);
      expect(find.text(SP.treaterRoleRequired), findsOneWidget);
      expect(find.text(SP.treaterNameRequired), findsOneWidget);
      await typeIn(tester, SP.recRole, '\u00A0 ');
      await typeIn(tester, SP.recName, '\u200B');
      await tapButton(tester, SP.save);
      expect(find.text(SP.treaterRoleRequired), findsOneWidget);
      expect(find.text(SP.treaterNameRequired), findsOneWidget);
      expect(fake.calls['saveTreater'], isNull);
      // Tippen nimmt den jeweiligen Hinweis weg.
      await typeIn(tester, SP.recName, 'Dr. Weber');
      expect(find.text(SP.treaterNameRequired), findsNothing);
      expect(find.text(SP.treaterRoleRequired), findsOneWidget);
    });

    testWidgets('anlegen: Vorschlag-Chip, Speichern, Snackbar, Zeile', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openRecord(tester, await sessionOf(fake, tester));
      final int listCalls = fake.calls['loadPatientList'] ?? 0;
      await tapText(tester, SP.addTreater);
      await tester.tap(find.widgetWithText(InfoChip, SP.roleSuggestionOrtho));
      await tester.pump();
      await typeIn(tester, SP.recName, '  Dr. Weber ');
      await typeIn(tester, SP.recPhone, '0301234');
      await tapButton(tester, SP.save);
      expect(fake.treaters.length, 2);
      final Treater saved = fake.treaters.values
          .map((e) => e.$2)
          .firstWhere((Treater t) => t.name == 'Dr. Weber');
      expect(saved.role, SP.roleSuggestionOrtho);
      expect(saved.phone, '0301234');
      expect(find.text(SP.recordSaved), findsOneWidget);
      expect(find.text('Dr. Weber'), findsOneWidget);
      expect(find.text('0301234'), findsOneWidget);
      // Panel zu, nur Behandler: die Patientenliste bleibt unberührt.
      expect(find.text(SP.save), findsNothing);
      expect(fake.calls['loadPatientList'] ?? 0, listCalls);
    });

    testWidgets('Doppeltipp auf Speichern: genau ein Aufruf', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openRecord(tester, await sessionOf(fake, tester));
      await tapText(tester, SP.addTreater);
      await typeIn(tester, SP.recRole, 'Arzt');
      await typeIn(tester, SP.recName, 'Dr. Weber');
      final Completer<void> gate = fake.hold('saveTreater');
      await tester.tap(find.widgetWithText(PrimaryButton, SP.save));
      await tester.pump();
      await tester.tap(find.widgetWithText(PrimaryButton, SP.save));
      await pumpFrames(tester, 3);
      expect(fake.calls['saveTreater'], 1);
      // Während des Speicherns sind die Felder gesperrt.
      expect(tester.widget<CuraTextField>(field(SP.recName)).readOnly, isTrue);
      gate.complete();
      await pumpFrames(tester, 8);
      expect(fake.treaters.length, 2);
      expect(find.text(SP.save), findsNothing);
    });

    testWidgets('offline: Eingaben bleiben, Wiederholung speichert einmal', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openRecord(tester, await sessionOf(fake, tester));
      await tapText(tester, SP.addTreater);
      await typeIn(tester, SP.recRole, 'Arzt');
      await typeIn(tester, SP.recName, 'Dr. Weber');
      fake.failNext('saveTreater', PhysioFakeBackend.offline);
      await tapButton(tester, SP.save);
      expect(find.text(SP.offlineTitle), findsOneWidget);
      expect(find.text(SP.listOfflineBody), findsOneWidget);
      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: field(SP.recName),
                matching: find.byType(EditableText),
              ),
            )
            .controller
            .text,
        'Dr. Weber',
      );
      await tapText(tester, SP.retry);
      expect(fake.treaters.length, 2);
      expect(find.text(SP.save), findsNothing);
    });

    testWidgets('Antwort verloren: Wiederholung legt keinen Doppeleintrag an', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openRecord(tester, await sessionOf(fake, tester));
      await tapText(tester, SP.addTreater);
      await typeIn(tester, SP.recRole, 'Arzt');
      await typeIn(tester, SP.recName, 'Dr. Weber');
      fake.failNext(
        'saveTreater',
        PhysioFakeBackend.timeout,
        afterEffect: true,
      );
      await tapButton(tester, SP.save);
      expect(find.text(SP.recordUnclearBody), findsOneWidget);
      expect(fake.treaters.length, 2);
      await tapText(tester, SP.retry);
      expect(fake.treaters.length, 2);
      expect(find.text('Dr. Weber'), findsOneWidget);
    });

    testWidgets('Löschen: Dialog mit Abbrechen zuerst, Termine bleiben', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openRecord(tester, await sessionOf(fake, tester));
      await tapEdit(tester, 'Dr. Sommer');
      expect(find.text(SP.deleteTreater), findsOneWidget);
      await tapText(tester, SP.deleteTreater);
      expect(find.text(SP.deleteTreaterTitle), findsOneWidget);
      expect(find.text(SP.deleteTreaterBody), findsOneWidget);
      final Finder cancel = find.widgetWithText(CuraTextButton, SP.cancel);
      expect(tester.widget<CuraTextButton>(cancel).autofocus, isTrue);
      await tester.tap(cancel);
      await pumpFrames(tester, 8);
      expect(fake.calls['deleteTreater'], isNull);
      expect(fake.treaters.length, 1);
      await tapText(tester, SP.deleteTreater);
      await tester.tap(find.widgetWithText(PrimaryButton, SP.deleteConfirm));
      await pumpFrames(tester, 10);
      expect(fake.treaters, isEmpty);
      expect(find.text(SP.recordDeleted), findsOneWidget);
      expect(find.text(SP.emptyTreaters), findsOneWidget);
      expect(find.text('Kontrolle'), findsOneWidget);
    });
  });

  group('Termine', () {
    testWidgets('fremde Termine sind nur lesbar', (WidgetTester tester) async {
      final PhysioFakeBackend fake = standardFake();
      await openRecord(tester, await sessionOf(fake, tester));
      expect(find.byTooltip(SP.editOf('Kontrolle')), findsOneWidget);
      expect(find.byTooltip(SP.editOf('Krafttest')), findsNothing);
      expect(find.byTooltip(SP.editOf('Hausarzt')), findsNothing);
      await tapText(tester, 'Krafttest');
      expect(find.text(SP.appointmentPanelTitle), findsNothing);
      expect(find.text(SP.save), findsNothing);
    });

    testWidgets('eigenen Termin ändern: Liste lädt neu', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openRecord(tester, await sessionOf(fake, tester));
      final int listCalls = fake.calls['loadPatientList'] ?? 0;
      await tapEdit(tester, 'Kontrolle');
      expect(find.text(SP.deleteAppointment), findsOneWidget);
      await typeIn(tester, SP.recTitleField, 'Nachkontrolle');
      await tapButton(tester, SP.save);
      expect(fake.appointments['ap-own']!.$2.title, 'Nachkontrolle');
      expect(find.text('Nachkontrolle'), findsOneWidget);
      expect(find.text(SP.recordSaved), findsOneWidget);
      expect(fake.calls['loadPatientList'] ?? 0, greaterThan(listCalls));
    });

    testWidgets('eigenen Termin löschen: Dialog, Liste lädt neu', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openRecord(tester, await sessionOf(fake, tester));
      final int listCalls = fake.calls['loadPatientList'] ?? 0;
      await tapEdit(tester, 'Kontrolle');
      await tapText(tester, SP.deleteAppointment);
      expect(find.text(SP.deleteAppointmentTitle), findsOneWidget);
      expect(find.text(SP.deleteAppointmentBody), findsOneWidget);
      await tester.tap(find.widgetWithText(PrimaryButton, SP.deleteConfirm));
      await pumpFrames(tester, 10);
      expect(fake.appointments.containsKey('ap-own'), isFalse);
      expect(find.text('Kontrolle'), findsNothing);
      expect(find.text(SP.recordDeleted), findsOneWidget);
      expect(fake.calls['loadPatientList'] ?? 0, greaterThan(listCalls));
    });

    testWidgets('neuer Termin: Pflichtfelder, Datum, Uhrzeit, Behandler', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openRecord(tester, await sessionOf(fake, tester));
      await tapText(tester, SP.addAppointment);
      await tapButton(tester, SP.save);
      expect(find.text(SP.recTitleRequired), findsOneWidget);
      expect(find.text(SP.dateRequired), findsOneWidget);
      expect(find.text(SP.timeRequired), findsOneWidget);
      expect(fake.calls['saveAppointment'], isNull);
      await typeIn(tester, SP.recTitleField, 'Ultraschall');
      // Datum: heute (Vorbelegung des Wählers).
      await tapText(tester, SP.recDate);
      await tester.tap(find.text('OK'));
      await pumpFrames(tester, 6);
      expect(find.text(SP.dateRequired), findsNothing);
      // Nur das Datum: die Uhrzeit fehlt weiter.
      await tapButton(tester, SP.save);
      expect(find.text(SP.timeRequired), findsOneWidget);
      expect(fake.calls['saveAppointment'], isNull);
      await tapText(tester, SP.recTime);
      final Finder inputs = find.descendant(
        of: find.byType(TimePickerDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(inputs.at(0), '10');
      await tester.enterText(inputs.at(1), '30');
      await tester.tap(find.text('OK'));
      await pumpFrames(tester, 6);
      expect(find.text('10:30'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceRow, 'Dr. Sommer'));
      await pumpFrames(tester, 4);
      await typeIn(tester, SP.recLocation, 'Praxis 2');
      await tapButton(tester, SP.save);
      final PhysioAppointment saved = fake.appointments.values
          .map((e) => e.$2)
          .firstWhere((PhysioAppointment a) => a.title == 'Ultraschall');
      expect(saved.startsAt, DateTime(2026, 12, 21, 10, 30).toUtc());
      expect(saved.treaterId, 'tr-1');
      expect(saved.location, 'Praxis 2');
      expect(saved.author, AppointmentAuthor.physio);
      expect(saved.createdBy, 'ph-anna');
      expect(find.text('Ultraschall'), findsOneWidget);
      expect(find.text('Mo, 21. Dez. · 10:30'), findsOneWidget);
    });
  });

  group('Krankengeschichte', () {
    testWidgets('Art ist Pflicht (Unicode-Trim), Titel auch', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openRecord(tester, await sessionOf(fake, tester));
      await tapText(tester, SP.addHistory);
      await typeIn(tester, SP.recKind, '\u00A0');
      await tapButton(tester, SP.save);
      expect(find.text(SP.recordKindRequired), findsOneWidget);
      expect(find.text(SP.recTitleRequired), findsOneWidget);
      expect(fake.calls['saveHistoryEntry'], isNull);
    });

    testWidgets('anlegen ohne Datum: kommt nach den datierten', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openRecord(tester, await sessionOf(fake, tester));
      await tapText(tester, SP.addHistory);
      await tester.tap(
        find.widgetWithText(InfoChip, SP.kindSuggestionAccident),
      );
      await tester.pump();
      await typeIn(tester, SP.recTitleField, 'Sturz beim Sport');
      await typeIn(tester, SP.recNote, 'Erste Zeile\nzweite Zeile');
      await tapButton(tester, SP.save);
      expect(find.text(SP.noDate), findsOneWidget);
      expect(
        top(tester, 'Kreuzbandplastik'),
        lessThan(top(tester, 'Sturz beim Sport')),
      );
      final HistoryEntry h = fake.history.values
          .map((e) => e.$2)
          .firstWhere((HistoryEntry x) => x.title == 'Sturz beim Sport');
      expect(h.kind, 'Unfall');
      expect(h.occurredOn, isNull);
      expect(h.note, 'Erste Zeile\nzweite Zeile');
    });

    testWidgets('bearbeiten: Datum entfernen, löschen mit Dialog', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openRecord(tester, await sessionOf(fake, tester));
      await tapEdit(tester, 'Kreuzbandplastik');
      await tapText(tester, SP.dateClear);
      await tapButton(tester, SP.save);
      expect(fake.history['h-1']!.$2.occurredOn, isNull);
      expect(find.text(SP.noDate), findsOneWidget);
      await tapEdit(tester, 'Kreuzbandplastik');
      await tapText(tester, SP.deleteHistory);
      expect(find.text(SP.deleteHistoryTitle), findsOneWidget);
      expect(find.text(SP.deleteHistoryBody), findsOneWidget);
      await tester.tap(find.widgetWithText(PrimaryButton, SP.deleteConfirm));
      await pumpFrames(tester, 10);
      expect(fake.history, isEmpty);
      expect(find.text(SP.emptyHistory), findsOneWidget);
    });
  });

  group('Verlassen mit Eingaben', () {
    testWidgets(
      'Schließen fragt; Weiter bearbeiten bleibt, Verwerfen schließt',
      (WidgetTester tester) async {
        final PhysioFakeBackend fake = standardFake();
        await openRecord(tester, await sessionOf(fake, tester));
        await tapText(tester, SP.addTreater);
        await tester.tap(find.byTooltip(SP.close));
        await pumpFrames(tester, 8);
        // Ohne Eingaben schließt es ohne Frage.
        expect(find.text(SP.discardTitle), findsNothing);
        expect(find.text(SP.treaterRoleRequired), findsNothing);
        await tapText(tester, SP.addTreater);
        await typeIn(tester, SP.recName, 'Dr. Weber');
        await tester.tap(find.byTooltip(SP.close));
        await pumpFrames(tester, 8);
        expect(find.text(SP.discardTitle), findsOneWidget);
        expect(find.text(SP.discardFormBody), findsOneWidget);
        final Finder keep = find.widgetWithText(CuraTextButton, SP.keepEditing);
        expect(tester.widget<CuraTextButton>(keep).autofocus, isTrue);
        await tester.tap(keep);
        await pumpFrames(tester, 8);
        expect(find.text(SP.discardTitle), findsNothing);
        expect(find.text(SP.save), findsOneWidget);
        await tester.tap(find.byTooltip(SP.close));
        await pumpFrames(tester, 8);
        await tester.tap(find.text(SP.discardConfirm));
        await pumpFrames(tester, 8);
        expect(find.text(SP.save), findsNothing);
        expect(find.text('Dr. Weber'), findsNothing);
        expect(fake.calls['saveTreater'], isNull);
      },
    );

    testWidgets(
      'Rechner: Zielwechsel der Seitenleiste fragt mit Formulartext',
      (WidgetTester tester) async {
        final PhysioFakeBackend fake = standardFake();
        await openRecord(
          tester,
          await sessionOf(fake, tester),
          size: const Size(1280, 800),
        );
        expect(find.byType(SideNav), findsOneWidget);
        await tapText(tester, SP.addTreater);
        await typeIn(tester, SP.recName, 'Dr. Weber');
        await tester.tap(
          find.descendant(
            of: find.byType(SideNav),
            matching: find.text(SP.navAccount),
          ),
        );
        await pumpFrames(tester, 8);
        expect(find.text(SP.discardTitle), findsOneWidget);
        expect(find.text(SP.discardFormBody), findsOneWidget);
        expect(find.text(SP.discardPlanBody), findsNothing);
        await tester.tap(find.text(SP.keepEditing));
        await pumpFrames(tester, 8);
        expect(find.text(SP.save), findsOneWidget);
      },
    );
  });

  group('Layout', () {
    testWidgets('Rechner 1024: zwei Spalten, Krankengeschichte rechts', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openRecord(
        tester,
        await sessionOf(fake, tester),
        size: const Size(1280, 800),
      );
      final double left = tester
          .getTopLeft(find.text(SP.appointmentsHeading))
          .dx;
      final double sameCol = tester
          .getTopLeft(find.text(SP.treatersHeading))
          .dx;
      final double right = tester.getTopLeft(find.text(SP.historyHeading)).dx;
      expect(sameCol, left);
      expect(right, greaterThan(left));
      expect(
        top(tester, SP.appointmentsHeading),
        lessThan(top(tester, SP.treatersHeading)),
      );
      // Seitenpanel statt Sheet.
      await tapText(tester, SP.addTreater);
      expect(find.text(SP.save), findsOneWidget);
    });

    testWidgets('unter 1024 dp eine Spalte', (WidgetTester tester) async {
      final PhysioFakeBackend fake = standardFake();
      await openRecord(
        tester,
        await sessionOf(fake, tester),
        size: const Size(1023, 800),
      );
      expect(
        tester.getTopLeft(find.text(SP.historyHeading)).dx,
        tester.getTopLeft(find.text(SP.treatersHeading)).dx,
      );
    });

    for (final (String name, Size size, double scale)
        in <(String, Size, double)>[
          ('320 dp', Viewports.small, 1),
          ('200 % Schrift', Viewports.phone, 2),
          ('320 dp und 200 %', Viewports.small, 2),
          ('Rechner 200 %', const Size(1280, 800), 2),
        ]) {
      testWidgets('ohne Überlauf: $name (Seite und Formulare)', (
        WidgetTester tester,
      ) async {
        final PhysioFakeBackend fake = standardFake();
        fake.appointments['ap-long'] = (
          'pat-jonas',
          PhysioAppointment(
            id: 'ap-long',
            startsAt: kNow.add(const Duration(days: 9)),
            title: 'Besprechung der Ergebnisse mit der Orthopädie und Praxis',
            author: AppointmentAuthor.physio,
            createdBy: 'ph-anna',
            treaterId: 'tr-1',
            location: 'Hauptstraße 12, Eingang Hinterhof, 3. Stock',
          ),
        );
        fake.history['h-long'] = (
          'pat-jonas',
          HistoryEntry(
            id: 'h-long',
            kind: 'Kontrolle nach der Operation',
            title: 'Verlaufskontrolle mit ausführlichem Bericht',
            note:
                'Die Beweglichkeit hat sich deutlich verbessert und die '
                'Schwellung ist zurückgegangen. Weiter wie geplant.',
          ),
        );
        await openRecord(
          tester,
          await sessionOf(fake, tester),
          size: size,
          textScale: scale,
        );
        expect(find.textContaining('Die Beweglichkeit'), findsOneWidget);
        for (final String add in <String>[
          SP.addTreater,
          SP.addAppointment,
          SP.addHistory,
        ]) {
          await tapText(tester, add);
          await tapButton(tester, SP.save);
          await tester.tap(find.byTooltip(SP.close));
          await pumpFrames(tester, 8);
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Zusammenspiel', () {
    testWidgets('zurück zur Patientenseite: Anzahlen sind aktuell', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openRecord(tester, await sessionOf(fake, tester));
      await tapText(tester, SP.addTreater);
      await typeIn(tester, SP.recRole, 'Arzt');
      await typeIn(tester, SP.recName, 'Dr. Weber');
      await tapButton(tester, SP.save);
      await tapText(tester, 'Jonas Keller');
      expect(find.text(SP.recordSummary(2, 3, 1)), findsOneWidget);
    });

    testWidgets('nach dem Speichern fragt der Zielwechsel nicht mehr', (
      WidgetTester tester,
    ) async {
      final PhysioFakeBackend fake = standardFake();
      await openRecord(
        tester,
        await sessionOf(fake, tester),
        size: const Size(1280, 800),
      );
      await tapText(tester, SP.addTreater);
      await typeIn(tester, SP.recRole, 'Arzt');
      await typeIn(tester, SP.recName, 'Dr. Weber');
      await tapButton(tester, SP.save);
      await tester.tap(
        find.descendant(
          of: find.byType(SideNav),
          matching: find.text(SP.navAccount),
        ),
      );
      await pumpFrames(tester, 8);
      expect(find.text(SP.discardTitle), findsNothing);
      expect(find.byType(RecordPage), findsNothing);
    });

    testWidgets(
      'Vergangene Termine: mehr als fünf stehen hinter „Alle anzeigen“',
      (WidgetTester tester) async {
        final PhysioFakeBackend fake = standardFake();
        for (int i = 0; i < 6; i++) {
          fake.appointments['ap-old-$i'] = (
            'pat-jonas',
            PhysioAppointment(
              id: 'ap-old-$i',
              startsAt: kNow.subtract(Duration(days: 20 + i)),
              title: 'Alter Termin $i',
              author: AppointmentAuthor.physio,
              createdBy: 'ph-anna',
            ),
          );
        }
        await openRecord(tester, await sessionOf(fake, tester));
        expect(find.text(SP.showAll), findsOneWidget);
        expect(find.text('Alter Termin 5'), findsNothing);
        await tapText(tester, SP.showAll);
        expect(find.text('Alter Termin 5'), findsOneWidget);
        expect(find.text(SP.showAll), findsNothing);
      },
    );
  });
}
