// Zeilen und RPC-Antworten des Physio-Bereichs (Plan F2-7, 2 unten). Die Form
// der `RETURNS TABLE`-Antworten ist gegen echtes PostgREST ungeprüft (X2-L6);
// angenommen sind eine Liste mit einer Zeile oder die Zeile selbst.
import 'package:curaone/backend/physio_backend.dart';
import 'package:curaone/backend/physio_row_mapping.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/json_support.dart';
import 'package:curaone/logic/physio_error_kind.dart';
import 'package:curaone/physio/state/physio_errors.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final Matcher unreadable = throwsA(isA<UnreadableDataException>());

  test('Spaltenlisten: einzeln, kein *, Sicht vollständig', () {
    for (final String cols in <String>[
      kPatientListColumns,
      kPhysioColumns,
      kPracticeColumns,
      kPatientNameColumns,
      kExerciseOptionColumns,
      kTemplateColumns,
      kPhysioAppointmentColumns,
    ]) {
      expect(cols.contains('*'), isFalse);
      expect(cols.contains(' '), isFalse);
    }
    expect(kPatientNameColumns.split(','), isNot(contains('auth_user_id')));
    expect(kPatientListColumns.split(','), hasLength(18));
  });

  test('RETURNS TABLE: Liste mit einer Zeile oder die Zeile', () {
    final Map<String, Object?> row = <String, Object?>{
      'patient_id': 'p1',
      'code': 'K7M2Q9XH4T',
      'expires_at': '2027-01-04T10:00:00+00:00',
    };
    for (final Object answer in <Object>[
      <Object?>[row],
      row,
    ]) {
      final NewPatientResult r = newPatientFromRpc(answer);
      expect(r.patientId, 'p1');
      expect(r.invitation.code, 'K7M2Q9XH4T');
      expect(r.invitation.expiresAt, DateTime.utc(2027, 1, 4, 10));
    }
    expect(
      invitationFromRpc(<Object?>[row], 'regenerate_invitation').code,
      'K7M2Q9XH4T',
    );
    expect(() => newPatientFromRpc(<Object?>[]), unreadable);
    expect(() => newPatientFromRpc(<Object?>[row, row]), unreadable);
    expect(() => newPatientFromRpc(null), unreadable);
    expect(
      () => newPatientFromRpc(<String, Object?>{'patient_id': 'p1'}),
      unreadable,
    );
  });

  test('RETURNS integer: Zahl, Liste oder Zeile mit dem Funktionsnamen', () {
    expect(intFromRpc(3, 'save_plan'), 3);
    expect(intFromRpc(3.0, 'save_plan'), 3);
    expect(intFromRpc(<Object?>[4], 'save_plan'), 4);
    expect(intFromRpc(<String, Object?>{'save_plan': 5}, 'save_plan'), 5);
    expect(() => intFromRpc('3', 'save_plan'), unreadable);
    expect(() => intFromRpc(3.5, 'save_plan'), unreadable);
    expect(() => intFromRpc(null, 'save_plan'), unreadable);
  });

  test('Profil, Übung, Vorlage, Termin', () {
    final PhysioProfile p = physioProfileFromRows(
      <String, Object?>{
        'id': 'u1',
        'practice_id': 'pr',
        'display_name': 'Anna Meyer',
      },
      <String, Object?>{'id': 'pr', 'name': 'Physio am Markt'},
      email: 'anna@praxis.test',
    );
    expect(p.practiceName, 'Physio am Markt');
    expect(
      p.toString().contains('Anna'),
      isFalse,
      reason: 'keine Namen in Logs',
    );
    expect(p.toString().contains('anna@'), isFalse);

    final ExerciseOption e = exerciseOptionFromRow(<String, Object?>{
      'id': 'ex',
      'name': 'Brücke',
      'practice_id': null,
      'is_example': true,
      'materials': <Object?>['Matte'],
      'locations': <Object?>['home', 'mond'],
      'default_sets': 3,
      'default_reps': null,
      'default_duration_sec': 30,
      'default_weight_kg': 2.5,
      'pause_sec': 45,
    });
    expect(e.isCatalog, isTrue);
    expect(e.locations, <String>['home']);
    expect(e.defaults.sets, 3);
    expect(e.defaults.durationSec, 30);
    expect(e.defaults.weightKg, 2.5);

    expect(
      () => templateFromRow(<String, Object?>{
        'id': 't',
        'name': 'x',
        'payload': <String, Object?>{},
      }),
      unreadable,
    );

    final PhysioAppointment a = physioAppointmentFromRow(<String, Object?>{
      'id': 'a',
      'treater_id': null,
      'starts_at': '2026-12-20T09:00:00+00:00',
      'title': 'Kontrolle',
      'location': null,
      'created_by_role': 'physio',
      'created_by': 'u1',
    });
    expect(a.author, AppointmentAuthor.physio);
    expect(a.isEditableBy('u1'), isTrue);
    expect(a.isEditableBy('u2'), isFalse);
    expect(
      () => physioAppointmentFromRow(<String, Object?>{
        'id': 'a',
        'starts_at': '2026-12-20T09:00:00+00:00',
        'title': 'x',
        'created_by_role': 'robot',
      }),
      unreadable,
    );
  });

  test('Fehlerklassen: Anmeldung, Ablauf, kein Physio, Unbekanntes', () {
    const BackendFailure rejected = BackendFailure(
      FailureKind.rejected,
      httpStatus: 400,
      message: 'invalid_credentials',
    );
    expect(
      physioErrorOf(rejected, operation: PhysioOperation.signIn),
      PhysioErrorKind.invalidCredentials,
    );
    expect(
      physioErrorOf(const BackendFailure(FailureKind.auth, httpStatus: 401)),
      PhysioErrorKind.sessionExpired,
    );
    expect(
      physioErrorOf(const NotPhysioException()),
      PhysioErrorKind.notPhysio,
    );
    expect(physioErrorOf(StateError('x')), PhysioErrorKind.unknown);
    expect(resultUnclear(PhysioErrorKind.timeout), isTrue);
    expect(resultUnclear(PhysioErrorKind.conflict), isFalse);
  });
}
