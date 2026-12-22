// Patientenliste (Plan F2-7, PB-A; L6-A5, A6): Daten der Sicht im Fake,
// Reiter, Suche, Warnmarker, „letzter Aufruf gewinnt“, Fehler mit
// sichtbarer Liste.
import 'dart:async';

import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/physio_error_kind.dart';
import 'package:curaone/logic/physio_patient_list.dart';
import 'package:curaone/physio/state/patient_list_controller.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'physio_test_support.dart';

void main() {
  late PhysioFakeBackend fake;
  late PhysioSession s;
  late PatientListController list;

  setUp(() async {
    fake = standardFake();
    s = await signedInSession(fake);
    list = s.patients;
  });

  PatientListRow row(String id) =>
      list.allRows.firstWhere((PatientListRow r) => r.patientId == id);

  test('nur Patienten der eigenen Praxis', () {
    expect(list.state, ListLoadState.ready);
    expect(
      list.allRows.map((PatientListRow r) => r.patientId).toSet(),
      <String>{
        'pat-jonas',
        'pat-mia',
        'pat-lea',
        'pat-tom',
        'pat-eva',
        'pat-ida',
      },
    );
  });

  test('Sicht: aktive Verletzung, aktuelle Phase, Einladung, Termin', () {
    final PatientListRow jonas = row('pat-jonas');
    expect(jonas.injuryLabel, 'Kreuzband');
    expect(jonas.phaseTitle, 'Belastung');
    // 0-basiert: Position 1 ist „Phase 2“ von 2.
    expect(jonas.phasePosition, 1);
    expect(jonas.phaseNumber, 2);
    expect(jonas.phaseCount, 2);
    // nur vergangene Termine eines Physios zählen
    expect(jonas.lastAppointmentAt, kNow.subtract(const Duration(days: 3)));
    expect(row('pat-lea').invitationExpiresAt, isNotNull);
    expect(row('pat-jonas').invitationExpiresAt, isNull);
    // abgeschlossene Verletzung: keine aktive
    expect(row('pat-ida').injuryId, isNull);
  });

  test('Warnzeichen: drei Stimmungs-Zeilen eines Eingangs sind eine Meldung, '
      'gesehene zählen nicht', () {
    expect(row('pat-mia').warnings.count, 1);
    expect(row('pat-jonas').warnings.count, 1);
    expect(row('pat-lea').warnings.count, 0);
  });

  test('Reiter, Zählung, Suche und Treffer im anderen Reiter', () {
    expect(list.tab, PatientListTab.mine);
    final Set<String> mine = list.visibleRows
        .map((PatientListRow r) => r.patientId)
        .toSet();
    expect(mine, containsAll(<String>['pat-jonas', 'pat-lea']));
    expect(mine.contains('pat-mia'), isFalse);
    expect(list.warningCountInTab, 1);
    list.setQuery('mia');
    expect(list.visibleRows, isEmpty);
    expect(list.otherTabMatchCount, 1);
    list.setTab(PatientListTab.practice);
    expect(list.visibleRows.single.patientId, 'pat-mia');
    expect(list.otherTabMatchCount, 0);
  });

  test('letzter Aufruf gewinnt', () async {
    final Completer<void> gate = fake.hold('loadPatientList');
    final Future<void> first = list.load();
    await settle();
    fake.patients['pat-neu'] = FakePatientRow(
      id: 'pat-neu',
      practiceId: 'practice-1',
      firstName: 'Neu',
      mainPhysioId: 'ph-anna',
      status: PatientStatus.invited,
    );
    await list.load();
    expect(
      list.allRows.any((PatientListRow r) => r.patientId == 'pat-neu'),
      isTrue,
    );
    gate.complete();
    await first;
    expect(
      list.allRows.any((PatientListRow r) => r.patientId == 'pat-neu'),
      isTrue,
      reason: 'ältere Antwort überschreibt nicht',
    );
    expect(list.isLoading, isFalse);
  });

  test(
    'Fehler beim Aktualisieren: Liste bleibt, Fehler wird gemeldet',
    () async {
      fake.failNext('loadPatientList', PhysioFakeBackend.offline);
      await list.load();
      expect(list.state, ListLoadState.ready);
      expect(list.error, PhysioErrorKind.offline);
      expect(list.allRows, isNotEmpty);
      await list.load();
      expect(list.error, isNull);
    },
  );

  test('erstes Laden scheitert: Fehlerzustand', () async {
    await s.signOut();
    fake.failNext('loadPatientList', PhysioFakeBackend.timeout);
    await s.signIn(PhysioFakeBackend.annaEmail, PhysioFakeBackend.demoPassword);
    await settle();
    expect(list.state, ListLoadState.error);
    expect(list.error, PhysioErrorKind.timeout);
  });
}
