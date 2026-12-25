// Bilder beim Patienten über echtes `SupabaseClient` mit HTTP-Attrappe (kein
// Netz, F2-9c2): Bildzeilen mit expliziter Sortierung, Zuordnung zur Übung,
// Rückfall ohne Bilder bei abgelehnter Abfrage (App vor Migration), Abruf der
// Bytes über die Storage-API ohne signierte oder öffentliche URL.
import 'dart:convert';
import 'dart:typed_data';

import 'package:curaone/backend/supabase_patient_backend.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/framework.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const Map<String, String> _json = <String, String>{
  'content-type': 'application/json',
};

void main() {
  late List<http.Request> requests;
  late http.Response Function(http.Request r) onImages;
  late http.Response Function(http.Request r) onStorage;
  late SupabasePatientBackend backend;

  http.Response json(http.Request r, Object body, {int status = 200}) =>
      http.Response(jsonEncode(body), status, headers: _json, request: r);

  setUp(() {
    requests = <http.Request>[];
    onImages = (http.Request r) => json(r, <Object>[]);
    onStorage = (http.Request r) =>
        http.Response.bytes(<int>[9, 8, 7], 200, request: r);
    final SupabaseClient client = SupabaseClient(
      'http://localhost',
      'k',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((http.Request r) async {
        requests.add(r);
        if (r.url.path.startsWith('/storage/')) return onStorage(r);
        final String table = r.url.pathSegments.last;
        if (table == 'exercise_images') return onImages(r);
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
              'current_phase_id': 'ph1',
              'version': 1,
              'closed': false,
            },
          ],
          'phases' => <Object>[
            <String, Object?>{
              'id': 'ph1',
              'position': 0,
              'title': 'Phase 1',
              'planned_weeks': 2,
            },
          ],
          'plan_items' => <Object>[
            for (final String id in <String>['a', 'b'])
              <String, Object?>{
                'id': 'it-$id',
                'phase_id': 'ph1',
                'exercise_id': 'ex-$id',
                'position': id == 'a' ? 0 : 1,
                'release': 'active',
              },
          ],
          'exercises' => <Object>[
            for (final String id in <String>['a', 'b'])
              <String, Object?>{
                'id': 'ex-$id',
                'name': 'Übung $id',
                'description': 'Beschreibung',
                'is_example': false,
                'short_instruction': null,
                'materials': <String>[],
                'locations': <String>[],
              },
          ],
          _ => <Object>[],
        };
        return json(r, body);
      }),
    );
    addTearDown(client.dispose);
    backend = SupabasePatientBackend(client);
  });

  Map<String, Object?> row(
    String id,
    String exercise,
    int position, {
    String? alt,
  }) => <String, Object?>{
    'id': id,
    'exercise_id': exercise,
    'kind': 'start',
    'position': position,
    'alt_text': alt,
    'storage_path': 'pr/$exercise/$id.jpg',
  };

  test('Bildzeilen: eigene Abfrage, Spalten einzeln, Richtung ausdrücklich, '
      'je Übung nach Position', () async {
    onImages = (http.Request r) => json(r, <Object>[
      row('i2', 'ex-a', 1, alt: '  Endposition  '),
      row('i1', 'ex-a', 0),
      row('i3', 'ex-b', 0, alt: '   '),
    ]);
    final Framework f = await backend.fetchFramework();
    final http.Request q = requests.firstWhere(
      (http.Request r) => r.url.pathSegments.last == 'exercise_images',
    );
    expect(q.url.queryParameters['order'], startsWith('position.asc'));
    final String select = q.url.queryParameters['select']!;
    expect(select, contains('storage_path'));
    expect(select, isNot(contains('*')));
    expect(q.url.queryParameters['exercise_id'], contains('ex-a'));

    final Exercise a = f.exerciseById('ex-a')!;
    expect(a.images.map((ExerciseImageRef i) => i.id), <String>['i1', 'i2']);
    expect(a.images.last.altText, 'Endposition');
    expect(a.images.first.path, 'pr/ex-a/i1.jpg');
    expect(f.exerciseById('ex-b')!.images.single.altText, isNull);
  });

  test(
    'Der Server lehnt nur die Bildabfrage ab: der Plan lädt ohne Bilder',
    () async {
      onImages = (http.Request r) => json(r, <String, Object?>{
        'code': '42P01',
        'message': 'relation "exercise_images" does not exist',
      }, status: 404);
      final Framework f = await backend.fetchFramework();
      expect(f.exercises, hasLength(2));
      expect(f.exercises.every((Exercise e) => e.images.isEmpty), isTrue);
    },
  );

  test('Ein Serverfehler (5xx, Gateway) bei der Bildabfrage ist ein Fehler, '
      'kein stilles Weglassen', () async {
    onImages = (http.Request r) =>
        http.Response('Bad Gateway', 502, request: r);
    await expectLater(backend.fetchFramework(), throwsA(isA<BackendFailure>()));
  });

  test(
    'Fehlendes Recht (42501) bei der Bildabfrage: Plan ohne Bilder',
    () async {
      onImages = (http.Request r) => json(r, <String, Object?>{
        'code': '42501',
        'message': 'permission denied for table exercise_images',
      }, status: 403);
      final Framework f = await backend.fetchFramework();
      expect(f.exercises.every((Exercise e) => e.images.isEmpty), isTrue);
    },
  );

  for (final (String code, int status) in const <(String, int)>[
    ('42P01', 404),
    ('42703', 400),
    ('42501', 403),
    ('PGRST204', 400),
    ('PGRST205', 404),
  ]) {
    test('$code bei der Bildabfrage: Plan ohne Bilder', () async {
      onImages = (http.Request r) => json(r, <String, Object?>{
        'code': code,
        'message': 'x',
      }, status: status);
      final Framework f = await backend.fetchFramework();
      expect(f.exercises, hasLength(2));
      expect(f.exercises.every((Exercise e) => e.images.isEmpty), isTrue);
    });
  }

  for (final (String code, int status, FailureKind? kind)
      in const <(String, int, FailureKind?)>[
        ('PGRST000', 503, FailureKind.server),
        ('PGRST003', 504, FailureKind.server),
        ('57014', 500, FailureKind.server),
        ('53300', 503, FailureKind.server),
        ('PGRST301', 401, FailureKind.auth),
        ('', 401, FailureKind.auth),
        ('', 429, FailureKind.server),
        ('', 404, null),
      ]) {
    test('${code.isEmpty ? 'ohne Code' : code}/$status bei der Bildabfrage: '
        'Fehler, kein stilles Weglassen', () async {
      onImages = (http.Request r) => code.isEmpty
          ? http.Response('kein JSON', status, request: r)
          : json(r, <String, Object?>{
              'code': code,
              'message': 'x',
            }, status: status);
      final Object? e = await backend.fetchFramework().then<Object?>(
        (Framework _) => null,
        onError: (Object e) => e,
      );
      expect(e, isA<BackendFailure>());
      if (kind != null) expect((e! as BackendFailure).kind, kind);
    });
  }

  test('Abruf: Storage-API, privater Pfad, keine signierte oder öffentliche '
      'URL', () async {
    final Uint8List got = await backend.downloadExerciseImage('pr/ex-a/i1.jpg');
    expect(got, <int>[9, 8, 7]);
    final http.Request r = requests.single;
    expect(r.method, 'GET');
    expect(r.url.path, '/storage/v1/object/exercise-images/pr/ex-a/i1.jpg');
    expect(r.url.path, isNot(contains('/public/')));
    expect(r.url.path, isNot(contains('/sign/')));
    expect(r.url.queryParameters, isEmpty, reason: 'kein Token in der URL');
    // Die Sitzung reist im Header (hier nur der Schlüssel der Attrappe).
    expect(r.headers['authorization'], isNotNull);
  });

  test('Abruf ohne Sitzung wird abgelehnt (Server: nicht erlaubt), ohne den '
      'Pfad in der Meldung', () async {
    onStorage = (http.Request r) => json(r, <String, Object?>{
      'statusCode': '404',
      'error': 'not_found',
      'message': 'Object not found',
    }, status: 400);
    final Object? e = await backend
        .downloadExerciseImage('pr/ex-a/i1.jpg')
        .then<Object?>((Uint8List _) => null, onError: (Object e) => e);
    expect(e, isA<BackendFailure>());
    expect((e! as BackendFailure).kind, FailureKind.rejected);
    expect(e.toString(), isNot(contains('pr/ex-a')));
  });
}
