// Sicht der Akte (F2-4b3, B3-A2 bis B3-A9, B3-A5): Übersicht, Überlagerung der
// Warteschlange, Gruppierung, Entwurf, Krankengeschichte.
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/date_format.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:curaone/logic/path_derivation.dart';
import 'package:curaone/logic/record_view.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/framework_builders.dart';

final DateTime _t0 = DateTime.utc(2026, 10, 1, 8);

Appointment _appt(
  String id,
  DateTime at, {
  AppointmentAuthor author = AppointmentAuthor.physio,
  String title = 'T',
  String? location,
}) => Appointment(
  id: id,
  startsAt: at,
  title: title,
  author: author,
  location: location,
);

Framework _fw({
  List<Appointment> appointments = const <Appointment>[],
  List<HistoryEntry> history = const <HistoryEntry>[],
  Plan? plan0,
  bool noPlan = false,
  bool noInjury = false,
}) {
  final Framework base = sampleFramework(plan0: plan0);
  return Framework(
    patient: base.patient,
    injury: noInjury ? null : base.injury,
    plan: noPlan ? null : base.plan,
    exercises: base.exercises,
    treaters: base.treaters,
    appointments: appointments,
    history: history,
  );
}

OutboxEntry _upsert(
  String id, {
  String entry = 'e',
  String patient = kPatientId,
  String title = 'Eigener',
  DateTime? at,
  String? location,
  int attempts = 0,
  bool deferred = false,
  String? blockedBy,
}) => appointmentUpsertEntry(
  entryId: entry,
  now: _t0,
  appointmentId: id,
  patientId: patient,
  startsAt: at ?? DateTime.utc(2026, 11, 3, 9),
  title: title,
  location: location,
).copyWith(attempts: attempts, deferred: deferred, blockedBy: blockedBy);

OutboxEntry _delete(String id, {String entry = 'd'}) =>
    appointmentDeleteEntry(entryId: entry, now: _t0, appointmentId: id);

List<AppointmentEntry> _overlay(Framework f, List<OutboxEntry> e) =>
    appointmentEntries(f, Outbox(e), kPatientId);

void main() {
  group('RecordOverview', () {
    test('Plan mit Phasen: Zeilen, aktuelle Phase, Übungszahl nach R6', () {
      final Plan p = plan(
        phases: <Phase>[phase('ph1', 0), phase('ph2', 1)],
        items: <PlanItem>[
          item('a'),
          item('b', position: 1),
          item('c', position: 2, release: Release.prepared),
          item('v', position: 3, easierVariantOf: 'a'),
          item('d', phaseId: 'ph2', position: 4),
        ],
      );
      final Framework f = _fw(plan0: p);
      final RecordOverview o = RecordOverview.from(
        f,
        DerivedPath.unavailable(),
      );
      expect(o.hasPlan, isTrue);
      expect(o.injuryLabel, 'Kreuzband');
      expect(o.phaseLines.map((PlanPhaseLine l) => l.exerciseCount), <int>[
        2,
        1,
      ]);
      expect(o.phaseLines.map((PlanPhaseLine l) => l.isCurrent), <bool>[
        true,
        false,
      ]);
      expect(o.phaseTitle, p.phases.first.title);
      expect(o.planUpdatedOn, isNull);
      expect(o.planUpdatedText, isNull);
    });

    test('Woche und Phase kommen aus dem abgeleiteten Pfad', () {
      final Framework f = _fw();
      final DerivedPath path = DerivedPath(
        model: DerivedPath.unavailable().model,
        week: 4,
        phase: 2,
        phaseTitle: 'Aufbau',
        unitToComplete: null,
        fromPlan: true,
      );
      final RecordOverview o = RecordOverview.from(f, path);
      expect(o.week, 4);
      expect(o.phase, 2);
      expect(o.phaseTitle, 'Aufbau');
    });

    test('ohne Verletzungsdatum keine „Woche N“ (week 0), Phase bleibt', () {
      final DerivedPath path = DerivedPath(
        model: DerivedPath.unavailable().model,
        week: 1,
        phase: 2,
        phaseTitle: 'Aufbau',
        unitToComplete: null,
        fromPlan: true,
      );
      final RecordOverview o = RecordOverview.from(_fw(noInjury: true), path);
      expect(o.hasPlan, isTrue);
      expect(o.injuryLabel, isNull);
      expect(o.week, 0);
      expect(o.phase, 2);
      expect(o.phaseTitle, 'Aufbau');
    });

    test('kein Plan: hasPlan false, Verletzung bleibt', () {
      final RecordOverview o = RecordOverview.from(
        _fw(noPlan: true),
        DerivedPath.unavailable(),
      );
      expect(o.hasPlan, isFalse);
      expect(o.phaseLines, isEmpty);
      expect(o.week, 0);
      expect(o.phaseTitle, isNull);
      expect(o.injuryLabel, 'Kreuzband');
    });

    test('Plan ohne Phasen zählt als kein Plan', () {
      final RecordOverview o = RecordOverview.from(
        _fw(
          plan0: plan(phases: <Phase>[], items: <PlanItem>[]),
        ),
        DerivedPath.unavailable(),
      );
      expect(o.hasPlan, isFalse);
    });

    test('keine Verletzung: injuryLabel null', () {
      final RecordOverview o = RecordOverview.from(
        _fw(noInjury: true, noPlan: true),
        DerivedPath.unavailable(),
      );
      expect(o.injuryLabel, isNull);
      expect(o.hasPlan, isFalse);
    });

    test('Planstand: Ortstag und Text; ohne Angabe entfällt er', () {
      final Plan base = plan();
      final Plan withDate = Plan(
        id: base.id,
        injuryId: base.injuryId,
        version: base.version,
        currentPhaseId: base.currentPhaseId,
        closed: base.closed,
        phases: base.phases,
        items: base.items,
        updatedAt: DateTime.utc(2026, 9, 3, 12),
      );
      final RecordOverview o = RecordOverview.from(
        _fw(plan0: withDate),
        DerivedPath.unavailable(),
      );
      expect(
        o.planUpdatedOn,
        LocalDay.from(DateTime.utc(2026, 9, 3, 12).toLocal()),
      );
      expect(
        o.planUpdatedText,
        startsWith('Zuletzt von deinem Physio geändert: '),
      );
      expect(o.planUpdatedText, contains('3.\u00A0Sept.\u00A02026'));
    });
  });

  group('appointmentEntries (Überlagerung)', () {
    final Appointment physio = _appt('p1', DateTime.utc(2026, 11, 5, 9));
    final Appointment own = _appt(
      'o1',
      DateTime.utc(2026, 11, 6, 9),
      author: AppointmentAuthor.patient,
      title: 'Alt',
    );

    test('leere Warteschlange: Framework unverändert, kein Chip', () {
      final List<AppointmentEntry> r = _overlay(
        _fw(appointments: <Appointment>[physio, own]),
        const <OutboxEntry>[],
      );
      expect(r.map((AppointmentEntry e) => e.appointment.id), <String>[
        'p1',
        'o1',
      ]);
      expect(r.every((AppointmentEntry e) => !e.pending), isTrue);
    });

    test('leer: kein Termin, keine Einträge', () {
      expect(_overlay(_fw(), const <OutboxEntry>[]), isEmpty);
    });

    test('neuer eigener Termin: sofort sichtbar, sending bei attempts 0', () {
      final List<AppointmentEntry> r = _overlay(
        _fw(appointments: <Appointment>[physio]),
        <OutboxEntry>[_upsert('n1', title: 'Arzt', location: 'Praxis')],
      );
      expect(r.length, 2);
      final AppointmentEntry n = r.last;
      expect(n.appointment.id, 'n1');
      expect(n.appointment.author, AppointmentAuthor.patient);
      expect(n.appointment.isOwn, isTrue);
      expect(n.appointment.title, 'Arzt');
      expect(n.appointment.location, 'Praxis');
      expect(n.appointment.startsAt, DateTime.utc(2026, 11, 3, 9));
      expect(n.sync, AppointmentSync.sending);
      expect(n.pending, isTrue);
    });

    test('attempts > 0: waiting', () {
      final List<AppointmentEntry> r = _overlay(_fw(), <OutboxEntry>[
        _upsert('n1', attempts: 2),
      ]);
      expect(r.single.sync, AppointmentSync.waiting);
      expect(r.single.attempts, 2);
    });

    test('Ändern ersetzt den eigenen Termin, kein Duplikat', () {
      final List<AppointmentEntry> r = _overlay(
        _fw(appointments: <Appointment>[physio, own]),
        <OutboxEntry>[_upsert('o1', title: 'Neu')],
      );
      expect(r.length, 2);
      final AppointmentEntry e = r.firstWhere(
        (AppointmentEntry x) => x.appointment.id == 'o1',
      );
      expect(e.appointment.title, 'Neu');
      expect(e.pending, isTrue);
    });

    test('zweimal geändert: der spätere Eintrag gilt', () {
      final List<AppointmentEntry> r = _overlay(_fw(), <OutboxEntry>[
        _upsert('n1', entry: 'e1', title: 'Eins'),
        _upsert('n1', entry: 'e2', title: 'Zwei', attempts: 1),
      ]);
      expect(r.length, 1);
      expect(r.single.appointment.title, 'Zwei');
      expect(r.single.sync, AppointmentSync.waiting);
    });

    test('früherer Eintrag mit Versuchen, späterer frisch: waiting', () {
      final List<AppointmentEntry> r = _overlay(_fw(), <OutboxEntry>[
        _upsert('n1', entry: 'e1', title: 'Eins', attempts: 2),
        _upsert('n1', entry: 'e2', title: 'Zwei'),
      ]);
      expect(r.length, 1);
      expect(r.single.appointment.title, 'Zwei');
      expect(r.single.sync, AppointmentSync.waiting);
      expect(r.single.attempts, 2);
    });

    test('Löschen entfernt einen eigenen Termin ohne Chip', () {
      final List<AppointmentEntry> r = _overlay(
        _fw(appointments: <Appointment>[physio, own]),
        <OutboxEntry>[_delete('o1')],
      );
      expect(r.map((AppointmentEntry e) => e.appointment.id), <String>['p1']);
    });

    test('Anlegen, dann Löschen vor dem Senden: nichts bleibt übrig', () {
      final List<AppointmentEntry> r = _overlay(_fw(), <OutboxEntry>[
        _upsert('n1'),
        _delete('n1'),
      ]);
      expect(r, isEmpty);
    });

    test(
      'Löschen, dann erneut Anlegen derselben ID: Termin steht wieder da',
      () {
        final List<AppointmentEntry> r = _overlay(
          _fw(appointments: <Appointment>[own]),
          <OutboxEntry>[_delete('o1'), _upsert('o1', title: 'Wieder')],
        );
        expect(r.single.appointment.title, 'Wieder');
      },
    );

    test('Termine des Physios bleiben: Löschen und Ändern wirken nicht', () {
      final Appointment seed = _appt(
        's1',
        DateTime.utc(2026, 11, 7, 9),
        author: AppointmentAuthor.seed,
      );
      final List<AppointmentEntry> r = _overlay(
        _fw(appointments: <Appointment>[physio, seed]),
        <OutboxEntry>[
          _delete('p1'),
          _delete('s1', entry: 'd2'),
          _upsert('p1', title: 'Fremd', entry: 'e3'),
        ],
      );
      expect(r.length, 2);
      expect(r.every((AppointmentEntry e) => !e.pending), isTrue);
      expect(r.first.appointment.title, 'T');
      expect(r.first.appointment.author, AppointmentAuthor.physio);
    });

    test('Löschen einer unbekannten ID ist wirkungslos', () {
      final List<AppointmentEntry> r = _overlay(
        _fw(appointments: <Appointment>[physio]),
        <OutboxEntry>[_delete('gibt-es-nicht')],
      );
      expect(r.length, 1);
    });

    test('zurückgestellt und gehalten wirken nicht', () {
      final List<AppointmentEntry> r = _overlay(
        _fw(appointments: <Appointment>[own]),
        <OutboxEntry>[
          _upsert('n1', deferred: true),
          _upsert('n2', blockedBy: 'x', entry: 'e2'),
          _delete('o1').copyWith(deferred: true),
        ],
      );
      expect(r.map((AppointmentEntry e) => e.appointment.id), <String>['o1']);
    });

    test('Eintrag eines anderen Patienten (Neubindung) wirkt nicht', () {
      final List<AppointmentEntry> r = _overlay(_fw(), <OutboxEntry>[
        _upsert('n1', patient: 'anderer-patient'),
      ]);
      expect(r, isEmpty);
    });

    test('unlesbare Nutzlast und fremde Eintragsarten werden übergangen', () {
      final OutboxEntry broken = OutboxEntry(
        id: 'b',
        kind: OutboxKind.appointmentUpsert,
        payload: const <String, Object?>{'id': 'x', 'patient_id': kPatientId},
        createdAt: _t0,
      );
      final OutboxEntry badDate = OutboxEntry(
        id: 'c',
        kind: OutboxKind.appointmentUpsert,
        payload: <String, Object?>{
          'id': 'y',
          'patient_id': kPatientId,
          'title': 'T',
          'starts_at': 'kein Datum',
        },
        createdAt: _t0,
      );
      final OutboxEntry noId = OutboxEntry(
        id: 'd',
        kind: OutboxKind.appointmentDelete,
        payload: const <String, Object?>{},
        createdAt: _t0,
      );
      final OutboxEntry other = mannyLookSetEntry(
        entryId: 'm',
        now: _t0,
        look: 'brille',
      );
      final List<AppointmentEntry> r = _overlay(
        _fw(appointments: <Appointment>[own]),
        <OutboxEntry>[broken, badDate, noId, other],
      );
      expect(r.map((AppointmentEntry e) => e.appointment.id), <String>['o1']);
    });

    test('Duplikat: gleiche ID im Framework und in der Warteschlange', () {
      // Gesendet, Framework neu geladen, Eintrag noch nicht entfernt.
      final List<AppointmentEntry> r = _overlay(
        _fw(appointments: <Appointment>[own]),
        <OutboxEntry>[_upsert('o1', title: 'Alt')],
      );
      expect(r.length, 1);
    });

    test('Ort und Behandler aus der Nutzlast; Ort fehlt = null', () {
      final List<AppointmentEntry> r = _overlay(_fw(), <OutboxEntry>[
        _upsert('n1'),
      ]);
      expect(r.single.appointment.location, isNull);
      expect(r.single.appointment.treaterId, isNull);
    });
  });

  group('groupAppointments', () {
    AppointmentEntry e(String id, DateTime at) =>
        AppointmentEntry(appointment: _appt(id, at));
    final DateTime now = DateTime.utc(2026, 11, 1, 12);

    test('kommende aufsteigend, vergangene absteigend', () {
      final AppointmentGroups g = groupAppointments(<AppointmentEntry>[
        e('b', DateTime.utc(2026, 11, 9)),
        e('p1', DateTime.utc(2026, 10, 1)),
        e('a', DateTime.utc(2026, 11, 2)),
        e('p2', DateTime.utc(2026, 10, 20)),
      ], now);
      expect(g.upcoming.map((AppointmentEntry x) => x.appointment.id), <String>[
        'a',
        'b',
      ]);
      expect(g.past.map((AppointmentEntry x) => x.appointment.id), <String>[
        'p2',
        'p1',
      ]);
    });

    test('Beginn genau jetzt ist kommend; leer', () {
      final AppointmentGroups g = groupAppointments(<AppointmentEntry>[
        e('x', now),
      ], now);
      expect(g.upcoming.length, 1);
      expect(g.past, isEmpty);
      expect(
        groupAppointments(const <AppointmentEntry>[], now).isEmpty,
        isTrue,
      );
    });

    test('gleicher Beginn: Reihenfolge bleibt', () {
      final DateTime at = DateTime.utc(2026, 11, 9);
      final AppointmentGroups g = groupAppointments(<AppointmentEntry>[
        e('1', at),
        e('2', at),
        e('3', at),
      ], now);
      expect(g.upcoming.map((AppointmentEntry x) => x.appointment.id), <String>[
        '1',
        '2',
        '3',
      ]);
    });
  });

  group('Kategorie, Herkunft, Zeitangabe', () {
    test('Kategorie nach Autor (R1), seed wie physio (A4)', () {
      expect(appointmentCategoryLabel(_appt('a', _t0)), 'Physio');
      expect(
        appointmentCategoryLabel(
          _appt('a', _t0, author: AppointmentAuthor.seed),
        ),
        'Physio',
      );
      expect(
        appointmentCategoryLabel(
          _appt('a', _t0, author: AppointmentAuthor.patient),
        ),
        'Termin',
      );
      expect(
        appointmentOriginLabel(_appt('a', _t0)),
        S.recordReadOnlyFromPhysio,
      );
      expect(
        appointmentOriginLabel(_appt('a', _t0, author: AppointmentAuthor.seed)),
        S.recordReadOnlyFromPhysio,
      );
      expect(
        appointmentOriginLabel(
          _appt('a', _t0, author: AppointmentAuthor.patient),
        ),
        'Von dir',
      );
    });

    test('Zeitangabe in Ortszeit: „Mi, 14. Okt., 14:30“', () {
      final DateTime local = DateTime(2026, 10, 14, 14, 30);
      expect(formatAppointmentWhen(local.toUtc()), 'Mi, 14. Okt., 14:30');
      expect(formatAppointmentDate(local.toUtc()), 'Mi, 14. Okt.');
      expect(
        formatAppointmentTime(DateTime(2026, 10, 14, 9, 5).toUtc()),
        '09:05',
      );
    });
  });

  group('AppointmentDraft', () {
    test('leer: nicht speicherbar, alle Pflichtfelder fehlen', () {
      const AppointmentDraft d = AppointmentDraft.empty();
      expect(d.canSave, isFalse);
      expect(d.missing, <AppointmentDraftField>[
        AppointmentDraftField.title,
        AppointmentDraftField.date,
        AppointmentDraftField.time,
      ]);
      expect(d.startsAtUtc, isNull);
      expect(d.locationOrNull, isNull);
    });

    test('Titel nur aus Leerraum zählt als leer', () {
      const AppointmentDraft d = AppointmentDraft(
        title: '  \t ',
        date: LocalDay(2026, 11, 3),
        time: DraftTime(9, 0),
      );
      expect(d.canSave, isFalse);
      expect(d.missing, <AppointmentDraftField>[AppointmentDraftField.title]);
    });

    test('gültig: getrimmt, Ort leer = null', () {
      const AppointmentDraft d = AppointmentDraft(
        title: '  Kontrolle ',
        date: LocalDay(2026, 11, 3),
        time: DraftTime(9, 5),
        location: '   ',
      );
      expect(d.canSave, isTrue);
      expect(d.titleTrimmed, 'Kontrolle');
      expect(d.locationOrNull, isNull);
      expect(d.copyWith(location: ' Praxis ').locationOrNull, 'Praxis');
    });

    test('startsAtUtc ist der UTC-Zeitpunkt der Ortszeit', () {
      const AppointmentDraft d = AppointmentDraft(
        title: 'x',
        date: LocalDay(2026, 7, 15),
        time: DraftTime(14, 30),
      );
      final DateTime utc = d.startsAtUtc!;
      expect(utc.isUtc, isTrue);
      expect(utc, DateTime(2026, 7, 15, 14, 30).toUtc());
      final DateTime back = utc.toLocal();
      expect(
        <int>[back.year, back.month, back.day, back.hour, back.minute],
        <int>[2026, 7, 15, 14, 30],
      );
    });

    test('Sommerzeit-Grenzen: Ortszeit bleibt, Offset folgt der Plattform', () {
      // Unabhängig von der Zeitzone des Testlaufs: Winter- und Sommertermin
      // behalten ihre Ortszeit (Offset darf je Zone verschieden sein).
      for (final DateTime local in <DateTime>[
        DateTime(2026, 3, 29, 1, 30),
        DateTime(2026, 3, 29, 3, 30),
        DateTime(2026, 10, 25, 1, 30),
        DateTime(2026, 10, 25, 3, 30),
        DateTime(2026, 1, 10, 12),
        DateTime(2026, 7, 10, 12),
      ]) {
        final AppointmentDraft d = AppointmentDraft(
          title: 'x',
          date: LocalDay.from(local),
          time: DraftTime(local.hour, local.minute),
        );
        expect(d.startsAtUtc, local.toUtc());
        final DateTime back = d.startsAtUtc!.toLocal();
        expect(back.hour, local.hour);
        expect(back.minute, local.minute);
      }
    });

    test('fromAppointment: Ortszeit, Ort; Rundreise ohne Änderung', () {
      final Appointment a = _appt(
        'o',
        DateTime(2026, 10, 14, 14, 30).toUtc(),
        author: AppointmentAuthor.patient,
        title: 'Arzt',
        location: 'Praxis',
      );
      final AppointmentDraft d = AppointmentDraft.fromAppointment(a);
      expect(d.title, 'Arzt');
      expect(d.date, const LocalDay(2026, 10, 14));
      expect(d.time, const DraftTime(14, 30));
      expect(d.location, 'Praxis');
      expect(d.canSave, isTrue);
      expect(d.startsAtUtc, a.startsAt);
      expect(d.sameContentAs(AppointmentDraft.fromAppointment(a)), isTrue);
      expect(d.copyWith(title: 'Arzt ').sameContentAs(d), isTrue);
      expect(d.copyWith(title: 'Anders').sameContentAs(d), isFalse);
      expect(
        d.copyWith(time: const DraftTime(14, 31)).sameContentAs(d),
        isFalse,
      );
    });

    test('Termin ohne Ort: Entwurf mit leerem Ort', () {
      final AppointmentDraft d = AppointmentDraft.fromAppointment(
        _appt('o', _t0, author: AppointmentAuthor.patient),
      );
      expect(d.location, '');
      expect(d.locationOrNull, isNull);
    });

    test('DraftTime: Gleichheit und Text', () {
      expect(const DraftTime(9, 5), const DraftTime(9, 5));
      expect(const DraftTime(9, 5).hashCode, const DraftTime(9, 5).hashCode);
      expect(const DraftTime(9, 5).toString(), '09:05');
    });
  });

  group('Datumsformate der Akte', () {
    test('Monatskurzform mit Jahr, geschützte Leerzeichen', () {
      expect(
        formatDateShortYear(const LocalDay(2026, 9, 20)),
        '20.\u00A0Sept.\u00A02026',
      );
      expect(
        formatDateShortYear(const LocalDay(2026, 3, 3)),
        '3.\u00A0März\u00A02026',
      );
      expect(
        S.recordPlanUpdated(formatDateShortYear(const LocalDay(2026, 9, 3))),
        'Zuletzt von deinem Physio geändert: 3.\u00A0Sept.\u00A02026',
      );
    });

    test('Termine: das Jahr nur, wenn es nicht das laufende ist', () {
      final DateTime a = DateTime(2026, 10, 14, 14, 30).toUtc();
      final DateTime b = DateTime(2027, 1, 5, 9).toUtc();
      expect(formatAppointmentDate(a, currentYear: 2026), 'Mi, 14. Okt.');
      expect(formatAppointmentDate(b, currentYear: 2026), 'Di, 5. Jan. 2027');
      expect(
        formatAppointmentWhen(b, currentYear: 2026),
        'Di, 5. Jan. 2027, 09:00',
      );
      // Ohne Angabe wie bisher.
      expect(formatAppointmentDate(b), 'Di, 5. Jan.');
    });
  });

  group('treaterInitial (Titel überspringen)', () {
    test('Dr., Prof., Dr. med., Prof. Dr.', () {
      expect(treaterInitial('Dr. Muster'), 'M');
      expect(treaterInitial('Dr. Lang'), 'L');
      expect(treaterInitial('Prof. Dr. med. Weiß'), 'W');
      expect(treaterInitial('Dr.med. Anna Rot'), 'A');
      expect(treaterInitial('Dipl.-Ing. Bauer'), 'B');
      expect(treaterInitial('  prof Klein'), 'K');
      expect(treaterInitial('Dr. rer. nat. Fuchs'), 'F');
    });

    test('ohne Titel, nur Titel, leer', () {
      expect(treaterInitial('Muster'), 'M');
      expect(treaterInitial('änne Koch'), 'Ä');
      expect(treaterInitial('Dr.'), 'D');
      expect(treaterInitial('   '), '');
      expect(treaterInitial(''), '');
      // „Drees“ ist ein Name, kein Titel.
      expect(treaterInitial('Drees'), 'D');
      // Mehrdeutige Kürzel ohne Punkt sind Vornamen und bleiben stehen.
      expect(treaterInitial('Phil Becker'), 'P');
      expect(treaterInitial('Nat Schulz'), 'N');
      expect(treaterInitial('Mag Lang'), 'M');
      expect(treaterInitial('Med Yilmaz'), 'M');
      // Mit Punkt sind sie Titel.
      expect(treaterInitial('Dr. phil. Becker'), 'B');
      expect(treaterInitial('Mag. Lang'), 'L');
    });
  });

  group('Doppelstunde (Ende der Sommerzeit)', () {
    // 2026-10-25: in Europe/Berlin liegen 00:30Z und 01:30Z beide auf 02:30
    // Ortszeit (CEST und CET). Aus der Ortszeit allein ließe sich der
    // gespeicherte Zeitpunkt nicht zurückrechnen. Die Erwartung steht gegen
    // feste UTC-Werte und gilt in jeder Zeitzone; unter `TZ=Europe/Berlin`
    // trennt sie erst wirklich (ohne die Erhaltung wäre ein Wert falsch).
    for (final DateTime at in <DateTime>[
      DateTime.utc(2026, 10, 25, 0, 30),
      DateTime.utc(2026, 10, 25, 1, 30),
    ]) {
      test('ändern ohne Datum/Uhrzeit zu berühren erhält $at', () {
        final Appointment a = _appt(
          'x',
          at,
          author: AppointmentAuthor.patient,
          title: 'Arzt',
        );
        final AppointmentDraft d = AppointmentDraft.fromAppointment(a);
        expect(d.startsAtUtc, at);
        // Titel oder Ort ändern berührt den Zeitpunkt nicht.
        expect(d.copyWith(title: 'Anderer').startsAtUtc, at);
        expect(d.copyWith(location: 'Praxis').startsAtUtc, at);
        expect(d.sameContentAs(AppointmentDraft.fromAppointment(a)), isTrue);
      });
    }

    test('nur das Datum oder nur die Uhrzeit geändert: neu gerechnet, der '
        'andere Teil bleibt', () {
      final Appointment a = _appt(
        'x',
        DateTime.utc(2026, 10, 25, 1, 30),
        author: AppointmentAuthor.patient,
      );
      final AppointmentDraft d = AppointmentDraft.fromAppointment(a);
      final DateTime l = a.startsAt.toLocal();
      // Nur das Datum: gleiche Uhrzeit am Folgetag (Ortszeit).
      final AppointmentDraft dateOnly = d.copyWith(
        date: LocalDay.from(l).addDays(1),
      );
      expect(dateOnly.time, d.time);
      expect(
        dateOnly.startsAtUtc,
        DateTime(l.year, l.month, l.day + 1, l.hour, l.minute).toUtc(),
      );
      // Nur die Uhrzeit: gleicher Tag, neue Uhrzeit.
      final AppointmentDraft timeOnly = d.copyWith(
        time: const DraftTime(8, 15),
      );
      expect(timeOnly.date, d.date);
      expect(
        timeOnly.startsAtUtc,
        DateTime(l.year, l.month, l.day, 8, 15).toUtc(),
      );
      // Beides zurückgesetzt: wieder der gespeicherte Zeitpunkt.
      expect(dateOnly.copyWith(date: d.date).startsAtUtc, a.startsAt);
    });

    test('Datum oder Uhrzeit ändern rechnet aus der Ortszeit neu', () {
      final Appointment a = _appt(
        'x',
        DateTime.utc(2026, 10, 25, 1, 30),
        author: AppointmentAuthor.patient,
      );
      final AppointmentDraft d = AppointmentDraft.fromAppointment(a);
      final DateTime local = a.startsAt.toLocal();
      final AppointmentDraft moved = d.copyWith(
        time: DraftTime((local.hour + 1) % 24, local.minute),
      );
      expect(
        moved.startsAtUtc,
        DateTime(
          local.year,
          local.month,
          local.day,
          (local.hour + 1) % 24,
          local.minute,
        ).toUtc(),
      );
      // Zurück auf den Ausgangswert: wieder der gespeicherte Zeitpunkt.
      expect(
        moved.copyWith(time: DraftTime(local.hour, local.minute)).startsAtUtc,
        a.startsAt,
      );
    });
  });

  group('Behandler und Krankengeschichte', () {
    test(
      'Kontaktzeilen: nur gefüllte Felder, getrimmt, in fester Reihenfolge',
      () {
        expect(
          treaterContactLines(
            const Treater(
              id: 't',
              role: 'Hausarzt',
              name: 'X',
              phone: ' 0123 ',
              email: '',
              address: 'Weg 1',
              note: null,
            ),
          ),
          <String>['0123', 'Weg 1'],
        );
        expect(
          treaterContactLines(const Treater(id: 't', role: 'r', name: 'n')),
          isEmpty,
        );
      },
    );

    test('Arten-Wörter (R4): drei bekannte, sonst unverändert', () {
      expect(historyKindLabel('op'), 'OP');
      expect(historyKindLabel('befund'), 'Befund');
      expect(historyKindLabel('unfall'), 'Unfall');
      expect(historyKindLabel('OP'), 'OP');
      expect(historyKindLabel('Röntgen'), 'Röntgen');
      expect(historyKindLabel(''), '');
    });

    test('absteigend nach Datum, ohne Datum zuletzt, stabil', () {
      HistoryEntry h(String id, LocalDay? d) =>
          HistoryEntry(id: id, kind: 'befund', title: id, occurredOn: d);
      final List<HistoryEntry> r = sortedHistory(<HistoryEntry>[
        h('n1', null),
        h('alt', const LocalDay(2025, 1, 1)),
        h('neu', const LocalDay(2026, 9, 8)),
        h('n2', null),
        h('gleich1', const LocalDay(2026, 1, 1)),
        h('gleich2', const LocalDay(2026, 1, 1)),
      ]);
      expect(r.map((HistoryEntry x) => x.id), <String>[
        'neu',
        'gleich1',
        'gleich2',
        'alt',
        'n1',
        'n2',
      ]);
      expect(sortedHistory(const <HistoryEntry>[]), isEmpty);
    });
  });
}
