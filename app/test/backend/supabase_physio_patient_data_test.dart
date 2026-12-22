// „Patientendaten“ schreibt Patient und Verletzung nacheinander, nicht atomar
// (Review F2-L6R, MINOR 4): Scheitert der zweite Schritt, meldet der Aufruf den
// Fehler, und die Wiederholung schreibt beide vollständig. HTTP-Attrappe.
import 'dart:convert';

import 'package:curaone/backend/physio_backend.dart';
import 'package:curaone/backend/supabase_physio_backend.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/clock.dart' show LocalDay;
import 'package:flutter_test/flutter_test.dart';
// `http` kommt mit `supabase_flutter`; nur für die Attrappe im Test.
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('zweiter Schritt scheitert, Wiederholung schreibt beide', () async {
    final List<(String, Map<String, dynamic>)> writes =
        <(String, Map<String, dynamic>)>[];
    bool failInjury = true;
    final SupabaseClient client = SupabaseClient(
      'http://localhost',
      'k',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((http.Request r) async {
        const Map<String, String> json = <String, String>{
          'content-type': 'application/json',
        };
        final String table = r.url.pathSegments.last;
        if (table == 'injuries' && failInjury) {
          failInjury = false;
          return http.Response(
            '{"message":"x","code":"53300"}',
            503,
            headers: json,
            request: r,
          );
        }
        writes.add((table, jsonDecode(r.body) as Map<String, dynamic>));
        return http.Response('[{"id":"1"}]', 200, headers: json, request: r);
      }),
    );
    addTearDown(client.dispose);
    final SupabasePhysioBackend backend = SupabasePhysioBackend(client);
    final PatientDataChange change = PatientDataChange(
      injuryId: 'i',
      lastName: 'Neumann',
      injuryLabel: 'Knie',
      referenceDate: LocalDay(2026, 12, 1),
    );
    await expectLater(
      backend.updatePatientData('p', change),
      throwsA(isA<BackendFailure>()),
    );
    expect(writes.map((w) => w.$1), <String>['patients']);
    writes.clear();
    await backend.updatePatientData('p', change);
    expect(writes.map((w) => w.$1), <String>['patients', 'injuries']);
    expect(writes.first.$2, <String, dynamic>{'last_name': 'Neumann'});
    expect(writes.last.$2, <String, dynamic>{
      'label': 'Knie',
      'reference_date': '2026-12-01',
    });
  });
}
