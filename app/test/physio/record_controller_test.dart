// Akte-Pflege (Plan F2-7, P-4; L6-A12): Pflichtfelder, Client-ID ohne
// Doppeleintrag, nur eigene Termine änderbar, Behandler löschen.
import 'dart:async';

import 'package:curaone/backend/physio_backend.dart';
import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/physio_error_kind.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:curaone/physio/state/record_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'physio_test_support.dart';

void main() {
  late PhysioFakeBackend fake;
  late PhysioSession s;
  late RecordController c;
  int ids = 0;

  setUp(() async {
    fake = standardFake();
    s = await signedInSession(fake);
    ids = 0;
    c = RecordController(s, 'pat-jonas', newId: () => 'rec-${++ids}');
    await c.load();
  });

  PhysioAppointment appointment(String id) =>
      c.record.appointments.firstWhere((PhysioAppointment a) => a.id == id);

  test('Laden, sortiert; nur eigene Termine sind änderbar', () {
    expect(c.state, RecordLoadState.ready);
    expect(c.record.appointments.map((PhysioAppointment a) => a.id), <String>[
      'ap-own',
      'ap-patient',
      'ap-ben',
    ]);
    expect(c.canEditAppointment(appointment('ap-own')), isTrue);
    expect(c.canEditAppointment(appointment('ap-ben')), isFalse);
    expect(c.canEditAppointment(appointment('ap-patient')), isFalse);
  });

  test('Pflichtfelder nach Unicode-Trim', () async {
    final RecordWrite t = await c.saveTreater(
      const TreaterFields(role: '\u00A0', name: ''),
    );
    expect(t.issues, <RecordIssue>[
      RecordIssue.roleRequired,
      RecordIssue.nameRequired,
    ]);
    final RecordWrite a = await c.saveAppointment(const AppointmentFields());
    expect(a.issues, <RecordIssue>[
      RecordIssue.titleRequired,
      RecordIssue.dateRequired,
    ]);
    final RecordWrite h = await c.saveHistoryEntry(const HistoryFields());
    expect(h.issues, <RecordIssue>[
      RecordIssue.kindRequired,
      RecordIssue.titleRequired,
    ]);
    expect(fake.calls['saveTreater'], isNull);
  });

  test(
    'neuer Behandler: Antwort verloren, Wiederholung ohne Doppeleintrag',
    () async {
      fake.failNext(
        'saveTreater',
        PhysioFakeBackend.timeout,
        afterEffect: true,
      );
      const TreaterFields f = TreaterFields(
        role: ' Orthopädin ',
        name: 'Dr. Weiß',
      );
      final RecordWrite first = await c.saveTreater(f);
      expect(first.error, PhysioErrorKind.timeout);
      final RecordWrite second = await c.saveTreater(f);
      expect(second.isOk, isTrue);
      expect(
        fake.treaters.values.where(
          ((String, Treater) e) => e.$1 == 'pat-jonas',
        ),
        hasLength(2),
      );
      expect(fake.treaters['rec-1']!.$2.role, 'Orthopädin');
      // nach Erfolg bekommt der nächste neue Eintrag eine neue ID
      await c.saveTreater(const TreaterFields(role: 'Arzt', name: 'Dr. Ost'));
      expect(fake.treaters.containsKey('rec-2'), isTrue);
    },
  );

  test('eigener Termin ändern; fremder Termin ohne Aufruf abgelehnt', () async {
    final DateTime at = DateTime(2026, 12, 28, 9, 30);
    final RecordWrite ok = await c.saveAppointment(
      AppointmentFields(id: 'ap-own', title: 'Kontrolle 2', startsAt: at),
    );
    expect(ok.isOk, isTrue);
    expect(fake.appointments['ap-own']!.$2.title, 'Kontrolle 2');
    expect(fake.appointments['ap-own']!.$2.startsAt, at.toUtc());
    final RecordWrite denied = await c.saveAppointment(
      AppointmentFields(id: 'ap-ben', title: 'x', startsAt: at),
    );
    expect(denied.error, PhysioErrorKind.notAllowed);
    expect(
      (await c.deleteAppointment('ap-patient')).error,
      PhysioErrorKind.notAllowed,
    );
    expect(fake.calls['saveAppointment'], 1);
    expect(fake.calls['deleteAppointment'], isNull);
  });

  test('Server lehnt fremden Termin auch direkt ab (RLS im Fake)', () async {
    await expectLater(
      s.run(
        (PhysioBackend b) => b.saveAppointment(
          'pat-jonas',
          AppointmentInput(id: 'ap-ben', title: 'x', startsAt: kNow),
        ),
      ),
      throwsA(anything),
    );
    expect(fake.appointments['ap-ben']!.$2.title, 'Krafttest');
  });

  test('Behandler löschen: Termine bleiben ohne Behandler', () async {
    expect(appointment('ap-own').treaterId, 'tr-1');
    final RecordWrite r = await c.deleteTreater('tr-1');
    expect(r.isOk, isTrue);
    expect(c.record.treaters, isEmpty);
    expect(appointment('ap-own').treaterId, isNull);
    expect(fake.appointments['ap-own']!.$2.treaterId, isNull);
    // Löschen ohne Treffer gilt als erledigt
    expect((await c.deleteTreater('tr-1')).isOk, isTrue);
  });

  test('Krankengeschichte: absteigend, ohne Datum zuletzt', () async {
    await c.saveHistoryEntry(
      HistoryFields(
        kind: 'Befund',
        title: 'MRT',
        occurredOn: LocalDay.from(kNow),
      ),
    );
    await c.saveHistoryEntry(
      const HistoryFields(kind: 'Notiz', title: 'Ohne Datum'),
    );
    expect(c.record.history.map((HistoryEntry h) => h.title), <String>[
      'MRT',
      'Kreuzbandplastik',
      'Ohne Datum',
    ]);
  });

  test('ein Schreibvorgang zur Zeit', () async {
    final Completer<void> gate = fake.hold('saveHistoryEntry');
    final Future<RecordWrite> a = c.saveHistoryEntry(
      const HistoryFields(kind: 'OP', title: 'A'),
    );
    expect(c.isWriting, isTrue);
    final RecordWrite b = await c.saveHistoryEntry(
      const HistoryFields(kind: 'OP', title: 'B'),
    );
    expect(b.busy, isTrue);
    gate.complete();
    expect((await a).isOk, isTrue);
    expect(fake.calls['saveHistoryEntry'], 1);
  });

  test('fremde Praxis: leere Akte, Schreiben abgelehnt', () async {
    final RecordController nord = RecordController(s, 'pat-nord');
    await nord.load();
    expect(nord.record.treaters, isEmpty);
    final RecordWrite w = await nord.saveTreater(
      const TreaterFields(role: 'Arzt', name: 'X'),
    );
    expect(w.error, PhysioErrorKind.notAllowed);
  });
}
