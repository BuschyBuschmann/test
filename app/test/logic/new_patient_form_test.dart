import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/new_patient_form.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  int n = 0;
  String gen() => 'id${n++}';
  final DateTime now = DateTime(2026, 12, 21, 23, 30);
  DateTime clock() => now;

  setUp(() => n = 0);

  NewPatientForm base() =>
      NewPatientForm.initial(newId: gen)
          .copyWith(firstName: 'Anna', injuryLabel: 'Kreuzband');

  group('Pflichtfelder', () {
    test('leer: Vorname und Verletzung/Vorlage fehlen', () {
      final NewPatientForm f = NewPatientForm.initial(newId: gen);
      expect(f.issues, <NewPatientIssue>[
        NewPatientIssue.firstNameRequired,
        NewPatientIssue.injuryOrTemplateRequired,
      ]);
      final NewPatientPreparation p = f.prepare(clock);
      expect(p.isValid, isFalse);
      expect(p.request, isNull);
      expect(p.form.wasSubmitted, isFalse);
    });

    test('Unicode-Leerraum zählt als leer (NBSP, \\v)', () {
      final NewPatientForm f = NewPatientForm.initial(newId: gen)
          .copyWith(firstName: '\u00A0\u00A0', injuryLabel: '\v');
      expect(f.issues.length, 2);
    });

    test('Vorlage ersetzt die Verletzung', () {
      final NewPatientForm f = NewPatientForm.initial(newId: gen)
          .copyWith(firstName: 'Anna', templateId: 'tpl');
      expect(f.isValid, isTrue);
      expect(f.prepare(clock).request!.injuryLabel, isNull);
      expect(f.prepare(clock).request!.templateId, 'tpl');
    });

    test('Vorlage wieder abwählen', () {
      final NewPatientForm f = NewPatientForm.initial(newId: gen)
          .copyWith(firstName: 'A', templateId: 'tpl')
          .copyWith(clearTemplate: true);
      expect(f.templateId, isNull);
      expect(f.isValid, isFalse);
    });
  });

  group('Anfrage', () {
    test('getrimmt, leerer Nachname entfällt, Tag aus der Uhr', () {
      final NewPatientRequest r = NewPatientForm.initial(newId: gen)
          .copyWith(
            firstName: '\u00A0Anna\v',
            lastName: '\u00A0',
            injuryLabel: ' Knie\u00A0',
            referenceDate: const LocalDay(2026, 12, 1),
          )
          .prepare(clock)
          .request!;
      expect(r.firstName, 'Anna');
      expect(r.lastName, isNull);
      expect(r.injuryLabel, 'Knie');
      expect(r.localDay, const LocalDay(2026, 12, 21));
      expect(r.toRpcParams(), <String, Object?>{
        'p_id': 'id0',
        'p_first_name': 'Anna',
        'p_injury_label': 'Knie',
        'p_template_id': null,
        'p_local_day': '2026-12-21',
        'p_last_name': null,
        'p_reference_date': '2026-12-01',
      });
      expect(r.toString(), isNot(contains('Anna')));
    });
  });

  group('Anlege-ID (6.6 Schritt 2)', () {
    test('Eingaben vor dem ersten Senden ändern die ID nicht', () {
      final NewPatientForm f = base().copyWith(lastName: 'Berg');
      expect(f.createId, 'id0');
      expect(n, 1);
    });

    test('Wiederholung mit gleichem Fingerabdruck behält die ID', () {
      final NewPatientPreparation first = base().prepare(clock);
      final NewPatientPreparation again = first.form.prepare(clock);
      expect(again.request!.id, first.request!.id);
      // andere Schreibweise desselben Inhalts: gleicher Fingerabdruck
      final NewPatientForm same = first.form.copyWith(
        firstName: '\u00A0Anna ',
        injuryLabel: 'Kreuzband\v',
      );
      expect(same.createId, first.request!.id);
      expect(same.prepare(clock).request!.id, first.request!.id);
    });

    test('Wechsel des Tages ändert den Fingerabdruck nicht', () {
      final NewPatientPreparation first = base().prepare(clock);
      final NewPatientPreparation next = first.form.prepare(
        () => DateTime(2026, 12, 22, 0, 5),
      );
      expect(next.request!.id, first.request!.id);
      expect(next.request!.localDay, const LocalDay(2026, 12, 22));
    });

    test('geänderte Eingaben nach dem Senden bekommen eine neue ID', () {
      final NewPatientPreparation first = base().prepare(clock);
      final NewPatientForm changed = first.form.copyWith(
        injuryLabel: 'Meniskus',
        newId: gen,
      );
      expect(changed.createId, isNot(first.request!.id));
      expect(changed.wasSubmitted, isFalse);
      // zurückändern nach neuer ID: bleibt bei der neuen ID
      final NewPatientForm back = changed.copyWith(
        injuryLabel: 'Kreuzband',
        newId: gen,
      );
      expect(back.createId, changed.createId);
    });

    test('Nachname, Vorlage und Bezugsdatum gehören zum Fingerabdruck', () {
      final NewPatientForm sent = base().prepare(clock).form;
      for (final NewPatientForm f in <NewPatientForm>[
        sent.copyWith(lastName: 'Berg', newId: gen),
        sent.copyWith(templateId: 'tpl', newId: gen),
        sent.copyWith(referenceDate: const LocalDay(2026, 1, 1), newId: gen),
        sent.copyWith(firstName: 'Anne', newId: gen),
      ]) {
        expect(f.createId, isNot(sent.createId));
      }
    });

    test('ungültiger Versuch bindet keine ID', () {
      final NewPatientForm f = NewPatientForm.initial(newId: gen);
      final NewPatientForm edited = f
          .prepare(clock)
          .form
          .copyWith(firstName: 'A');
      expect(edited.createId, f.createId);
    });
  });
}
