// Späte Anmeldeantwort (Review F2-L6R, MAJOR 6): `signInWithPassword` läuft
// nach dem Zeitlimit weiter und speichert seine Sitzung selbst. Echter
// `SupabaseClient` mit HTTP-Attrappe, kein Netz.
import 'dart:async';
import 'dart:convert';

import 'package:curaone/backend/physio_backend.dart';
import 'package:curaone/backend/supabase_physio_backend.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:flutter_test/flutter_test.dart';
// `http` kommt mit `supabase_flutter`; nur für die Attrappe im Test.
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

String _part(Map<String, Object?> json) =>
    base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');

/// Antwort des Anmeldeendpunkts für das Konto [user] (erfundenes Token).
String _session(String user, int serial) => jsonEncode(<String, Object?>{
  'access_token':
      '${_part(<String, Object?>{'alg': 'HS256'})}.'
      '${_part(<String, Object?>{'exp': 4102444800, 'sub': user, 'n': serial})}'
      '.x',
  'token_type': 'bearer',
  'expires_in': 3600,
  'refresh_token': 'r$serial',
  'user': <String, Object?>{
    'id': user,
    'aud': 'authenticated',
    'email': '$user@konto.test',
    'created_at': '2026-01-01T00:00:00Z',
    'app_metadata': <String, Object?>{},
    'user_metadata': <String, Object?>{},
  },
});

void main() {
  late SupabaseClient client;
  late SupabasePhysioBackend backend;

  /// Verzögerung je Anmeldung (ms), in Reihenfolge der Versuche.
  late List<int> delays;

  /// Konten mit Physio-Zeile.
  late Set<String> physios;
  bool failLate = false;

  setUp(() {
    failLate = false;
    int serial = 0;
    final http.Client mock = MockClient((http.Request r) async {
      const Map<String, String> json = <String, String>{
        'content-type': 'application/json',
      };
      if (r.url.path.contains('/token')) {
        final int n = serial++;
        final String user = (jsonDecode(
          r.body,
        ) as Map<String, dynamic>)['email'].toString().split('@').first;
        await Future<void>.delayed(Duration(milliseconds: delays[n]));
        if (failLate && n == 0) {
          return http.Response(
            '{"code":"invalid_credentials","msg":"x"}',
            400,
            headers: json,
            request: r,
          );
        }
        return http.Response(_session(user, n), 200, headers: json, request: r);
      }
      if (r.url.path.endsWith('/physios')) {
        final String id = r.url.queryParameters['id']!.substring(3);
        return http.Response(
          jsonEncode(<Object?>[
            if (physios.contains(id))
              <String, Object?>{
                'id': id,
                'practice_id': 'p1',
                'display_name': 'Physio $id',
              },
          ]),
          200,
          headers: json,
          request: r,
        );
      }
      if (r.url.path.endsWith('/practices')) {
        return http.Response(
          '[{"id":"p1","name":"Praxis"}]',
          200,
          headers: json,
          request: r,
        );
      }
      return http.Response('[]', 200, headers: json, request: r);
    });
    client = SupabaseClient(
      'http://localhost',
      'k',
      httpClient: mock,
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
    );
    backend = SupabasePhysioBackend(
      client,
      requestTimeout: const Duration(milliseconds: 100),
    );
  });

  tearDown(() => client.dispose());

  Future<void> wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

  final Matcher timesOut = throwsA(
    isA<BackendFailure>().having(
      (BackendFailure f) => f.kind,
      'kind',
      FailureKind.timeout,
    ),
  );

  test('Antwort nach dem Zeitlimit hinterlässt keine Sitzung', () async {
    delays = <int>[300];
    physios = <String>{};
    await expectLater(backend.signIn('kein@konto.test', 'x'), timesOut);
    expect(client.auth.currentSession, isNull);
    await wait(500);
    expect(client.auth.currentSession, isNull);
    expect(backend.hasSession, isFalse);
  });

  test('auch die späte Sitzung eines Physios bleibt nicht ungeprüft', () async {
    delays = <int>[300];
    physios = <String>{'anna'};
    await expectLater(backend.signIn('anna@konto.test', 'x'), timesOut);
    await wait(500);
    expect(client.auth.currentSession, isNull);
  });

  test('neuer Versuch desselben Kontos bleibt angemeldet', () async {
    delays = <int>[300, 0];
    physios = <String>{'anna'};
    await expectLater(backend.signIn('anna@konto.test', 'x'), timesOut);
    final PhysioProfile p = await backend.signIn('anna@konto.test', 'x');
    expect(p.id, 'anna');
    await wait(500);
    expect(client.auth.currentSession, isNotNull);
    expect(client.auth.currentUser!.id, 'anna');
  });

  test('späte Sitzung eines anderen Kontos wird abgemeldet', () async {
    delays = <int>[300, 0];
    physios = <String>{'anna'};
    final List<PhysioAuthEvent> events = <PhysioAuthEvent>[];
    final StreamSubscription<PhysioAuthEvent> sub = backend.authEvents.listen(
      events.add,
    );
    await expectLater(backend.signIn('kein@konto.test', 'x'), timesOut);
    await backend.signIn('anna@konto.test', 'x');
    expect(client.auth.currentUser?.id, 'anna');
    await wait(500);
    // Die späte Antwort überschreibt die Sitzung (nur eine möglich): Danach
    // bleibt keine Sitzung, weder die ungeprüfte noch ein Konto-Mix, und die
    // App erfährt davon.
    expect(client.auth.currentSession, isNull);
    expect(backend.hasSession, isFalse);
    expect(events, contains(PhysioAuthEvent.signedOut));
    await sub.cancel();
  });

  test('späte Ablehnung bleibt folgenlos', () async {
    delays = <int>[300];
    physios = <String>{};
    failLate = true;
    await expectLater(backend.signIn('kein@konto.test', 'x'), timesOut);
    await wait(500);
    expect(client.auth.currentSession, isNull);
  });
}
