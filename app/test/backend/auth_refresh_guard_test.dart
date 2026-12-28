// `AuthRefreshGuard` (F2-10g, MAJOR-1): Nur ein bewiesenes Ende der Sitzung
// erreicht `gotrue`; jede andere Ablehnung der Erneuerung kommt als 503 an.
import 'dart:convert';

import 'package:curaone/backend/auth_refresh_guard.dart';
import 'package:curaone/backend/supabase_errors.dart';
import 'package:curaone/backend/supabase_physio_backend.dart';
import 'package:curaone/logic/account.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../support/patient_client.dart';

final Uri _refresh = Uri.parse(
  'http://localhost/auth/v1/token?grant_type=refresh_token',
);

AuthRefreshGuard _guard(
  int status,
  String body, {
  Set<String> finalCodes = kAccountGoneAuthCodes,
}) => AuthRefreshGuard(
  inner: MockClient(
    (http.Request r) async => http.Response(
      body,
      status,
      headers: const <String, String>{'x-supabase-api-version': '2024-01-01'},
    ),
  ),
  finalCodes: finalCodes,
);

String _code(String code) => jsonEncode(<String, Object?>{'code': code});

void main() {
  final Map<String, (int, String)> replaced = <String, (int, String)>{
    '429 JSON': (429, _code('over_request_rate_limit')),
    '429 HTML': (429, '<html>zu viele Anfragen</html>'),
    '403 HTML': (403, '<html>gesperrt</html>'),
    '401 falscher Schlüssel': (401, '{"message":"Invalid API key"}'),
    '404 leer': (404, ''),
    '408': (408, _code('request_timeout')),
    '409': (409, _code('conflict')),
    '400 Wettlauf': (400, _code('refresh_token_already_used')),
    '400 gesperrt': (400, _code('user_banned')),
    '400 unbekannt': (400, _code('neuer_code')),
    '400 Liste': (400, '["refresh_token_not_found"]'),
    '400 Code nur im Text': (400, 'refresh_token_not_found'),
    '400 kein UTF-8': (400, '\xff\xfe'),
    '302 Anmeldeseite': (302, '<html></html>'),
    '200 leer': (200, ''),
    '200 ohne Token': (200, '{}'),
    '200 HTML': (200, '<html></html>'),
  };
  for (final MapEntry<String, (int, String)> c in replaced.entries) {
    test('Erneuerung ${c.key} → 503, Körper nicht übernommen', () async {
      final (int status, String body) = c.value;
      final http.Response r = await _guard(status, body).post(_refresh);
      expect(r.statusCode, 503);
      expect(jsonDecode(r.body), <String, Object?>{
        'message': 'refresh_unavailable (http $status)',
      });
    });
  }

  for (final String code in kAccountGoneAuthCodes) {
    for (final String key in <String>['code', 'error_code']) {
      test('Erneuerung 400 $key=$code geht unverändert durch', () async {
        final String body = jsonEncode(<String, Object?>{key: code});
        final http.Response r = await _guard(400, body).post(_refresh);
        expect(r.statusCode, 400);
        expect(r.body, body);
        expect(r.headers['x-supabase-api-version'], '2024-01-01');
      });
    }
  }

  test('erfolgreiche Erneuerung und 5xx gehen unverändert durch', () async {
    final String ok = jsonEncode(testSessionJson());
    final http.Response r = await _guard(200, ok).post(_refresh);
    expect((r.statusCode, r.body), (200, ok));
    final http.Response e = await _guard(502, 'x').post(_refresh);
    expect((e.statusCode, e.body), (502, 'x'));
  });

  test('andere Anfragen bleiben unberührt', () async {
    final AuthRefreshGuard g = _guard(429, 'x');
    for (final String url in <String>[
      'http://localhost/auth/v1/token?grant_type=password',
      'http://localhost/auth/v1/signup',
      'http://localhost/rest/v1/rpc/delete_my_data',
      'http://localhost/rest/v1/token?grant_type=refresh_token',
    ]) {
      final http.Response r = await g.post(Uri.parse(url));
      expect((r.statusCode, r.body), (429, 'x'), reason: url);
    }
    expect((await g.get(_refresh)).statusCode, 429);
  });

  group('Physio', () {
    Future<(SessionRefresh, bool)> refresh(int status, String body) async {
      final SupabaseClient client = await patientClient(
        MockClient(
          (http.Request r) async => http.Response(
            body,
            status,
            headers: const <String, String>{
              'x-supabase-api-version': '2024-01-01',
            },
          ),
        ),
        validFor: const Duration(hours: -1),
        finalCodes: kPhysioSessionEndCodes,
      );
      addTearDown(client.dispose);
      final SessionRefresh out = await SupabasePhysioBackend(
        client,
        requestTimeout: const Duration(seconds: 1),
      ).refreshSession();
      return (out, client.auth.currentSession != null);
    }

    test('429 meldet nicht ab', () async {
      expect(await refresh(429, _code('over_request_rate_limit')), (
        SessionRefresh.unavailable,
        true,
      ));
    });

    test('verbrauchtes Token bei abgelaufener Sitzung und gesperrtes Konto '
        'führen weiter zur Anmeldung', () async {
      for (final String c in <String>[
        'refresh_token_already_used',
        'user_banned',
      ]) {
        final (_, bool session) = await refresh(400, _code(c));
        expect(session, isFalse, reason: c);
      }
    });
  });
}
