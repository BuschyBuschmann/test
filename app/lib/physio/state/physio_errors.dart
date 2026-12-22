// Fehlerklasse aus einer beliebigen Ausnahme des Physio-Backends (Plan F2-7).
// Nie Nutzdaten: nur der Schlüssel [PhysioErrorKind] wird weitergegeben.
import '../../backend/physio_backend.dart' show NotPhysioException;
import '../../logic/backend_failure.dart';
import '../../logic/json_support.dart' show UnreadableDataException;
import '../../logic/physio_error_kind.dart';

PhysioErrorKind physioErrorOf(
  Object error, {
  PhysioOperation operation = PhysioOperation.other,
}) {
  if (error is BackendFailure) {
    return physioErrorKindOf(error, operation: operation);
  }
  if (error is NotPhysioException) return PhysioErrorKind.notPhysio;
  if (error is UnreadableDataException) return PhysioErrorKind.unknown;
  return PhysioErrorKind.unknown;
}

/// Ist das Ergebnis eines schreibenden Aufrufs unklar (Antwort verloren)?
bool resultUnclear(PhysioErrorKind kind) =>
    kind == PhysioErrorKind.timeout || kind == PhysioErrorKind.server;
