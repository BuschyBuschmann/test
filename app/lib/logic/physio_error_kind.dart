// Abbildung der Fehler im Physio-Bereich auf Schlüssel (Plan F2-7). Die Texte
// stehen später in `strings_physio_de.dart`; hier nie Nutzdaten (Namen,
// Verletzungen, Plan-, Akte- oder Warnungsdaten, Passwörter) und keine
// Meldungstexte des Servers im Ergebnis. Eingabe ist [BackendFailure] (die
// Abbildung der Paket-Exceptions macht `lib/backend/supabase_errors.dart`).
// Reine Dart-Logik.
import 'backend_failure.dart';

enum PhysioErrorKind {
  /// Keine Verbindung: sicher nichts passiert.
  offline,

  /// Zeitüberschreitung nach dem Senden: Ergebnis unklar.
  timeout,
  invalidCredentials,
  rateLimited,
  sessionExpired,
  notPhysio,

  /// Recht fehlt (`42501`, `not_allowed`, fremde ID).
  notAllowed,
  conflict,
  planClosed,
  foreignId,
  invalidPayload,
  currentPhaseRequired,
  invalidRelease,
  invalidEasierVariant,
  idempotencyMismatch,
  patientNotInvitable,
  invalidLocalDay,

  /// Text nur aus Leerraum (`invalid_text`, F2-8: Server prüft mit
  /// `is_blank_text`).
  invalidText,

  /// Text über der Höchstlänge (`text_too_long`).
  textTooLong,

  /// Eingabewert fehlt oder ist `NULL` (`invalid_value`).
  invalidValue,

  /// Plan ohne Phase (`no_phase`, `assign_exercise`, Migration 12).
  noPhase,

  /// Mehr Bilder als erlaubt (`image_limit`, Migration 12).
  imageLimit,

  /// Mehr Materialeinträge als erlaubt (`too_many_materials`).
  tooManyMaterials,

  /// Wird noch gebraucht (Fremdschlüssel, `23503`): z. B. Übung in Plänen.
  inUse,

  /// Datei zu groß für den Speicher (Storage, 413).
  fileTooLarge,

  /// Dateityp nicht erlaubt (Storage, 415 bzw. `invalid_mime_type`).
  fileTypeNotAllowed,

  /// 5xx oder vorübergehend nicht erreichbar.
  server,
  unknown,
}

/// Wo der Fehler auftrat: bei der Anmeldung bedeutet eine Ablehnung „falsche
/// Daten“, sonst „Sitzung abgelaufen“.
enum PhysioOperation { signIn, other }

/// Wahr, wenn [failure] einen Wert aus [codes] als Meldungscode nennt.
bool _says(BackendFailure f, String code) => f.hasMessage(code);

PhysioErrorKind physioErrorKindOf(
  BackendFailure failure, {
  PhysioOperation operation = PhysioOperation.other,
}) {
  if (failure.kind == FailureKind.unreachable) return PhysioErrorKind.offline;
  if (failure.httpStatus == 429 ||
      _says(failure, 'over_request_rate_limit') ||
      _says(failure, 'over_email_send_rate_limit')) {
    return PhysioErrorKind.rateLimited;
  }
  if (operation == PhysioOperation.signIn) {
    if (failure.kind == FailureKind.rejected ||
        failure.kind == FailureKind.auth) {
      return PhysioErrorKind.invalidCredentials;
    }
  } else if (failure.kind == FailureKind.auth) {
    return PhysioErrorKind.sessionExpired;
  }
  if (_says(failure, 'conflict')) return PhysioErrorKind.conflict;
  if (_says(failure, 'plan_closed')) return PhysioErrorKind.planClosed;
  if (_says(failure, 'foreign_id') ||
      _says(failure, 'foreign_template') ||
      _says(failure, 'foreign_plan')) {
    return PhysioErrorKind.foreignId;
  }
  if (_says(failure, 'current_phase_required')) {
    return PhysioErrorKind.currentPhaseRequired;
  }
  if (_says(failure, 'invalid_release')) return PhysioErrorKind.invalidRelease;
  if (_says(failure, 'invalid_easier_variant')) {
    return PhysioErrorKind.invalidEasierVariant;
  }
  if (_says(failure, 'idempotency_mismatch')) {
    return PhysioErrorKind.idempotencyMismatch;
  }
  if (_says(failure, 'patient_not_invitable')) {
    return PhysioErrorKind.patientNotInvitable;
  }
  if (_says(failure, 'invalid_local_day') ||
      _says(failure, 'local_day_mismatch')) {
    return PhysioErrorKind.invalidLocalDay;
  }
  if (_says(failure, 'no_phase')) return PhysioErrorKind.noPhase;
  if (_says(failure, 'image_limit')) return PhysioErrorKind.imageLimit;
  if (_says(failure, 'too_many_materials')) {
    return PhysioErrorKind.tooManyMaterials;
  }
  if (_says(failure, 'storage_too_large') || failure.httpStatus == 413) {
    return PhysioErrorKind.fileTooLarge;
  }
  if (_says(failure, 'storage_type') || failure.httpStatus == 415) {
    return PhysioErrorKind.fileTypeNotAllowed;
  }
  if (failure.sqlState == '23503') return PhysioErrorKind.inUse;
  if (_says(failure, 'invalid_text')) return PhysioErrorKind.invalidText;
  if (_says(failure, 'text_too_long')) return PhysioErrorKind.textTooLong;
  if (_says(failure, 'invalid_value')) return PhysioErrorKind.invalidValue;
  if (_says(failure, 'invalid_payload') ||
      _says(failure, 'first_name_required') ||
      _says(failure, 'injury_or_template_required') ||
      _says(failure, 'id_required')) {
    return PhysioErrorKind.invalidPayload;
  }
  if (failure.sqlState == '42501' || _says(failure, 'not_allowed')) {
    return PhysioErrorKind.notAllowed;
  }
  if (failure.kind == FailureKind.timeout) return PhysioErrorKind.timeout;
  if (failure.kind == FailureKind.server) return PhysioErrorKind.server;
  return PhysioErrorKind.unknown;
}
