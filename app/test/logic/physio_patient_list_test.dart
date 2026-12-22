import 'package:curaone/l10n/strings_physio_de.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/json_support.dart';
import 'package:curaone/logic/physio_patient_list.dart';
import 'package:curaone/logic/physio_warnings.dart';
import 'package:flutter_test/flutter_test.dart';

const String me = 'physio-me';
const String other = 'physio-other';

PatientListRow row(
  String id,
  String first, {
  String? last,
  String? main = me,
  int warnings = 0,
  PatientStatus status = PatientStatus.active,
  DateTime? invitationExpiresAt,
  DateTime? lastAppointmentAt,
}) => PatientListRow(
  patientId: id,
  firstName: first,
  lastName: last,
  mainPhysioId: main,
  status: status,
  invitationExpiresAt: invitationExpiresAt,
  lastAppointmentAt: lastAppointmentAt,
  warnings: summarizeWarnings(
    warnings,
    warnings > 0 ? <String>['pain_high'] : <String>[],
  ),
);

void main() {
  group('fromViewRow', () {
    test('liest eine vollständige Zeile von v_patient_list', () {
      final PatientListRow r = PatientListRow.fromViewRow(<String, Object?>{
        'patient_id': 'p1',
        'practice_id': 'pr1',
        'first_name': 'Anna',
        'last_name': 'Berg',
        'status': 'active',
        'main_physio_id': me,
        'bound_at': '2026-12-01T10:00:00Z',
        'created_at': '2026-11-30T10:00:00Z',
        'injury_id': 'i1',
        'injury_label': 'Kreuzband',
        'injury_started_on': '2026-11-30',
        'phase_title': 'Aufbau',
        'phase_position': 1,
        'phase_count': 3,
        'last_appointment_at': '2026-12-15T09:00:00Z',
        'invitation_expires_at': null,
        'unseen_warning_count': 2,
        'unseen_warning_reasons': <String>['pain_rise', 'mood_low_streak'],
      });
      expect(r.displayName, 'Anna Berg');
      expect(r.status, PatientStatus.active);
      expect(r.injuryStartedOn, const LocalDay(2026, 11, 30));
      expect(r.phaseCount, 3);
      // `phase_position` ist 0-basiert (Migration 10, A2): Position 1 ist
      // Phase 2.
      expect(r.phasePosition, 1);
      expect(r.phaseNumber, 2);
      expect(r.warnings.count, 2);
      expect(r.warnings.reasons, <WarningReason>[
        WarningReason.painRise,
        WarningReason.moodLowStreak,
      ]);
      expect(r.isMine(me), isTrue);
    });

    test('Position 0 ist Phase 1, ohne Phase bleibt ohne Nummer', () {
      PatientListRow of(Object? position) =>
          PatientListRow.fromViewRow(<String, Object?>{
            'patient_id': 'p3',
            'first_name': 'Cem',
            'status': 'active',
            'phase_position': position,
          });
      expect(of(0).phaseNumber, 1);
      expect(
        SP.injuryWeekPhase('Kreuzband', 5, of(0).phaseNumber),
        'Kreuzband\u00A0· Woche\u00A05\u00A0· Phase\u00A01',
      );
      expect(
        SP.injuryPhase('Kreuzband', of(0).phaseNumber),
        contains('Phase 1'),
      );
      expect(of(null).phaseNumber, isNull);
    });

    test('Patient ohne aktive Verletzung und ohne Meldungen', () {
      final PatientListRow r = PatientListRow.fromViewRow(<String, Object?>{
        'patient_id': 'p2',
        'first_name': 'Ben',
        'last_name': '\u00A0',
        'status': 'invited',
        'unseen_warning_count': 0,
        'unseen_warning_reasons': <String>[],
      });
      expect(r.injuryLabel, isNull);
      expect(r.phaseTitle, isNull);
      expect(r.lastName, isNull);
      expect(r.displayName, 'Ben');
      expect(r.hasWarning, isFalse);
    });

    test('unbekannter Status ist unlesbar', () {
      expect(
        () => PatientListRow.fromViewRow(<String, Object?>{
          'patient_id': 'p',
          'first_name': 'A',
          'status': 'weg',
        }),
        throwsA(isA<UnreadableDataException>()),
      );
    });
  });

  group('Status und Einladung', () {
    final DateTime now = DateTime.utc(2026, 12, 21, 12);
    test('offene, abgelaufene und fehlende Einladung', () {
      PatientListRow inv(DateTime? exp) => row(
        'p',
        'A',
        status: PatientStatus.invited,
        invitationExpiresAt: exp,
      );
      expect(
        statusOf(inv(now.add(const Duration(hours: 1))), now),
        PatientListStatus.invitedOpen,
      );
      expect(statusOf(inv(now), now), PatientListStatus.invitedExpired);
      expect(
        statusOf(inv(now.subtract(const Duration(days: 1))), now),
        PatientListStatus.invitedExpired,
      );
      expect(statusOf(inv(null), now), PatientListStatus.invitedNoCode);
    });

    test('übrige Status', () {
      expect(statusOf(row('p', 'A'), now), PatientListStatus.active);
      expect(
        statusOf(row('p', 'A', status: PatientStatus.deleting), now),
        PatientListStatus.deleting,
      );
      expect(
        statusOf(row('p', 'A', status: PatientStatus.accessDeleted), now),
        PatientListStatus.accessDeleted,
      );
    });
  });

  group('letzter Termin', () {
    test('Kalendertage, nie negativ, ohne Termin null', () {
      final DateTime now = DateTime(2026, 12, 21, 8);
      expect(daysSinceLastAppointment(row('p', 'A'), now), isNull);
      expect(
        daysSinceLastAppointment(
          row('p', 'A', lastAppointmentAt: DateTime(2026, 12, 14, 23)),
          now,
        ),
        7,
      );
      expect(
        daysSinceLastAppointment(
          row('p', 'A', lastAppointmentAt: DateTime(2026, 12, 21, 7)),
          now,
        ),
        0,
      );
      expect(
        daysSinceLastAppointment(
          row('p', 'A', lastAppointmentAt: DateTime(2026, 12, 25)),
          now,
        ),
        0,
      );
    });
  });

  group('Reiter, Suche, Sortierung', () {
    final List<PatientListRow> rows = <PatientListRow>[
      row('1', 'Zoe', last: 'Ärztin'),
      row('2', 'Anna', last: 'Berg', warnings: 1),
      row('3', 'Ben', last: 'berg', main: other),
      row('4', 'Carla', last: 'Zander', main: other, warnings: 2),
      row('5', 'Dora', main: null),
      row('6', 'Emil', last: 'Straße'),
      row('7', 'Fritz', last: 'Strasse'),
    ];

    test('Reiter „Meine“ nur Hauptphysio, „Praxis“ alle', () {
      expect(
        rowsOfTab(
          rows,
          PatientListTab.mine,
          me,
        ).map((PatientListRow r) => r.patientId),
        <String>['1', '2', '6', '7'],
      );
      expect(rowsOfTab(rows, PatientListTab.practice, me).length, 7);
      final PatientListCounts c = countPatientRows(rows, me);
      expect(c.mine, 4);
      expect(c.practice, 7);
    });

    test('Warnzeichen zuerst, dann Nachname und Vorname deutsch', () {
      final List<String> ids = visiblePatientRows(
        rows,
        tab: PatientListTab.practice,
        myPhysioId: me,
      ).map((PatientListRow r) => r.patientId).toList();
      // Warnung: Berg (2), Zander (4); dann Ärztin (a), berg (3), Straße/Strasse
      // (ss, Gleichstand nach Vorname Emil < Fritz), Zander schon vorn;
      // ohne Nachnamen zuletzt (Dora).
      expect(ids, <String>['2', '4', '1', '3', '6', '7', '5']);
    });

    test('Groß-/Kleinschreibung beeinflusst die Ordnung nicht', () {
      final List<PatientListRow> two = <PatientListRow>[
        row('b', 'Bea', last: 'abel'),
        row('a', 'Ada', last: 'Abel'),
      ];
      expect(
        visiblePatientRows(
          two,
          tab: PatientListTab.practice,
          myPhysioId: me,
        ).map((PatientListRow r) => r.patientId).toList(),
        <String>['a', 'b'],
      );
    });

    test('Suche: Vor- und Nachname, ohne Groß-/Kleinschreibung, je Reiter', () {
      List<String> find(String q, PatientListTab tab) => visiblePatientRows(
        rows,
        tab: tab,
        myPhysioId: me,
        query: q,
      ).map((PatientListRow r) => r.patientId).toList();
      expect(find('BERG', PatientListTab.practice), <String>['2', '3']);
      expect(find('berg', PatientListTab.mine), <String>['2']);
      expect(find('anna berg', PatientListTab.practice), <String>['2']);
      expect(find('berg anna', PatientListTab.practice), <String>['2']);
      expect(find('  \u00A0 ', PatientListTab.mine).length, 4);
      expect(find('xyz', PatientListTab.practice), isEmpty);
    });
  });

  group('germanSortKey', () {
    test('Umlaute und ß', () {
      expect(germanSortKey('Ärztin'), 'arztin');
      expect(germanSortKey('Öl'), 'ol');
      expect(germanSortKey('Müller'), 'muller');
      expect(germanSortKey('Straße'), 'strasse');
    });
  });
}
