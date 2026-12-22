import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/new_injury_form.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  int n = 0;
  String gen() => 'id${n++}';
  final DateTime now = DateTime(2026, 12, 21, 23, 30);
  DateTime clock() => now;
  setUp(() => n = 0);

  NewInjuryForm base() => NewInjuryForm.initial(
    patientId: 'pat',
    expectedInjuryId: 'inj',
    newId: gen,
  );

  test('Pflicht: Verletzung oder Vorlage, Leerraum zählt als leer', () {
    expect(base().issues, <NewInjuryIssue>[
      NewInjuryIssue.injuryOrTemplateRequired,
    ]);
    expect(base().copyWith(label: '\u00A0\v').issues, <NewInjuryIssue>[
      NewInjuryIssue.injuryOrTemplateRequired,
    ]);
    expect(base().copyWith(label: 'Meniskus').isValid, isTrue);
    expect(base().copyWith(templateId: 'tpl').isValid, isTrue);
    final NewInjuryPreparation p = base().prepare(clock);
    expect(p.isValid, isFalse);
    expect(p.request, isNull);
    expect(p.form.wasSubmitted, isFalse);
  });

  test('Anfrage mit erwarteter Verletzung, Tag der Uhr und Parametern', () {
    final NewInjuryPreparation p = base()
        .copyWith(
          label: '\u00A0Meniskus ',
          referenceDate: const LocalDay(2026, 12, 1),
        )
        .prepare(clock);
    final NewInjuryRequest r = p.request!;
    expect(r.label, 'Meniskus');
    expect(r.localDay, const LocalDay(2026, 12, 21));
    expect(r.toRpcParams(), <String, Object?>{
      'p_patient_id': 'pat',
      'p_id': 'id0',
      'p_expected_injury_id': 'inj',
      'p_label': 'Meniskus',
      'p_template_id': null,
      'p_local_day': '2026-12-21',
      'p_reference_date': '2026-12-01',
    });
  });

  test('Patient ohne aktive Verletzung: erwartet null', () {
    final NewInjuryRequest r = NewInjuryForm.initial(
      patientId: 'p',
      newId: gen,
    ).copyWith(templateId: 't').prepare(clock).request!;
    expect(r.toRpcParams()['p_expected_injury_id'], isNull);
    expect(r.label, isNull);
  });

  test('Wiederholung gleiche ID, geänderte Eingaben neue ID', () {
    final NewInjuryForm bound = base().copyWith(label: 'A').prepare(clock).form;
    expect(bound.wasSubmitted, isTrue);
    expect(bound.copyWith(label: ' A ', newId: gen).startId, 'id0');
    final NewInjuryForm changed = bound.copyWith(templateId: 'tpl', newId: gen);
    expect(changed.startId, 'id1');
    expect(changed.wasSubmitted, isFalse);
    expect(changed.expectedInjuryId, 'inj');
    expect(changed.patientId, 'pat');
    // Datum zurücksetzen zählt auch als Änderung.
    final NewInjuryForm dated = bound
        .copyWith(referenceDate: const LocalDay(2026, 1, 1))
        .prepare(clock)
        .form;
    expect(
      dated.copyWith(clearReferenceDate: true, newId: gen).startId,
      isNot(dated.startId),
    );
  });

  test('isDirty und toString ohne Name', () {
    expect(base().isDirty, isFalse);
    expect(base().copyWith(label: '\u00A0').isDirty, isFalse);
    final NewInjuryForm f = base().copyWith(label: 'Geheimname');
    expect(f.isDirty, isTrue);
    expect(f.toString(), isNot(contains('Geheimname')));
    expect(f.prepare(clock).request.toString(), isNot(contains('Geheimname')));
  });
}
