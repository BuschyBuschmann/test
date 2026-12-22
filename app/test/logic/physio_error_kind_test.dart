import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/physio_error_kind.dart';
import 'package:flutter_test/flutter_test.dart';

BackendFailure f(
  FailureKind kind, {
  String message = '',
  String? sqlState,
  int? http,
}) => BackendFailure(
  kind,
  message: message,
  sqlState: sqlState,
  httpStatus: http,
);

void main() {
  test('Netz', () {
    expect(
      physioErrorKindOf(f(FailureKind.unreachable)),
      PhysioErrorKind.offline,
    );
    expect(physioErrorKindOf(f(FailureKind.timeout)), PhysioErrorKind.timeout);
    expect(
      physioErrorKindOf(f(FailureKind.server, http: 503)),
      PhysioErrorKind.server,
    );
    expect(physioErrorKindOf(f(FailureKind.server)), PhysioErrorKind.server);
  });

  test('Anmeldung: Ablehnung = falsche Daten, 429 = zu viele Versuche', () {
    expect(
      physioErrorKindOf(
        f(
          FailureKind.rejected,
          http: 400,
          message: 'Invalid login credentials',
        ),
        operation: PhysioOperation.signIn,
      ),
      PhysioErrorKind.invalidCredentials,
    );
    expect(
      physioErrorKindOf(
        f(FailureKind.server, http: 429),
        operation: PhysioOperation.signIn,
      ),
      PhysioErrorKind.rateLimited,
    );
    expect(
      physioErrorKindOf(
        f(FailureKind.unreachable),
        operation: PhysioOperation.signIn,
      ),
      PhysioErrorKind.offline,
    );
  });

  test('401 außerhalb der Anmeldung: Sitzung abgelaufen', () {
    expect(
      physioErrorKindOf(f(FailureKind.auth, http: 401)),
      PhysioErrorKind.sessionExpired,
    );
  });

  test('Meldungen der Funktionen', () {
    final Map<String, PhysioErrorKind> cases = <String, PhysioErrorKind>{
      'conflict': PhysioErrorKind.conflict,
      'plan_closed': PhysioErrorKind.planClosed,
      'foreign_id': PhysioErrorKind.foreignId,
      'foreign_template': PhysioErrorKind.foreignId,
      'invalid_payload': PhysioErrorKind.invalidPayload,
      'first_name_required': PhysioErrorKind.invalidPayload,
      'current_phase_required': PhysioErrorKind.currentPhaseRequired,
      'invalid_release': PhysioErrorKind.invalidRelease,
      'invalid_easier_variant': PhysioErrorKind.invalidEasierVariant,
      'idempotency_mismatch': PhysioErrorKind.idempotencyMismatch,
      'patient_not_invitable': PhysioErrorKind.patientNotInvitable,
      'invalid_local_day': PhysioErrorKind.invalidLocalDay,
      'invalid_text': PhysioErrorKind.invalidText,
      'text_too_long': PhysioErrorKind.textTooLong,
      'invalid_value': PhysioErrorKind.invalidValue,
    };
    for (final MapEntry<String, PhysioErrorKind> e in cases.entries) {
      expect(
        physioErrorKindOf(
          f(FailureKind.rejected, message: e.key, sqlState: 'P0001'),
        ),
        e.value,
        reason: e.key,
      );
    }
  });

  test('Recht fehlt', () {
    expect(
      physioErrorKindOf(
        f(FailureKind.rejected, sqlState: '42501', message: 'not_allowed'),
      ),
      PhysioErrorKind.notAllowed,
    );
  });

  test('Unbekanntes und keine Nutzdaten', () {
    expect(
      physioErrorKindOf(f(FailureKind.rejected, message: 'Anna Berg')),
      PhysioErrorKind.unknown,
    );
    expect(
      PhysioErrorKind.values.map((PhysioErrorKind k) => k.name).join(),
      isNot(contains('Anna')),
    );
  });
}
