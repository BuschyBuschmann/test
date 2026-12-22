// „Neue Verletzung“ (Plan F2-8, PB-7; L7-A12, A17): Pflichtangabe, Vorlage,
// Tor gegen Doppeltipp, Wiederholung mit derselben ID, neue ID bei geänderten
// Eingaben und bei idempotency_mismatch, Konflikt, Uhr des Geräts.
import 'dart:async';

import 'package:curaone/backend/physio_backend.dart';
import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/new_injury_form.dart';
import 'package:curaone/logic/physio_error_kind.dart';
import 'package:curaone/physio/state/new_injury_controller.dart';
import 'package:curaone/physio/state/new_patient_controller.dart'
    show TemplatesState;
import 'package:curaone/physio/state/physio_session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'physio_test_support.dart';

void main() {
  late PhysioFakeBackend fake;
  late PhysioSession s;
  late NewInjuryController c;
  int ids = 0;

  setUp(() async {
    fake = standardFake();
    s = await signedInSession(fake);
    ids = 0;
    c = NewInjuryController(
      s,
      'pat-jonas',
      expectedInjuryId: 'inj-pat-jonas',
      newId: () => 'inj-new-${++ids}',
    );
  });

  int injuriesOf(String patient) => fake.injuries.values
      .where((FakeInjuryRow i) => i.patientId == patient)
      .length;

  test('ohne Angabe: Eingabefehler, kein Aufruf, Knopf nicht aktiv', () async {
    expect(c.canSubmit, isFalse);
    expect(c.hasUnsavedInput, isFalse);
    expect(await c.submit(), isFalse);
    expect(c.issues, <NewInjuryIssue>[NewInjuryIssue.injuryOrTemplateRequired]);
    expect(fake.calls['startNewInjury'], isNull);
    c.setLabel('   ');
    expect(c.canSubmit, isFalse);
    expect(c.hasUnsavedInput, isFalse);
  });

  test(
    'Anlegen mit Name: aktive Verletzung wechselt, Liste lädt neu',
    () async {
      c.setLabel('  Schulter  ');
      c.setReferenceDate(const LocalDay(2026, 12, 1));
      expect(c.hasUnsavedInput, isTrue);
      expect(await c.submit(), isTrue);
      expect(c.state, NewInjuryState.created);
      expect(c.hasUnsavedInput, isFalse);
      expect(fake.injuries['inj-pat-jonas']!.closedOn, isNotNull);
      expect(fake.injuries['inj-new-1']!.label, 'Schulter');
      expect(
        fake.injuries['inj-new-1']!.referenceDate,
        const LocalDay(2026, 12, 1),
      );
      await settle();
      expect(fake.calls['loadPatientList'], greaterThanOrEqualTo(1));
    },
  );

  test('Vorlage füllt leeren Namen, überschreibt keinen eigenen', () async {
    await c.loadTemplates();
    expect(c.templatesState, TemplatesState.ready);
    final PlanTemplateOption kreuz = c.templates.firstWhere(
      (PlanTemplateOption t) => t.id == 'tpl-kreuzband',
    );
    final PlanTemplateOption schulter = c.templates.firstWhere(
      (PlanTemplateOption t) => t.id == 'tpl-schulter',
    );
    c.selectTemplate(kreuz);
    expect(c.form.label, 'Kreuzband');
    expect(c.injuryFromTemplate, isTrue);
    c.selectTemplate(schulter);
    expect(c.form.label, 'Schulter', reason: 'noch der Vorlagenwert');
    c.setLabel('Meine Verletzung');
    expect(c.injuryFromTemplate, isFalse);
    c.selectTemplate(kreuz);
    expect(c.form.label, 'Meine Verletzung');
    expect(c.selectedTemplate!.id, 'tpl-kreuzband');
    c.selectTemplate(null);
    expect(c.form.templateId, isNull);
    expect(c.form.label, 'Meine Verletzung');
  });

  test('nur Vorlage: Name kommt vom Server, Phasen werden kopiert', () async {
    await c.loadTemplates();
    c.selectTemplate(c.templates.firstWhere((t) => t.id == 'tpl-kreuzband'));
    c.setLabel('');
    expect(c.canSubmit, isTrue);
    expect(await c.submit(), isTrue);
    expect(fake.injuries['inj-new-1']!.label, 'Kreuzband');
  });

  test(
    'Vorlagen laden scheitert: Zustand error, Anlegen ohne Vorlage möglich',
    () async {
      fake.failNext('loadTemplates', PhysioFakeBackend.offline);
      await c.loadTemplates();
      expect(c.templatesState, TemplatesState.error);
      c.setLabel('Schulter');
      expect(await c.submit(), isTrue);
      await c.loadTemplates();
      expect(c.templatesState, TemplatesState.ready);
    },
  );

  test('Doppeltipp: ein Aufruf, Eingaben gesperrt, nicht verlassbar', () async {
    c.setLabel('Schulter');
    final Completer<void> gate = fake.hold('startNewInjury');
    final Future<bool> first = c.submit();
    await settle();
    expect(c.isSaving, isTrue);
    expect(c.isBusy, isTrue);
    expect(c.canSubmit, isFalse);
    c.setLabel('Knie');
    expect(c.form.label, 'Schulter');
    expect(await c.submit(), isFalse);
    gate.complete();
    expect(await first, isTrue);
    expect(fake.calls['startNewInjury'], 1);
    expect(injuriesOf('pat-jonas'), 2);
  });

  test(
    'Antwort verloren: Wiederholung mit derselben ID, keine zweite Verletzung',
    () async {
      c.setLabel('Schulter');
      fake.failNext(
        'startNewInjury',
        PhysioFakeBackend.timeout,
        afterEffect: true,
      );
      expect(await c.submit(), isFalse);
      expect(c.error, PhysioErrorKind.timeout);
      expect(c.state, NewInjuryState.failed);
      expect(c.form.label, 'Schulter');
      expect(
        injuriesOf('pat-jonas'),
        2,
        reason: 'der Server hat schon gewechselt',
      );
      expect(await c.submit(), isTrue);
      expect(injuriesOf('pat-jonas'), 2);
      expect(ids, 1);
    },
  );

  test('Fehler ohne Wirkung: Wiederholung gleicher ID gelingt', () async {
    c.setLabel('Schulter');
    fake.failNext('startNewInjury', PhysioFakeBackend.offline);
    expect(await c.submit(), isFalse);
    expect(c.error, PhysioErrorKind.offline);
    expect(await c.submit(), isTrue);
    expect(fake.injuries.containsKey('inj-new-1'), isTrue);
  });

  test('geänderte Eingabe nach einem Versuch: neue ID', () async {
    c.setLabel('Schulter');
    fake.failNext('startNewInjury', PhysioFakeBackend.offline);
    await c.submit();
    final String first = c.form.startId;
    c.setLabel('Knie');
    expect(c.form.startId, isNot(first));
    expect(await c.submit(), isTrue);
  });

  test('idempotency_mismatch: neue ID, Eingaben bleiben', () async {
    c.setLabel('Schulter');
    c.setReferenceDate(const LocalDay(2026, 12, 5));
    fake.failNext(
      'startNewInjury',
      const BackendFailure(
        FailureKind.rejected,
        sqlState: 'P0001',
        message: 'idempotency_mismatch',
      ),
    );
    expect(await c.submit(), isFalse);
    expect(c.error, PhysioErrorKind.idempotencyMismatch);
    expect(c.form.label, 'Schulter');
    expect(c.form.referenceDate, const LocalDay(2026, 12, 5));
    expect(c.form.startId, 'inj-new-2');
    expect(c.form.wasSubmitted, isFalse);
    expect(await c.submit(), isTrue);
    expect(fake.injuries.containsKey('inj-new-2'), isTrue);
  });

  test('Konflikt: anderswo gewechselt, Eingaben bleiben, Neu laden', () async {
    await fake.startNewInjury(
      NewInjuryRequest(
        patientId: 'pat-jonas',
        id: 'inj-anderswo',
        expectedInjuryId: 'inj-pat-jonas',
        label: 'Rücken',
        localDay: const LocalDay(2026, 12, 21),
      ),
    );
    c.setLabel('Schulter');
    expect(await c.submit(), isFalse);
    expect(c.error, PhysioErrorKind.conflict);
    expect(c.isStale, isTrue);
    expect(c.form.label, 'Schulter');
    expect(injuriesOf('pat-jonas'), 2);
    // Nach „Neu laden“: Formular gegen die jetzt aktive Verletzung
    c.reset(expectedInjuryId: 'inj-anderswo');
    expect(c.state, NewInjuryState.editing);
    c.setLabel('Schulter');
    expect(await c.submit(), isTrue);
    expect(injuriesOf('pat-jonas'), 3);
  });

  test(
    'Uhr des Geräts weicht ab: invalid_local_day, Eingaben bleiben',
    () async {
      c.setLabel('Schulter');
      fake.failNext(
        'startNewInjury',
        const BackendFailure(
          FailureKind.rejected,
          sqlState: 'P0001',
          message: 'invalid_local_day',
        ),
      );
      expect(await c.submit(), isFalse);
      expect(c.error, PhysioErrorKind.invalidLocalDay);
      expect(c.form.label, 'Schulter');
    },
  );

  test('fremde Vorlage und fremder Patient', () async {
    final NewInjuryController other = NewInjuryController(
      s,
      'pat-nord',
      expectedInjuryId: 'inj-pat-nord',
    );
    other.setLabel('Knie');
    expect(await other.submit(), isFalse);
    expect(other.error, PhysioErrorKind.notAllowed);
    c.selectTemplate(
      const PlanTemplateOption(
        id: 'tpl-nord',
        name: 'x',
        payload: <String, Object?>{},
      ),
    );
    expect(await c.submit(), isFalse);
    expect(c.error, PhysioErrorKind.foreignId);
  });

  test(
    'Abmelden während des Anlegens: Antwort verworfen, Formular leer',
    () async {
      c.setLabel('Schulter');
      final Completer<void> gate = fake.hold('startNewInjury');
      final Future<bool> pending = c.submit();
      await settle();
      await s.signOut();
      gate.complete();
      expect(await pending, isFalse);
      expect(c.state, NewInjuryState.editing);
      expect(c.form.label, '');
      expect(c.hasUnsavedInput, isFalse);
      expect(c.templatesState, TemplatesState.initial);
    },
  );

  test('Sitzung abgelaufen und erneuert: Anlegen gelingt', () async {
    fake
      ..refreshSucceeds = true
      ..expireSession(emitEvent: false);
    c.setLabel('Schulter');
    expect(await c.submit(), isTrue);
  });

  test('dispose während des Anlegens: keine Benachrichtigung mehr', () async {
    c.setLabel('Schulter');
    int notified = 0;
    c.addListener(() => notified++);
    final Completer<void> gate = fake.hold('startNewInjury');
    final Future<bool> pending = c.submit();
    await settle();
    final int before = notified;
    c.dispose();
    gate.complete();
    expect(await pending, isFalse);
    expect(notified, before);
  });

  test('Name nicht in toString', () {
    c.setLabel('Geheimer Befund');
    expect(c.form.toString().contains('Geheimer'), isFalse);
    expect(c.toString().contains('Geheimer'), isFalse);
  });
}
