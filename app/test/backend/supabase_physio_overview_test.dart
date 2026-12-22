// Übersicht über echtes `SupabaseClient` mit HTTP-Attrappe (kein Netz): Filter
// und Spalten der Sichten, Parameter der RPCs, Notiz-Wiederholung (23505 =
// Erfolg), Form der Array-Spalten und unlesbare Zeilen.
import 'dart:convert';

import 'package:curaone/backend/supabase_physio_backend.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/new_injury_form.dart';
import 'package:curaone/logic/note_form.dart';
import 'package:curaone/logic/patient_board.dart';
import 'package:flutter_test/flutter_test.dart';
// `http` kommt mit `supabase_flutter`; nur für die Attrappe im Test.
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const Map<String, String> kJson = <String, String>{
  'content-type': 'application/json',
};

void main() {
  late List<http.Request> requests;
  late http.Response Function(http.Request r) answer;
  late SupabasePhysioBackend backend;

  setUp(() {
    requests = <http.Request>[];
    answer = (http.Request r) =>
        http.Response('[]', 200, headers: kJson, request: r);
    final SupabaseClient client = SupabaseClient(
      'http://localhost',
      'k',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((http.Request r) async {
        requests.add(r);
        return answer(r);
      }),
    );
    addTearDown(client.dispose);
    backend = SupabasePhysioBackend(client);
  });

  test(
    'Schmerzverlauf: Sicht, Patient, Verletzung, Fensterbeginn, aufsteigend',
    () async {
      await backend.loadPainTrend('p1', 'i1', const LocalDay(2026, 11, 22));
      final Uri u = requests.single.url;
      expect(u.path, '/rest/v1/v_pain_trend');
      expect(u.queryParameters['patient_id'], 'eq.p1');
      expect(u.queryParameters['injury_id'], 'eq.i1');
      expect(u.queryParameters['local_day'], 'gte.2026-11-22');
      expect(u.queryParameters['order'], startsWith('local_day.asc'));
      expect(u.queryParameters['select'], contains('limitations'));
    },
  );

  test('Zeilen mit Array-Spalten werden gelesen', () async {
    answer = (http.Request r) => http.Response(
      jsonEncode(<Object?>[
        <String, Object?>{
          'patient_id': 'p1',
          'reason_code': 'mood_low_streak',
          'injury_id': 'i1',
          'created_at': '2026-12-21T08:00:00+00:00',
          'local_days': <String>['2026-12-19', '2026-12-20', '2026-12-21'],
          'sign_ids': <String>['s1', 's2', 's3'],
          'checkup_ids': <String>['c1', 'c2', 'c3'],
          'unseen': true,
          'pain': null,
          'previous_pain': null,
        },
      ]),
      200,
      headers: kJson,
      request: r,
    );
    final List<WarningNotice> n = await backend.loadWarningNotices('p1');
    expect(n.single.signIds, <String>['s1', 's2', 's3']);
    expect(n.single.localDays.last, const LocalDay(2026, 12, 21));
    expect(n.single.pain, isNull);
  });

  test(
    'unlesbare Zeile: abgelehnte Antwort, keine Gesundheitswerte im Text',
    () async {
      answer = (http.Request r) => http.Response(
        jsonEncode(<Object?>[
          <String, Object?>{
            'patient_id': 'p1',
            'injury_id': 'i1',
            'local_day': '2026-12-21',
            'pain': 42,
          },
        ]),
        200,
        headers: kJson,
        request: r,
      );
      Object? caught;
      try {
        await backend.loadPainTrend('p1', 'i1', const LocalDay(2026, 11, 22));
      } on BackendFailure catch (e) {
        caught = e;
      }
      expect(caught, isA<BackendFailure>());
      expect(caught.toString().contains('42'), isFalse);
    },
  );

  test('Training seit dem Termin: keine Zeile = null', () async {
    expect(await backend.loadTrainingSince('p1'), isNull);
    expect(
      requests.single.url.path,
      '/rest/v1/v_training_since_last_appointment',
    );
    expect(requests.single.url.queryParameters['limit'], '1');
  });

  test('Frage besprochen: RPC mit p_question_id und p_discussed', () async {
    answer = (http.Request r) =>
        http.Response('null', 200, headers: kJson, request: r);
    await backend.setQuestionDiscussed('q1', true);
    final http.Request r = requests.single;
    expect(r.url.path, '/rest/v1/rpc/mark_question_discussed');
    expect(jsonDecode(r.body), <String, Object?>{
      'p_question_id': 'q1',
      'p_discussed': true,
    });
  });

  test('Warnzeichen gesehen: RPC mit genau den übergebenen IDs', () async {
    answer = (http.Request r) =>
        http.Response('null', 200, headers: kJson, request: r);
    await backend.markWarningsSeen('p1', <String>['s1', 's2']);
    final http.Request r = requests.single;
    expect(r.url.path, '/rest/v1/rpc/mark_warnings_seen');
    expect(jsonDecode(r.body), <String, Object?>{
      'p_patient_id': 'p1',
      'p_sign_ids': <String>['s1', 's2'],
    });
  });

  test('Neue Verletzung: RPC mit allen Parametern', () async {
    answer = (http.Request r) =>
        http.Response('null', 200, headers: kJson, request: r);
    await backend.startNewInjury(
      const NewInjuryRequest(
        patientId: 'p1',
        id: 'i2',
        expectedInjuryId: 'i1',
        label: 'Schulter',
        localDay: LocalDay(2026, 12, 21),
        referenceDate: LocalDay(2026, 12, 1),
      ),
    );
    final http.Request r = requests.single;
    expect(r.url.path, '/rest/v1/rpc/start_new_injury');
    expect(jsonDecode(r.body), <String, Object?>{
      'p_patient_id': 'p1',
      'p_id': 'i2',
      'p_expected_injury_id': 'i1',
      'p_label': 'Schulter',
      'p_template_id': null,
      'p_local_day': '2026-12-21',
      'p_reference_date': '2026-12-01',
    });
  });

  test('Notiz: Insert mit id, patient_id, text; Autor und Verletzung setzt der Server', () async {
    answer = (http.Request r) =>
        http.Response('', 201, headers: kJson, request: r);
    await backend.addNote('p1', const NoteRequest(id: 'n1', text: 'Hallo'));
    final http.Request r = requests.single;
    expect(r.method, 'POST');
    expect(r.url.path, '/rest/v1/practice_notes');
    expect(jsonDecode(r.body), <String, Object?>{
      'id': 'n1',
      'patient_id': 'p1',
      'text': 'Hallo',
    });
  });

  test('Notiz: doppelte ID (23505) ist die Wiederholung, Erfolg', () async {
    answer = (http.Request r) => http.Response(
      '{"code":"23505","message":"duplicate key","details":null,"hint":null}',
      409,
      headers: kJson,
      request: r,
    );
    await backend.addNote('p1', const NoteRequest(id: 'n1', text: 'Hallo'));
  });

  test('Notiz: anderer Fehler wird gemeldet (zu lang)', () async {
    answer = (http.Request r) => http.Response(
      '{"code":"22023","message":"text_too_long","details":null,"hint":null}',
      400,
      headers: kJson,
      request: r,
    );
    await expectLater(
      backend.addNote('p1', const NoteRequest(id: 'n1', text: 'x')),
      throwsA(
        isA<BackendFailure>().having(
          (BackendFailure f) => f.message,
          'message',
          'text_too_long',
        ),
      ),
    );
  });
}
