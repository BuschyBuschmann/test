// Abbildung der Paket-Exceptions (`supabase_flutter`) auf [BackendFailure]
// (Plan 8.11). Die Pakete liefern bei Datenbankfehlern keinen HTTP-Status,
// sondern `PostgrestException.code`: den SQLSTATE (5 Zeichen), einen
// `PGRSTnnn`-Code oder, ohne Code im Antwortkörper, den Statuscode als Text.
import 'dart:async';
import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../logic/backend_failure.dart';
import '../logic/json_support.dart' show UnreadableDataException;

final RegExp _sqlState = RegExp(r'^[0-9A-Z]{5}$');
final RegExp _httpStatus = RegExp(r'^[1-5][0-9]{2}$');

String? _sqlStateOf(String code) =>
    _sqlState.hasMatch(code) && !code.startsWith('PGRST') ? code : null;

/// HTTP-Status, die eine fachliche Ablehnung bedeuten (Anfrage falsch, Recht
/// fehlt, Ziel fehlt, Konflikt, ungültiger Inhalt). Nur diese werden
/// verworfen (F2-3K, Review F2-3R MAJOR).
const Set<int> kRejectedHttpStatuses = <int>{
  400,
  403,
  404,
  405,
  406,
  409,
  410,
  411,
  413,
  414,
  415,
  416,
  422,
};

/// Fehlerklasse nach HTTP-Status ohne SQLSTATE: 401 erneuern; bekannte
/// Ablehnungen ([kRejectedHttpStatuses]) dauerhaft; 408 Zeitüberschreitung;
/// alles Übrige (429, 425, 5xx, unbekannte 4xx) vorübergehend.
FailureKind _kindOfHttp(int http) {
  if (http == 401) return FailureKind.auth;
  if (http == 408) return FailureKind.timeout;
  if (kRejectedHttpStatuses.contains(http)) return FailureKind.rejected;
  return FailureKind.server;
}

/// Fehlerklasse nach SQLSTATE bzw. `PGRST`-Code; unbekannte Codes gelten als
/// vorübergehend ([FailureKind.server]), damit nie Daten verworfen werden, nur
/// weil ein Code unbekannt ist. Verworfen wird nur, was als Ablehnung bekannt
/// ist.
FailureKind _kindOfCode(String code, int? http) {
  if (code == 'PGRST301' || code == 'PGRST302' || code == 'PGRST303') {
    return FailureKind.auth; // JWT fehlt/abgelaufen/ungültig
  }
  if (http != null) return _kindOfHttp(http);
  if (code.startsWith('PGRST')) {
    // PGRST000–003: Verbindung zur Datenbank; übrige: fehlerhafte Anfrage.
    return code.startsWith('PGRST00')
        ? FailureKind.server
        : FailureKind.rejected;
  }
  final String? state = _sqlStateOf(code);
  if (state == null) return FailureKind.server;
  final String cls = state.substring(0, 2);
  switch (cls) {
    case '22': // Datenfehler (u. a. 22023 invalid_parameter_value)
    case '23': // Integrität (23505 doppelt, 23503 Fremdschlüssel)
    case '42': // Rechte/Syntax (42501)
    case 'P0': // eigene Meldungen (`RAISE EXCEPTION`)
    case '55': // Objekt nicht im erwarteten Zustand (z. B. fehlender Pepper)
      return FailureKind.rejected;
    default:
      // 08 Verbindung, 40 Serialisierung/Deadlock, 53 Ressourcen, 57
      // Betreiber, XX intern …
      return FailureKind.server;
  }
}

BackendFailure failureFromPostgrest(PostgrestException e) {
  final String code = e.code ?? '';
  final int? http = _httpStatus.hasMatch(code) ? int.parse(code) : null;
  final String details = e.details is String ? ' ${e.details}' : '';
  return BackendFailure(
    _kindOfCode(code, http),
    sqlState: _sqlStateOf(code),
    httpStatus: http,
    message: '${e.message}$details',
  );
}

BackendFailure failureFromAuth(AuthException e) {
  final int? http = int.tryParse(e.statusCode ?? '');
  FailureKind kind;
  if (e is AuthRetryableFetchException) {
    kind = FailureKind.unreachable;
  } else if (e is AuthSessionMissingException ||
      e is AuthInvalidJwtException ||
      kAccountGoneAuthCodes.contains(e.code)) {
    // Auch HTTP 400 `refresh_token_not_found` vor einer Datenanfrage: Die
    // Sitzung ist weg, die Anfrage selbst wurde nie abgelehnt (F2-10e M1).
    kind = FailureKind.auth;
  } else if (http != null) {
    kind = _kindOfHttp(http);
  } else {
    kind = FailureKind.timeout;
  }
  return BackendFailure(kind, httpStatus: http, message: e.message);
}

/// Abbildung eines Fehlers der Storage-API (Bilder, Plan F2-9). Der Meldungstext
/// des Servers wird **nie** übernommen (er kann Dateipfade nennen); stattdessen
/// ein fester Schlüssel: `storage_too_large` (413), `storage_type` (415 bzw.
/// MIME-Typ), `not_allowed` (403, Richtlinie), `storage_not_found` (404), sonst
/// `storage_error`. Ohne Statuscode: unklar ([FailureKind.timeout]), außer die
/// Verbindung kam sicher nicht zustande ([isCertainlyUnsent]).
BackendFailure failureFromStorage(StorageException e) {
  int? http = int.tryParse(e.statusCode ?? '');
  // Beim Download reicht das Storage-Paket den JSON-Körper nur als Text durch
  // (`noResolveJson`); der echte Stack antwortet mit HTTP 400 und nennt den
  // eigentlichen Code im Körper. Der Text der Regeln kommt deshalb aus den
  // dekodierten Feldern (im Rohtext sind Anführungszeichen maskiert). Er dient
  // nur der Einordnung und steht nie in der Meldung.
  final Map<Object?, Object?>? body = _storageBody(e.message);
  final String text = <Object?>[
    if (body == null)
      e.message
    else ...<Object?>[body['message'], body['error']],
    e.error,
  ].nonNulls.join(' ').toLowerCase();
  final int? bodyCode = body == null ? null : _storageBodyCode(body);
  if (bodyCode != null && (http == null || http == 400)) http = bodyCode;
  if (http == 401 || _isUnusableJwt(text)) {
    return const BackendFailure(
      FailureKind.auth,
      httpStatus: 401,
      message: 'storage_unauthorized',
    );
  }
  if (http == 413 || text.contains('exceeded the maximum allowed size')) {
    return const BackendFailure(
      FailureKind.rejected,
      httpStatus: 413,
      message: 'storage_too_large',
    );
  }
  if (http == 415 || text.contains('mime type')) {
    return const BackendFailure(
      FailureKind.rejected,
      httpStatus: 415,
      message: 'storage_type',
    );
  }
  if (http == 403 ||
      text.contains('row-level security') ||
      text.contains('unauthorized')) {
    return const BackendFailure(
      FailureKind.rejected,
      httpStatus: 403,
      message: 'not_allowed',
    );
  }
  if (http == 404) {
    return const BackendFailure(
      FailureKind.rejected,
      httpStatus: 404,
      message: 'storage_not_found',
    );
  }
  if (http == 409 ||
      text.contains('already exists') ||
      text.contains('duplicate')) {
    return const BackendFailure(
      FailureKind.rejected,
      httpStatus: 409,
      message: 'storage_exists',
    );
  }
  if (http == null) {
    return BackendFailure(
      isCertainlyUnsent(e.message)
          ? FailureKind.unreachable
          : FailureKind.timeout,
      message: 'storage_error',
    );
  }
  return BackendFailure(
    _kindOfHttp(http),
    httpStatus: http,
    message: 'storage_error',
  );
}

/// Der JSON-Körper einer Storage-Antwort, wenn [message] einer ist, sonst
/// `null`. Wirft nie: Der Text kommt vom Server und kann beliebig sein.
Map<Object?, Object?>? _storageBody(String message) {
  final String t = message.trimLeft();
  if (!t.startsWith('{')) return null;
  try {
    final Object? d = jsonDecode(t);
    return d is Map ? d : null;
  } on Object {
    return null;
  }
}

/// Der im Körper genannte HTTP-Fehlerstatus (`statusCode` oder `error`, als
/// Zahl oder String; `not_found` gilt als 404). Nur 400–599 zählt, alles andere
/// (auch `1e400`) ist kein Code: `null`.
int? _storageBodyCode(Map<Object?, Object?> body) {
  for (final Object? v in <Object?>[body['statusCode'], body['error']]) {
    if (v == 'not_found') return 404;
    final num? n = v is num ? v : int.tryParse('$v');
    // Der Vergleich schließt NaN und unendlich vor `toInt` aus.
    if (n != null && n >= 400 && n < 600) return n.toInt();
  }
  return null;
}

/// Storage lehnt das JWT selbst ab, nicht den Zugriff (Text im Feld `message`,
/// HTTP 400/403): abgelaufen (`"exp" claim timestamp check failed`), kein JWT
/// (`Invalid Compact JWS`) oder mit anderem Schlüssel signiert (`signature
/// verification failed`). Alle drei gelten wie bei PostgREST (`PGRST301`) als
/// Anmeldefehler: Eine Richtlinie wurde nie geprüft, „nicht erlaubt“ wäre
/// falsch, und nur eine erneuerte Sitzung hilft.
bool _isUnusableJwt(String lowerText) =>
    lowerText.contains('"exp" claim') ||
    lowerText.contains('jwt expired') ||
    lowerText.contains('invalid jwt') ||
    lowerText.contains('invalid compact jws') ||
    lowerText.contains('signature verification failed');

/// Scheiterte schon der Verbindungsaufbau, die Anfrage ging also sicher nie
/// hinaus (F2-10e M2)? [text] ist `toString()` der Ausnahme: `dart:io` ist hier
/// nicht erlaubt (Web), und Auth- und Storage-Paket geben nur den Text weiter.
///
/// Auf iOS und Android meldet `package:http` einen gescheiterten Aufbau als
/// `ClientException with SocketException: …`, einen Abbruch nach dem Absenden
/// (Verbindung zurückgesetzt, Antwort unvollständig) dagegen ohne
/// `SocketException`. „Network is unreachable“ und „No route to host“ kann das
/// System auch auf einer bestehenden Verbindung melden; sie zählen deshalb nur
/// zusammen mit `SocketException` und nie bei `Read failed`/`Write failed`.
/// Im Zweifel `false` (unklar).
///
/// Grenze im Web: `fetch` meldet für jeden Netzfehler nur „Failed to fetch“
/// (bzw. „NetworkError …“, „Load failed“), egal ob vor oder nach dem Absenden.
/// Dort bleibt offline deshalb [FailureKind.timeout], also unklar.
bool isCertainlyUnsent(String text) {
  final String t = _withoutUri(text);
  if (t.contains('Read failed') || t.contains('Write failed')) return false;
  if (t.contains('Failed host lookup') || t.contains('Connection refused')) {
    return true;
  }
  return t.contains('SocketException') &&
      (t.contains('Connection failed') ||
          t.contains('Network is unreachable') ||
          t.contains('No route to host'));
}

/// [text] ohne die von `package:http` angehängte Adresse: Sie kann Eingaben und
/// Dateipfade enthalten (weder auswerten noch in die Meldung übernehmen).
String _withoutUri(String text) {
  final int uri = text.indexOf(RegExp(r',\s*uri\s*='));
  return uri < 0 ? text : text.substring(0, uri);
}

/// Führt [operation] aus und bildet jede Exception auf [BackendFailure] ab.
/// [BindingLostException] und [BackendFailure] bleiben unverändert. Übrige
/// Ausnahmen (Netzwerkfehler der Plattform, die nur im jeweiligen Paket
/// bekannt sind): [FailureKind.unreachable] nur bei sicher gescheitertem
/// Verbindungsaufbau ([isCertainlyUnsent]), sonst [FailureKind.timeout]:
/// unklar und wiederholbar, niemals „sicher nicht passiert“ und niemals
/// verwerfbar.
Future<T> guardBackend<T>(
  Future<T> Function() operation, {
  required Duration timeout,
}) async {
  try {
    return await operation().timeout(timeout);
  } on BackendFailure {
    rethrow;
  } on BindingLostException {
    rethrow;
  } on PostgrestException catch (e) {
    throw failureFromPostgrest(e);
  } on AuthException catch (e) {
    throw failureFromAuth(e);
  } on StorageException catch (e) {
    throw failureFromStorage(e);
  } on TimeoutException {
    throw const BackendFailure(FailureKind.timeout, message: 'timeout');
  } on UnreadableDataException catch (e) {
    throw BackendFailure(
      FailureKind.rejected,
      message: 'unreadable: ${e.message}',
    );
  } on Exception catch (e) {
    final String text = _withoutUri(e.toString());
    throw BackendFailure(
      isCertainlyUnsent(text) ? FailureKind.unreachable : FailureKind.timeout,
      message: text,
    );
  }
}

/// Codes von GoTrue, nach denen die Sitzung endgültig zu Ende ist (Plan 8.11:
/// Sitzungserneuerung scheitert, weil es das Konto oder die Sitzung nicht mehr
/// gibt). Nur diese beenden die Patientensitzung (`AuthRefreshGuard`).
/// `refresh_token_not_found` (HTTP 400) ist am lokalen Stack bestätigt (F2-10e,
/// Neubindung), die übrigen sind Annahme. Sie beweisen **nicht**, dass die Daten
/// des Patienten gelöscht sind (`AccountDeleter`).
///
/// Bewusst nicht dabei: `refresh_token_already_used` (Wettlauf zweier
/// Erneuerungen oder verlorene Antwort) und `user_banned` (aufhebbar): Das Konto
/// besteht, nichts darf verworfen werden.
const Set<String> kAccountGoneAuthCodes = <String>{
  'user_not_found',
  'session_not_found',
  'session_expired',
  'refresh_token_not_found',
};
