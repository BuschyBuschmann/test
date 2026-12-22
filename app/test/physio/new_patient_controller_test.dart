// „Neuer Patient“ (Plan F2-7, PB-E; L6-A7, A8): Vorlage, Tor gegen
// Doppeltipp, verlorene Antwort mit gleicher ID, nur die letzte Antwort zählt.
import 'dart:async';

import 'package:curaone/backend/physio_backend.dart';
import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/new_patient_form.dart';
import 'package:curaone/logic/physio_error_kind.dart';
import 'package:curaone/physio/state/new_patient_controller.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'physio_test_support.dart';

void main() {
  late PhysioFakeBackend fake;
  late PhysioSession s;
  late NewPatientController c;
  int ids = 0;

  setUp(() async {
    fake = standardFake();
    s = await signedInSession(fake, inviteLinkBase: 'https://app.example/i');
    ids = 0;
    c = NewPatientController(s, newId: () => 'new-${++ids}');
    await c.loadTemplates();
  });

  PlanTemplateOption template(String id) =>
      c.templates.firstWhere((PlanTemplateOption t) => t.id == id);

  test('Vorlagen: Beispiele und eigene Praxis, keine fremde', () {
    expect(c.templatesState, TemplatesState.ready);
    expect(c.templates.map((PlanTemplateOption t) => t.id).toSet(), <String>{
      'tpl-kreuzband',
      'tpl-schulter',
    });
  });

  test('Vorlage füllt die Verletzung nur, wenn sie leer ist oder von der '
      'Vorlage stammt', () {
    c.selectTemplate(template('tpl-kreuzband'));
    expect(c.form.injuryLabel, 'Kreuzband');
    c.selectTemplate(template('tpl-schulter'));
    expect(c.form.injuryLabel, 'Schulter');
    c.setInjuryLabel('Rechtes Knie');
    c.selectTemplate(template('tpl-kreuzband'));
    expect(c.form.injuryLabel, 'Rechtes Knie');
    c.selectTemplate(null);
    expect(c.form.templateId, isNull);
  });

  test('Anlegen: Code, Link, Hauptphysio, Plan aus der Vorlage', () async {
    c
      ..setFirstName('  Paula ')
      ..selectTemplate(template('tpl-kreuzband'));
    await c.submit();
    expect(c.state, NewPatientState.created);
    final AccessCode code = c.result!;
    expect(code.firstName, 'Paula');
    expect(code.code, matches(RegExp(r'^[0-9A-Z]{5}-[0-9A-Z]{5}$')));
    expect(code.link, startsWith('https://app.example/i'));
    expect(code.expiresAt, kNow.add(const Duration(days: 14)));
    expect(code.toString().contains(code.code), isFalse);
    final FakePatientRow p = fake.patients['new-1']!;
    expect(p.mainPhysioId, 'ph-anna');
    expect(p.status, PatientStatus.invited);
    final FakePlanRow plan = fake.plans.values.firstWhere(
      (FakePlanRow r) => r.patientId == 'new-1',
    );
    expect(plan.phases, hasLength(2));
    expect(plan.currentPhaseId, plan.phases.first.id);
    expect(
      plan.items.where((PlanItem i) => i.easierVariantOf != null),
      hasLength(1),
    );
    // Eingaben sind danach gesperrt
    c.setFirstName('Anders');
    expect(c.form.firstName, '  Paula ');
  });

  test('ungültig: Fehler ohne Aufruf', () async {
    c.setFirstName('   ');
    await c.submit();
    expect(c.issues, isNotEmpty);
    expect(c.canSubmit, isFalse);
    expect(fake.calls['createPatient'], isNull);
  });

  test(
    'Doppeltipp: ein Aufruf, Eingaben während des Speicherns gesperrt',
    () async {
      c
        ..setFirstName('Paula')
        ..setInjuryLabel('Knie');
      final Completer<void> gate = fake.hold('createPatient');
      final Future<void> a = c.submit();
      final Future<void> b = c.submit();
      expect(c.isSaving, isTrue);
      c.setFirstName('Zwischendurch');
      expect(c.form.firstName, 'Paula');
      gate.complete();
      await Future.wait(<Future<void>>[a, b]);
      expect(fake.calls['createPatient'], 1);
      expect(
        fake.patients.keys.where((String k) => k.startsWith('new-')),
        <String>['new-1'],
      );
    },
  );

  test(
    'Antwort verloren: Wiederholung mit gleicher ID, ein Patient, neuer Code',
    () async {
      c
        ..setFirstName('Paula')
        ..setInjuryLabel('Knie');
      fake.failNext(
        'createPatient',
        PhysioFakeBackend.timeout,
        afterEffect: true,
      );
      await c.submit();
      expect(c.state, NewPatientState.failed);
      expect(c.error, PhysioErrorKind.timeout);
      final String? lost = fake.openCodeOf('new-1');
      expect(lost, isNotNull);
      await c.submit();
      expect(c.state, NewPatientState.created);
      expect(c.result!.patientId, 'new-1');
      expect(
        fake.patients.keys.where((String k) => k.startsWith('new-')),
        <String>['new-1'],
      );
      expect(
        fake.openCodeOf('new-1'),
        isNot(lost),
        reason: 'alter Code widerrufen',
      );
    },
  );

  test('geänderte Eingabe nach Fehler: neue ID', () async {
    c
      ..setFirstName('Paula')
      ..setInjuryLabel('Knie');
    fake.failNext('createPatient', PhysioFakeBackend.offline);
    await c.submit();
    expect(c.error, PhysioErrorKind.offline);
    c.setInjuryLabel('Hüfte');
    await c.submit();
    expect(c.result!.patientId, 'new-2');
  });

  test('idempotency_mismatch: neue ID, Eingaben bleiben', () async {
    c
      ..setFirstName('Paula')
      ..setInjuryLabel('Knie');
    fake.failNext(
      'createPatient',
      const BackendFailure(
        FailureKind.rejected,
        sqlState: 'P0001',
        message: 'idempotency_mismatch',
      ),
    );
    await c.submit();
    expect(c.error, PhysioErrorKind.idempotencyMismatch);
    expect(c.form.firstName, 'Paula');
    expect(c.form.createId, isNot('new-1'));
  });

  test('Server: gleiche ID mit anderen Eingaben wird abgelehnt', () async {
    LocalDay today = LocalDay.from(kNow);
    NewPatientRequest req(String first) => NewPatientRequest(
      id: 'same',
      firstName: first,
      injuryLabel: 'Knie',
      localDay: today,
    );
    await s.run((PhysioBackend b) => b.createPatient(req('Paula')));
    await expectLater(
      s.run((PhysioBackend b) => b.createPatient(req('Pia'))),
      throwsA(
        isA<BackendFailure>().having(
          (BackendFailure f) => f.message,
          'message',
          'idempotency_mismatch',
        ),
      ),
    );
    today = today.addDays(3);
    await expectLater(
      s.run((PhysioBackend b) => b.createPatient(req('Paula'))),
      throwsA(
        isA<BackendFailure>().having(
          (BackendFailure f) => f.message,
          'message',
          'invalid_local_day',
        ),
      ),
    );
  });

  test('fremde Vorlage: foreignId', () async {
    c
      ..setFirstName('Paula')
      ..selectTemplate(
        const PlanTemplateOption(
          id: 'tpl-nord',
          name: 'x',
          payload: <String, Object?>{'phases': <Object?>[]},
          injuryLabel: 'Hüfte',
        ),
      );
    await c.submit();
    expect(c.error, PhysioErrorKind.foreignId);
  });

  test(
    'Zurücksetzen während des Aufrufs: späte Antwort wird verworfen',
    () async {
      c
        ..setFirstName('Paula')
        ..setInjuryLabel('Knie');
      final Completer<void> gate = fake.hold('createPatient');
      final Future<void> pending = c.submit();
      await settle();
      c.reset();
      gate.complete();
      await pending;
      expect(c.state, NewPatientState.editing);
      expect(c.result, isNull);
      expect(c.form.firstName, '');
    },
  );

  test('Abmelden verwirft Formular und Ergebnis', () async {
    c
      ..setFirstName('Paula')
      ..setInjuryLabel('Knie');
    await c.submit();
    expect(c.result, isNotNull);
    await s.signOut();
    expect(c.result, isNull);
    expect(c.templates, isEmpty);
  });
}
