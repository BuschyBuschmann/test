// Echter `SupabaseClient` mit HTTP-Attrappe und gespeicherter Patientensitzung
// (kein Netz). Die JWTs sind unsigniert und nur für Tests.
import 'dart:convert';

import 'package:curaone/backend/auth_refresh_guard.dart';
import 'package:curaone/backend/supabase_errors.dart'
    show kAccountGoneAuthCodes;
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

const String kTestAnonKey = 'anon-key';

String _part(Map<String, Object?> json) =>
    base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');

/// Zugangstoken, das [validFor] ab jetzt gilt (negativ: schon abgelaufen).
String testAccessToken({Duration validFor = const Duration(hours: 1)}) {
  final int exp =
      DateTime.now().add(validFor).millisecondsSinceEpoch ~/
      Duration.millisecondsPerSecond;
  final String header = _part(<String, Object?>{'alg': 'HS256', 'typ': 'JWT'});
  final String body = _part(<String, Object?>{
    'sub': 'user-1',
    'role': 'authenticated',
    'exp': exp,
  });
  return '$header.$body.sig';
}

Map<String, Object?> testSessionJson({
  Duration validFor = const Duration(hours: 1),
}) => <String, Object?>{
  'access_token': testAccessToken(validFor: validFor),
  'token_type': 'bearer',
  'refresh_token': 'refresh-1',
  'user': <String, Object?>{
    'id': 'user-1',
    'aud': 'authenticated',
    'app_metadata': <String, Object?>{},
    'user_metadata': <String, Object?>{},
    'created_at': '2026-12-01T10:00:00Z',
    'is_anonymous': true,
  },
};

/// Client mit gespeicherter Sitzung wie nach dem App-Start
/// (`setInitialSession`), mit [AuthRefreshGuard] wie im Produktionsstart.
Future<SupabaseClient> patientClient(
  http.Client httpClient, {
  Duration validFor = const Duration(hours: 1),
  Set<String> finalCodes = kAccountGoneAuthCodes,
}) async {
  final SupabaseClient client = SupabaseClient(
    'http://localhost',
    kTestAnonKey,
    authOptions: const AuthClientOptions(autoRefreshToken: false),
    httpClient: AuthRefreshGuard(inner: httpClient, finalCodes: finalCodes),
  );
  await client.auth.setInitialSession(
    jsonEncode(testSessionJson(validFor: validFor)),
  );
  return client;
}
