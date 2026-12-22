// Patientenseite (Plan F2-7, E2; L6-A9): Kopf, Hauptphysio mit Rückgängig,
// neuer Code (nur eingeladen/aktiv), Patientendaten.
import 'dart:async';

import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/physio_error_kind.dart';
import 'package:curaone/physio/state/patient_page_controller.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'physio_test_support.dart';

void main() {
  late PhysioFakeBackend fake;
  late PhysioSession s;

  setUp(() async {
    fake = standardFake();
    s = await signedInSession(fake);
  });

  Future<PatientPageController> page(String id) async {
    final PatientPageController c = PatientPageController(s, id);
    await c.load();
    return c;
  }

  test('Kopf mit Zählern', () async {
    final PatientPageController c = await page('pat-jonas');
    expect(c.state, PageLoadState.ready);
    expect(c.overview!.phaseCount, 2);
    expect(c.overview!.itemCount, 3);
    expect(c.overview!.treaterCount, 1);
    expect(c.overview!.appointmentCount, 3);
    expect(c.overview!.historyCount, 1);
  });

  test('Kopf nicht aktuell: Laden scheitert, alter Kopf mit Stand', () async {
    final PatientPageController c = await page('pat-jonas');
    expect(c.headerStale, isFalse);
    expect(c.headerStaleSince, isNull);
    fake.failNext('loadPatient', PhysioFakeBackend.offline);
    await c.load();
    expect(c.state, PageLoadState.ready);
    expect(c.overview, isNotNull);
    expect(c.headerStale, isTrue);
    expect(c.headerStaleSince, kNow);
    await c.load();
    expect(c.headerStale, isFalse);
    expect(c.headerStaleSince, isNull);
  });

  test('load meldet, ob die Antwort übernommen wurde', () async {
    final PatientPageController c = PatientPageController(s, 'pat-jonas');
    final Completer<void> gate = fake.hold('loadPatient');
    final Future<bool> first = c.load();
    await Future<void>.delayed(Duration.zero);
    expect(c.headerLoading, isTrue);
    final Future<bool> second = c.load();
    gate.complete();
    expect(await first, isFalse, reason: 'überholt');
    expect(await second, isTrue);
    expect(c.headerLoading, isFalse);
  });

  test('fremde Praxis: nicht gefunden', () async {
    final PatientPageController c = await page('pat-nord');
    expect(c.state, PageLoadState.notFound);
  });

  test('Hauptphysio wechseln', () async {
    final PatientPageController c = await page('pat-jonas');
    await c.loadPhysios();
    expect(c.physios.map((p) => p.id), <String>[
      'ph-anna',
      'ph-ben',
    ], reason: 'nur die eigene Praxis');
    expect(await c.setMainPhysio('ph-ben'), isTrue);
    expect(fake.patients['pat-jonas']!.mainPhysioId, 'ph-ben');
    expect(c.overview!.row.mainPhysioId, 'ph-ben');
  });

  test(
    'Hauptphysio aus fremder Praxis: abgelehnt, Tor gegen Doppeltipp',
    () async {
      final PatientPageController c = await page('pat-jonas');
      expect(await c.setMainPhysio('ph-clara'), isFalse);
      expect(c.mainPhysioError, PhysioErrorKind.notAllowed);
      final Completer<void> gate = fake.hold('setMainPhysio');
      final Future<bool> a = c.setMainPhysio('ph-ben');
      expect(await c.setMainPhysio('ph-ben'), isFalse);
      gate.complete();
      expect(await a, isTrue);
      expect(fake.calls['setMainPhysio'], 2);
    },
  );

  test('neuer Code: alter widerrufen, Code nur im Speicher', () async {
    final PatientPageController c = await page('pat-lea');
    expect(canRegenerateInvitation(c.overview!.row.status), isTrue);
    expect(regenerateRevokesDevice(PatientStatus.invited), isFalse);
    expect(regenerateRevokesDevice(PatientStatus.active), isTrue);
    await c.regenerateInvitation();
    expect(c.regenerateState, ActionState.done);
    expect(c.newCode!.firstName, 'Lea');
    expect(fake.openCodeOf('pat-lea'), isNot('K7M2Q9XH4T'));
    expect(
      fake.invitations.where((i) => i.patientId == 'pat-lea' && i.isOpen),
      hasLength(1),
    );
    c.clearNewCode();
    expect(c.newCode, isNull);
  });

  test('neuer Code bei gelöschtem Zugang: kein Aufruf', () async {
    final PatientPageController c = await page('pat-eva');
    expect(canRegenerateInvitation(c.overview!.row.status), isFalse);
    await c.regenerateInvitation();
    expect(fake.calls['regenerateInvitation'], isNull);
    expect(c.newCode, isNull);
  });

  test(
    'Patientendaten: Pflichtfelder nach Unicode-Trim, dann gespeichert',
    () async {
      final PatientPageController c = await page('pat-jonas');
      final LocalDay day = LocalDay.from(kNow).addDays(-30);
      expect(
        await c.savePatientData(
          lastName: '',
          injuryLabel: '\u2003',
          referenceDate: null,
        ),
        <PatientDataIssue>[
          PatientDataIssue.injuryLabelRequired,
          PatientDataIssue.referenceDateRequired,
        ],
      );
      expect(fake.calls['updatePatientData'], isNull);
      await c.savePatientData(
        lastName: '  ',
        injuryLabel: ' Kreuzband links ',
        referenceDate: day,
      );
      expect(c.dataState, ActionState.done);
      expect(fake.patients['pat-jonas']!.lastName, isNull);
      expect(fake.injuries['inj-pat-jonas']!.label, 'Kreuzband links');
      expect(fake.injuries['inj-pat-jonas']!.referenceDate, day);
      expect(c.overview!.row.injuryLabel, 'Kreuzband links');
    },
  );

  test('Patientendaten offline: Fehler, nichts geändert', () async {
    final PatientPageController c = await page('pat-jonas');
    fake.failNext('updatePatientData', PhysioFakeBackend.offline);
    await c.savePatientData(
      lastName: 'Neu',
      injuryLabel: 'Knie',
      referenceDate: LocalDay.from(kNow),
    );
    expect(c.dataState, ActionState.failed);
    expect(c.dataError, PhysioErrorKind.offline);
    expect(fake.patients['pat-jonas']!.lastName, 'Keller');
  });
}
