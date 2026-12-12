// `AppointmentSheet`, `AppointmentDeleteDialog`, `showCuraTimePicker`
// (F2-4b3 B3-3; B3-A5, B3-A13, R5, R10, R12): Pflichtfelder, Speichern nur bei
// gültigem Entwurf, kein Doppelspeichern, Verwerfen-Dialog, Löschen nur beim
// Ändern mit Dialog, Datumsgrenzen, Uhrzeit per Tastatur, 320 dp und 200 %.
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/record_view.dart';
import 'package:curaone/theme/cura_icons.dart';
import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:curaone/ui/components/cura_card.dart';
import 'package:curaone/ui/components/cura_text_field.dart';
import 'package:curaone/ui/components/input_field.dart';
import 'package:curaone/ui/data_sheet/discard_dialog.dart';
import 'package:curaone/ui/record/appointment_delete_dialog.dart';
import 'package:curaone/ui/record/appointment_sheet.dart';
import 'package:curaone/ui/routes/cura_time_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

const LocalDay _today = LocalDay(2026, 12, 8);

class _Run {
  final List<AppointmentDraft> saved = <AppointmentDraft>[];
  int deleted = 0;
  AppointmentSheetResult? result;
  bool closed = false;
}

Appointment _own({String? location}) => Appointment(
  id: 'o1',
  startsAt: DateTime(2026, 12, 20, 9, 5).toUtc(),
  title: 'Kontrolle',
  author: AppointmentAuthor.patient,
  location: location,
);

Future<_Run> _open(
  WidgetTester tester, {
  Appointment? appointment,
  bool withDelete = true,
  Size size = Viewports.phone,
  double scale = 1,
  bool hc = false,
}) async {
  final _Run run = _Run();
  await pumpApp(
    tester,
    Builder(
      builder: (BuildContext context) => Center(
        child: TextButton(
          onPressed: () async {
            run.result = await Navigator.of(context).push(
              AppointmentSheet.route(
                context,
                today: _today,
                appointment: appointment,
                onSave: run.saved.add,
                onDelete: withDelete ? () => run.deleted++ : null,
              ),
            );
            run.closed = true;
          },
          child: const Text('öffnen'),
        ),
      ),
    ),
    size: size,
    textScale: scale,
    highContrast: hc,
  );
  await tester.tap(find.text('öffnen'));
  await tester.pumpAndSettle();
  return run;
}

Finder get _save => find.widgetWithText(PrimaryButton, S.appointmentSave);
bool _saveEnabled(WidgetTester tester) =>
    tester.widget<PrimaryButton>(_save).onPressed != null;
Finder get _dateField => find.byType(DateField).at(0);
Finder get _timeField => find.byType(DateField).at(1);
Finder get _titleField =>
    find.widgetWithText(CuraTextField, S.appointmentFieldTitle);

Future<void> _pickDate(WidgetTester tester) async {
  await tester.tap(_dateField);
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

Future<void> _pickTime(WidgetTester tester, String h, String m) async {
  await tester.tap(_timeField);
  await tester.pumpAndSettle();
  final Finder fields = find.descendant(
    of: find.byType(TimePickerDialog),
    matching: find.byType(TextField),
  );
  expect(fields, findsNWidgets(2));
  await tester.enterText(fields.at(0), h);
  await tester.enterText(fields.at(1), m);
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

/// Stunde und Minute in den Feldern des Zeitwählers (Tastaturmodus).
List<String> _timeFieldTexts() => <String>[
  for (final TextField f in _tester.widgetList<TextField>(
    find.descendant(
      of: find.byType(TimePickerDialog),
      matching: find.byType(TextField),
    ),
  ))
    f.controller!.text,
];

late WidgetTester _tester;

void main() {
  group('Neuer Termin', () {
    testWidgets('Titel, leere Felder, Speichern gesperrt, kein Löschen', (
      WidgetTester tester,
    ) async {
      await _open(tester);
      expect(find.text(S.appointmentSheetNew), findsOneWidget);
      expect(find.text(S.appointmentFieldTitle), findsOneWidget);
      expect(find.text(S.appointmentFieldDate), findsOneWidget);
      expect(find.text(S.appointmentFieldTime), findsOneWidget);
      expect(find.text(S.appointmentFieldLocation), findsOneWidget);
      expect(find.text(S.datePlaceholder), findsOneWidget);
      expect(find.text(S.appointmentTimePlaceholder), findsOneWidget);
      expect(_saveEnabled(tester), isFalse);
      expect(find.text(S.appointmentDelete), findsNothing);
      // Unberührt: noch keine Fehlerhinweise.
      expect(find.text(S.appointmentErrorTitle), findsNothing);
    });

    testWidgets('Hinweise erst für berührte und verlassene Felder, als eine '
        'Zeile aus Symbol und Text ohne Kasten', (WidgetTester tester) async {
      await _open(tester);
      // Eingabe allein (Feld noch im Fokus): kein Hinweis.
      await tester.enterText(_titleField, 'Kontrolle');
      await tester.pump();
      expect(find.text(S.appointmentErrorTitle), findsNothing);
      expect(find.text(S.appointmentErrorDate), findsNothing);
      expect(find.text(S.appointmentErrorTime), findsNothing);

      // Datumswähler geöffnet und ohne Wahl geschlossen: Datum verlassen.
      await tester.tap(_dateField);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(find.text(S.appointmentErrorDate), findsOneWidget);
      expect(find.text(S.appointmentErrorTime), findsNothing);
      expect(find.text(S.appointmentErrorTitle), findsNothing);
      // Symbol und Text, nie nur Farbe.
      expect(
        find.byWidgetPredicate(
          (Widget w) =>
              w is CuraIcon && identical(w.data, CuraIcons.alertTriangle),
        ),
        findsOneWidget,
      );
      // Kein Kasten: keine Karte um den Hinweis.
      expect(
        find.ancestor(
          of: find.text(S.appointmentErrorDate),
          matching: find.byType(CuraCard),
        ),
        findsNothing,
      );
      expect(_saveEnabled(tester), isFalse);

      // Titel geleert und Feld verlassen (Fokus auf das Datum): Hinweis.
      await tester.tap(_titleField);
      await tester.pump();
      await tester.enterText(_titleField, '   ');
      await tester.pump();
      expect(find.text(S.appointmentErrorTitle), findsNothing);
      await tester.tap(_dateField);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(find.text(S.appointmentErrorTitle), findsOneWidget);
    });

    testWidgets('Datum und Uhrzeit wählen, Speichern gibt den Entwurf ab', (
      WidgetTester tester,
    ) async {
      final _Run run = await _open(tester);
      await tester.enterText(_titleField, '  Kontrolle ');
      await tester.pump();
      await _pickDate(tester);
      expect(find.text('8. Dezember 2026'), findsOneWidget);
      expect(find.text(S.appointmentErrorDate), findsNothing);
      expect(_saveEnabled(tester), isFalse);
      await _pickTime(tester, '9', '5');
      expect(find.text('09:05'), findsOneWidget);
      expect(find.text(S.appointmentErrorTime), findsNothing);
      await tester.enterText(
        find.widgetWithText(CuraTextField, S.appointmentFieldLocation),
        'Praxis',
      );
      await tester.pump();
      expect(_saveEnabled(tester), isTrue);
      await tester.tap(_save);
      await tester.pumpAndSettle();
      expect(run.saved.length, 1);
      expect(run.saved.single.titleTrimmed, 'Kontrolle');
      expect(run.saved.single.date, _today);
      expect(run.saved.single.time, const DraftTime(9, 5));
      expect(run.saved.single.locationOrNull, 'Praxis');
      expect(run.saved.single.canSave, isTrue);
      expect(run.closed, isTrue);
      expect(run.result, AppointmentSheetResult.saved);
      expect(find.text(S.appointmentSheetNew), findsNothing);
      // Gespeichert: kein Verwerfen-Dialog.
      expect(find.text(S.discardTitle), findsNothing);
    });

    testWidgets('Doppeltipp auf „Speichern“ ruft onSave nur einmal', (
      WidgetTester tester,
    ) async {
      final _Run run = await _open(tester);
      await tester.enterText(_titleField, 'Kontrolle');
      await tester.pump();
      await _pickDate(tester);
      await _pickTime(tester, '14', '30');
      // Zwei Tipps im selben Frame: der Rückruf des Knopfs läuft zweimal, bevor
      // die Route weg ist.
      final VoidCallback? press = tester.widget<PrimaryButton>(_save).onPressed;
      press!();
      press();
      await tester.pump();
      // Und ein weiterer Tipp mitten in der Schließanimation.
      await tester.tap(_save, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(run.saved.length, 1);
      expect(run.closed, isTrue);
    });

    testWidgets('Schließen ohne Eingabe: direkt zu, kein Dialog', (
      WidgetTester tester,
    ) async {
      final _Run run = await _open(tester);
      await tester.tap(find.byTooltip(S.close));
      await tester.pumpAndSettle();
      expect(find.text(S.discardTitle), findsNothing);
      expect(run.closed, isTrue);
      expect(run.result, isNull);
      expect(run.saved, isEmpty);
    });

    testWidgets(
      'Schließen mit Änderungen: Verwerfen-Dialog, weiter bearbeiten',
      (WidgetTester tester) async {
        final _Run run = await _open(tester);
        await tester.enterText(_titleField, 'Kontrolle');
        await tester.pump();
        await tester.tap(find.byTooltip(S.close));
        await tester.pumpAndSettle();
        expect(find.byType(DiscardDialog), findsOneWidget);
        await tester.tap(find.text(S.discardKeep));
        await tester.pumpAndSettle();
        expect(find.byType(DiscardDialog), findsNothing);
        expect(find.text(S.appointmentSheetNew), findsOneWidget);
        expect(run.closed, isFalse);
        expect(find.text('Kontrolle'), findsOneWidget);
      },
    );

    testWidgets('Schließen mit Änderungen: Verwerfen schließt ohne Speichern', (
      WidgetTester tester,
    ) async {
      final _Run run = await _open(tester);
      await tester.enterText(_titleField, 'Kontrolle');
      await tester.pump();
      await tester.tap(find.byTooltip(S.close));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.discardConfirm));
      await tester.pumpAndSettle();
      expect(run.closed, isTrue);
      expect(run.result, isNull);
      expect(run.saved, isEmpty);
    });

    testWidgets('Zurück (System) mit Änderungen fragt ebenfalls', (
      WidgetTester tester,
    ) async {
      await _open(tester);
      await tester.enterText(_titleField, 'x');
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(DiscardDialog), findsOneWidget);
    });
  });

  group('Termin ändern', () {
    testWidgets('Felder vorbelegt, Speichern erst nach einer Änderung', (
      WidgetTester tester,
    ) async {
      final _Run run = await _open(
        tester,
        appointment: _own(location: 'Praxis'),
      );
      expect(find.text(S.appointmentSheetEdit), findsOneWidget);
      expect(find.text('Kontrolle'), findsOneWidget);
      expect(find.text('Praxis'), findsOneWidget);
      expect(find.text('20. Dezember 2026'), findsOneWidget);
      expect(find.text('09:05'), findsOneWidget);
      expect(find.text(S.appointmentDelete), findsOneWidget);
      // Gültig, also speicherbar; unverändert schließt das Sheet ohne Dialog.
      expect(_saveEnabled(tester), isTrue);
      await tester.enterText(_titleField, 'Nachkontrolle');
      await tester.pump();
      await tester.tap(_save);
      await tester.pumpAndSettle();
      expect(run.saved.single.titleTrimmed, 'Nachkontrolle');
      expect(run.saved.single.time, const DraftTime(9, 5));
    });

    testWidgets('Titel leeren: Hinweis, Speichern gesperrt', (
      WidgetTester tester,
    ) async {
      await _open(tester, appointment: _own());
      await tester.enterText(_titleField, '');
      await tester.pump();
      // Wer noch im Feld ist, bekommt keinen Hinweis; Speichern ist gesperrt.
      expect(find.text(S.appointmentErrorTitle), findsNothing);
      expect(_saveEnabled(tester), isFalse);
      // Feld verlassen (Datumswähler auf und wieder zu): der Hinweis erscheint.
      await tester.tap(_dateField);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(find.text(S.appointmentErrorTitle), findsOneWidget);
    });

    testWidgets(
      'Änderung zurücknehmen: kein Verwerfen-Dialog (sameContentAs)',
      (WidgetTester tester) async {
        final _Run run = await _open(tester, appointment: _own());
        await tester.enterText(_titleField, 'Anders');
        await tester.pump();
        await tester.enterText(_titleField, ' Kontrolle ');
        await tester.pump();
        await tester.tap(find.byTooltip(S.close));
        await tester.pumpAndSettle();
        expect(find.byType(DiscardDialog), findsNothing);
        expect(run.closed, isTrue);
      },
    );

    testWidgets('ohne onDelete gibt es keinen Löschen-Knopf', (
      WidgetTester tester,
    ) async {
      await _open(tester, appointment: _own(), withDelete: false);
      expect(find.text(S.appointmentDelete), findsNothing);
    });

    testWidgets('Löschen: Dialog, Abbrechen löscht nichts', (
      WidgetTester tester,
    ) async {
      final _Run run = await _open(tester, appointment: _own());
      await tester.tap(
        find.widgetWithText(SecondaryButton, S.appointmentDelete),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AppointmentDeleteDialog), findsOneWidget);
      expect(find.text(S.appointmentDeleteTitle), findsOneWidget);
      expect(find.text(S.appointmentDeleteBody), findsOneWidget);
      await tester.tap(find.text(S.cancel));
      await tester.pumpAndSettle();
      expect(run.deleted, 0);
      expect(run.closed, isFalse);
      expect(find.text(S.appointmentSheetEdit), findsOneWidget);
    });

    testWidgets('Löschen bestätigen: onDelete einmal, Sheet schließt', (
      WidgetTester tester,
    ) async {
      final _Run run = await _open(tester, appointment: _own());
      await tester.tap(
        find.widgetWithText(SecondaryButton, S.appointmentDelete),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(PrimaryButton, S.appointmentDelete));
      await tester.pumpAndSettle();
      expect(run.deleted, 1);
      expect(run.closed, isTrue);
      expect(run.result, AppointmentSheetResult.deleted);
      expect(run.saved, isEmpty);
      expect(find.byType(DiscardDialog), findsNothing);
    });

    testWidgets('Löschen nach Änderung: kein Verwerfen-Dialog', (
      WidgetTester tester,
    ) async {
      final _Run run = await _open(tester, appointment: _own());
      await tester.enterText(_titleField, 'Anders');
      await tester.pump();
      await tester.tap(
        find.widgetWithText(SecondaryButton, S.appointmentDelete),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(PrimaryButton, S.appointmentDelete));
      await tester.pumpAndSettle();
      expect(find.byType(DiscardDialog), findsNothing);
      expect(run.deleted, 1);
      expect(run.result, AppointmentSheetResult.deleted);
    });
  });

  group('Löschdialog', () {
    testWidgets('Abbrechen hat den Anfangsfokus, Text laut Plan, neutral', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle h = tester.ensureSemantics();
      await pumpApp(
        tester,
        Builder(
          builder: (BuildContext context) => TextButton(
            onPressed: () =>
                Navigator.of(context)
                    .push(AppointmentDeleteDialog.route(context)),
            child: const Text('öffnen'),
          ),
        ),
      );
      await tester.tap(find.text('öffnen'));
      await tester.pumpAndSettle();
      expect(find.text('Termin löschen?'), findsOneWidget);
      expect(
        find.text(
          'Der Termin wird aus deiner Akte entfernt. Das lässt sich nicht '
          'rückgängig machen.',
        ),
        findsOneWidget,
      );
      final Finder cancel = find.widgetWithText(CuraTextButton, S.cancel);
      expect(cancel, findsOneWidget);
      expect(tester.widget<CuraTextButton>(cancel).autofocus, isTrue);
      // Reihenfolge: Primär zuerst, Abbrechen darunter.
      expect(
        tester
            .getTopLeft(find.widgetWithText(PrimaryButton, S.appointmentDelete))
            .dy,
        lessThan(tester.getTopLeft(cancel).dy),
      );
      h.dispose();
    });
  });

  group('Datumsgrenzen (R10)', () {
    test('heute minus 1 Jahr bis heute plus 3 Jahre', () {
      final AppointmentDateRange r = AppointmentDateRange.from(today: _today);
      expect(r.first, DateTime(2025, 12, 8));
      expect(r.last, DateTime(2029, 12, 8));
      expect(r.initial, DateTime(2026, 12, 8));
    });

    test('ein vorhandener Termin außerhalb bleibt wählbar', () {
      final AppointmentDateRange old = AppointmentDateRange.from(
        today: _today,
        saved: const LocalDay(2024, 5, 1),
      );
      expect(old.first, DateTime(2024, 5, 1));
      expect(old.initial, DateTime(2024, 5, 1));
      final AppointmentDateRange far = AppointmentDateRange.from(
        today: _today,
        saved: const LocalDay(2031, 1, 2),
      );
      expect(far.last, DateTime(2031, 1, 2));
    });

    testWidgets('der Datumswähler bekommt diese Grenzen', (
      WidgetTester tester,
    ) async {
      await _open(tester);
      await tester.tap(_dateField);
      await tester.pumpAndSettle();
      final DatePickerDialog d = tester.widget(find.byType(DatePickerDialog));
      expect(d.firstDate, DateTime(2025, 12, 8));
      expect(d.lastDate, DateTime(2029, 12, 8));
      expect(d.initialDate, DateTime(2026, 12, 8));
    });
  });

  group('Uhrzeit (R5)', () {
    testWidgets('Eingabemodus Tastatur, leer ohne Vorgabe, liefert die Zeit', (
      WidgetTester tester,
    ) async {
      TimeOfDay? result;
      await pumpApp(
        tester,
        Builder(
          builder: (BuildContext context) => TextButton(
            onPressed: () async =>
                result = await showCuraTimePicker(context: context),
            child: const Text('öffnen'),
          ),
        ),
      );
      await tester.tap(find.text('öffnen'));
      await tester.pumpAndSettle();
      final TimePickerDialog d = tester.widget(find.byType(TimePickerDialog));
      expect(d.initialEntryMode, TimePickerEntryMode.input);
      final Finder fields = find.descendant(
        of: find.byType(TimePickerDialog),
        matching: find.byType(TextField),
      );
      expect(fields, findsNWidgets(2));
      await tester.enterText(fields.at(0), '14');
      await tester.enterText(fields.at(1), '30');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(result, const TimeOfDay(hour: 14, minute: 30));
      // 24 Stunden: kein AM/PM-Umschalter.
      expect(find.text('PM'), findsNothing);
    });

    testWidgets('Abbrechen liefert null; die Vorgabe steht in den Feldern', (
      WidgetTester tester,
    ) async {
      _tester = tester;
      TimeOfDay? result = const TimeOfDay(hour: 1, minute: 1);
      await pumpApp(
        tester,
        Builder(
          builder: (BuildContext context) => TextButton(
            onPressed: () async => result = await showCuraTimePicker(
              context: context,
              initialTime: const TimeOfDay(hour: 7, minute: 45),
            ),
            child: const Text('öffnen'),
          ),
        ),
      );
      await tester.tap(find.text('öffnen'));
      await tester.pumpAndSettle();
      expect(_timeFieldTexts(), <String>['07', '45']);
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(result, isNull);
    });

    testWidgets('Uhrzeit des Sheets wird beim erneuten Öffnen vorbelegt', (
      WidgetTester tester,
    ) async {
      _tester = tester;
      await _open(tester, appointment: _own());
      await tester.tap(_timeField);
      await tester.pumpAndSettle();
      expect(_timeFieldTexts(), <String>['09', '05']);
    });
  });

  group('Größen und Tastatur', () {
    final List<(String, Size, double, bool)> cases =
        <(String, Size, double, bool)>[
          ('320 dp', Viewports.small, 1, false),
          ('320 dp, 200 %', Viewports.small, 2, false),
          ('390 dp, 200 %, Hoher Kontrast', Viewports.phone, 2, true),
        ];
    for (final (String name, Size size, double scale, bool hc) in cases) {
      testWidgets('Sheet ohne Überlauf: $name', (WidgetTester tester) async {
        await _open(
          tester,
          appointment: _own(location: 'Praxis am Stadtpark, Haus 3'),
          size: size,
          scale: scale,
          hc: hc,
        );
        expect(tester.takeException(), isNull);
        expect(_save, findsOneWidget);
        final Rect r = tester.getRect(_save);
        expect(r.bottom, lessThanOrEqualTo(size.height));
        expect(r.height, greaterThanOrEqualTo(48));
        await tester.enterText(_titleField, 'Ein sehr langer Titel ' * 4);
        await tester.pump();
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Tastatur 320 dp, 200 %: Speichern bleibt sichtbar', (
      WidgetTester tester,
    ) async {
      await _open(tester, appointment: _own(), size: Viewports.small, scale: 2);
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await tester.enterText(_titleField, 'Anders');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_save, findsOneWidget);
      expect(
        tester.getRect(_save).bottom,
        lessThanOrEqualTo(Viewports.small.height - 260),
      );
    });

    testWidgets('Felder und Knöpfe sind mindestens 48 dp hoch', (
      WidgetTester tester,
    ) async {
      await _open(tester, appointment: _own());
      for (final Finder f in <Finder>[
        _dateField,
        _timeField,
        find.byTooltip(S.close),
        _save,
      ]) {
        expect(tester.getSize(f).height, greaterThanOrEqualTo(48));
      }
    });
  });
}
