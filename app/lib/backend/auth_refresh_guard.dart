// Schutz der Sitzung bei einer vorübergehenden Ablehnung der
// Sitzungserneuerung (F2-10g, MAJOR-1).
//
// `gotrue` behält die Sitzung nur bei Netzfehlern und 5xx; jede andere Antwort
// auf `POST …/auth/v1/token?grant_type=refresh_token` entfernt sie, auch eine
// Ratenbegrenzung (429), eine Sperrseite (403 mit HTML) oder ein falscher
// öffentlicher Schlüssel (401). Eine anonyme Patientensitzung ist danach für
// immer weg, und die App hielte das Konto für gelöscht. [AuthRefreshGuard]
// reicht deshalb nur Antworten durch, die das Ende der Sitzung **beweisen**
// (bekannter Code im JSON-Körper); alles andere kommt als 503 an.
//
// Nebenwirkung: Bei 503 wiederholt `gotrue` die Erneuerung selbst mit
// wachsendem Abstand (0,2 s bis 3,2 s; sechs Anfragen in rund 6 s). Mit
// automatischer Erneuerung folgt alle 10 s ein neuer Durchgang, solange das
// Token abgelaufen ist, also auch gegen einen Server, der mit 429 bremst. Eine
// Anfrage mit abgelaufenem Token wartet diese Zeit ab, bevor sie scheitert.
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'supabase_errors.dart' show kAccountGoneAuthCodes;

/// Physio-Zugang: Wer sich mit E-Mail und Passwort neu anmelden kann, verliert
/// mit der Sitzung nichts. Ein verbrauchtes Token und ein gesperrtes Konto
/// führen deshalb wie bisher zur Anmeldung, statt endlos zu wiederholen
/// (`gotrue` prüft bei `refresh_token_already_used` selbst, ob ein anderer Tab
/// die Sitzung schon erneuert hat).
const Set<String> kPhysioSessionEndCodes = <String>{
  ...kAccountGoneAuthCodes,
  'refresh_token_already_used',
  'user_banned',
};

/// HTTP-Client für `Supabase.initialize(httpClient: …)`. Wirkt nur auf die
/// Sitzungserneuerung; jede andere Anfrage geht unverändert durch.
class AuthRefreshGuard extends http.BaseClient {
  AuthRefreshGuard({
    http.Client? inner,
    this.finalCodes = kAccountGoneAuthCodes,
  }) : _inner = inner ?? http.Client();

  final http.Client _inner;

  /// Codes, nach denen die Sitzung wirklich zu Ende ist.
  final Set<String> finalCodes;

  static bool _isRefresh(http.BaseRequest r) =>
      r.method == 'POST' &&
      r.url.path.endsWith('/auth/v1/token') &&
      r.url.queryParameters['grant_type'] == 'refresh_token';

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final http.StreamedResponse answer = await _inner.send(request);
    if (!_isRefresh(request) || answer.statusCode >= 500) return answer;
    final List<int> body = await answer.stream.toBytes();
    final bool success = answer.statusCode >= 200 && answer.statusCode < 300;
    // Auch ein 200 ohne Token (leerer Körper, fremdes JSON) verwürfe die
    // Sitzung.
    if (success ? _hasToken(body) : _isFinal(body)) {
      return http.StreamedResponse(
        Stream<List<int>>.value(body),
        answer.statusCode,
        contentLength: body.length,
        request: answer.request ?? request,
        headers: answer.headers,
        reasonPhrase: answer.reasonPhrase,
      );
    }
    // Der Körper des Servers wird nicht übernommen (nur der Status).
    final List<int> replaced = utf8.encode(
      jsonEncode(<String, String>{
        'message': 'refresh_unavailable (http ${answer.statusCode})',
      }),
    );
    return http.StreamedResponse(
      Stream<List<int>>.value(replaced),
      503,
      contentLength: replaced.length,
      request: answer.request ?? request,
      headers: const <String, String>{
        'content-type': 'application/json; charset=utf-8',
      },
    );
  }

  static Map<Object?, Object?>? _json(List<int> body) {
    try {
      final Object? d = jsonDecode(utf8.decode(body));
      return d is Map ? d : null;
    } on FormatException {
      return null;
    }
  }

  static bool _hasToken(List<int> body) =>
      _json(body)?['access_token'] is String;

  /// Der Code steht je nach API-Version in `code` oder `error_code`.
  bool _isFinal(List<int> body) {
    final Map<Object?, Object?>? json = _json(body);
    return json != null &&
        (finalCodes.contains(json['code']) ||
            finalCodes.contains(json['error_code']));
  }

  @override
  void close() => _inner.close();
}
