// Reihenfolge der Abfragen der Patienten-App (Review F2-8K, Befund 13):
// `postgrest-dart` sortiert ohne `ascending:` absteigend. Jede Abfrage nennt
// die Richtung ausdrücklich. HTTP-Attrappe, kein Netz.
import 'dart:convert';

import 'package:curaone/backend/supabase_patient_backend.dart';
import 'package:flutter_test/flutter_test.dart';
// `http` kommt mit `supabase_flutter`; nur für die Attrappe im Test.
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const Map<String, String> _json = <String, String>{
  'content-type': 'application/json',
};

void main() {
  test('Behandler, Termine, Historie, Fragen, Phasen und Übungen: Richtung '
      'steht in jeder Abfrage', () async {
    final Map<String, String?> orders = <String, String?>{};
    final SupabaseClient client = SupabaseClient(
      'http://localhost',
      'k',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((http.Request r) async {
        final String table = r.url.pathSegments.last;
        orders[table] = r.url.queryParameters['order'];
        final Object body = switch (table) {
          'patients' => <Object>[
            <String, Object?>{
              'id': 'p1',
              'first_name': 'Jonas',
              'status': 'active',
              'bound_at': '2026-12-01T10:00:00Z',
            },
          ],
          'injuries' => <Object>[
            <String, Object?>{
              'id': 'i1',
              'label': 'Kreuzband',
              'reference_date': '2026-11-30',
              'started_on': '2026-11-30',
              'closed_on': null,
            },
          ],
          'plans' => <Object>[
            <String, Object?>{
              'id': 'pl1',
              'injury_id': 'i1',
              'current_phase_id': null,
              'version': 1,
              'closed': false,
            },
          ],
          _ => <Object>[],
        };
        return http.Response(jsonEncode(body), 200, headers: _json, request: r);
      }),
    );
    addTearDown(client.dispose);
    await SupabasePatientBackend(client).fetchFramework();
    expect(orders['treaters'], startsWith('name.asc'));
    expect(orders['appointments'], startsWith('starts_at.asc'));
    // Neueste zuerst, wie `sortedHistory` der Akte.
    expect(orders['history_entries'], startsWith('occurred_on.desc'));
    expect(orders['patient_questions'], startsWith('created_at.asc'));
    expect(orders['phases'], startsWith('position.asc'));
    expect(orders['plan_items'], startsWith('position.asc'));
  });
}
