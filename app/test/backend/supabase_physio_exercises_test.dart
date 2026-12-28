// Übungen, Baukasten und Zuweisung über echtes `SupabaseClient` mit
// HTTP-Attrappe (kein Netz): Spalten, Seiten mit Gesamtzahl, explizite
// Sortierung, Spalten des `INSERT` (nie `is_example`), Konfliktschutz über
// `updated_at` als Text, `23505` als Wiederholung, Fehler je Patient aus dem
// DETAIL von `assign_exercise`, Bildzeilen.
import 'dart:convert';
import 'dart:typed_data';

import 'package:curaone/backend/physio_backend.dart';
import 'package:curaone/backend/supabase_errors.dart';
import 'package:curaone/backend/supabase_physio_backend.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/exercise_assignment.dart';
import 'package:curaone/logic/exercise_form.dart';
import 'package:curaone/logic/exercise_image.dart';
import 'package:curaone/logic/exercise_list.dart';
import 'package:curaone/logic/framework.dart' show PatientStatus;
import 'package:curaone/logic/physio_error_kind.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const Map<String, String> kJson = <String, String>{
  'content-type': 'application/json',
};

Map<String, Object?> exRow(
  String id, {
  String? practice = 'pr1',
  String name = 'Brücke',
  String description = 'Auf den Rücken legen.',
  String updatedAt = '2026-12-22T10:00:00.123456+00:00',
  List<Object?> images = const <Object?>[],
}) => <String, Object?>{
  'id': id,
  'practice_id': practice,
  'name': name,
  'description': description,
  'is_example': false,
  'short_instruction': null,
  'materials': <String>['Matte'],
  'locations': <String>['home'],
  'default_sets': 3,
  'default_reps': 10,
  'default_duration_sec': null,
  'default_weight_kg': 2.5,
  'pause_sec': 30,
  'updated_at': updatedAt,
  'exercise_images': images,
};

ExerciseForm formOf(
  String id, {
  String name = 'Brücke',
  String description = 'Auf den Rücken legen.',
}) => ExerciseForm.initial(newId: () => id)
    .copyWith(
      name: name,
      description: description,
      sets: 3,
      reps: 10,
      weightKg: 2.5,
      pauseSec: 30,
    )
    .addMaterial('Matte')
    .form
    .toggleLocation('home');

void main() {
  late List<http.Request> requests;
  late http.Response Function(http.Request r) answer;
  late SupabasePhysioBackend backend;

  http.Response json(
    http.Request r,
    Object? body, {
    int status = 200,
    Map<String, String> headers = const <String, String>{},
  }) => http.Response(
    jsonEncode(body),
    status,
    headers: <String, String>{...kJson, ...headers},
    request: r,
  );

  http.Response pgError(
    http.Request r,
    String code,
    String message, {
    int status = 400,
    String? details,
  }) => json(r, <String, Object?>{
    'code': code,
    'message': message,
    'details': details,
    'hint': null,
  }, status: status);

  setUp(() {
    requests = <http.Request>[];
    answer = (http.Request r) => json(r, <Object?>[]);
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
    backend = SupabasePhysioBackend(client, exercisePageSize: 2);
  });

  group('Liste', () {
    test(
      'Seiten bis zur Gesamtzahl, Sortierung explizit, Spalten einzeln',
      () async {
        answer = (http.Request r) {
          final bool first = r.url.queryParameters['offset'] == '0';
          return json(
            r,
            <Object?>[
              if (first) ...<Object?>[
                exRow('a', name: 'Anker'),
                exRow('b', name: 'Brücke'),
              ] else
                exRow('c', name: 'Curl', practice: null),
            ],
            status: 200,
            headers: <String, String>{
              'content-range': first ? '0-1/3' : '2-2/3',
            },
          );
        };
        final List<ExerciseRecord> list = await backend.loadExercises();
        expect(list.map((ExerciseRecord e) => e.id), <String>['a', 'b', 'c']);
        expect(requests, hasLength(2));
        expect(requests[0].url.queryParameters['offset'], '0');
        expect(requests[0].url.queryParameters['limit'], '2');
        expect(requests[1].url.queryParameters['offset'], '2');
        expect(requests[1].url.queryParameters['limit'], '2');
        expect(requests[0].headers['prefer'], contains('count=exact'));
        final Uri u = requests.first.url;
        expect(u.path, '/rest/v1/exercises');
        expect(u.queryParameters['order'], startsWith('name.asc'));
        expect(u.queryParameters['order'], contains('id.asc'));
        final String select = u.queryParameters['select']!;
        expect(select, contains('exercise_images(id,kind,position,alt_text)'));
        expect(select, isNot(contains('storage_path')));
        expect(select, isNot(contains('description')));
        expect(select, isNot(contains('*')));
        expect(list.last.isCatalog, isTrue);
        expect(list.first.updatedAt, '2026-12-22T10:00:00.123456+00:00');
      },
    );

    test('eine Seite genügt, wenn alles drin ist', () async {
      answer = (http.Request r) => json(
        r,
        <Object?>[exRow('a')],
        headers: <String, String>{'content-range': '0-0/1'},
      );
      expect(await backend.loadExercises(), hasLength(1));
      expect(requests, hasLength(1));
    });

    test('eine leere Seite beendet das Nachladen (kein Endlosruf)', () async {
      int n = 0;
      answer = (http.Request r) {
        n++;
        return json(
          r,
          n == 1 ? <Object?>[exRow('a'), exRow('b')] : <Object?>[],
          headers: <String, String>{'content-range': '0-1/5'},
        );
      };
      expect(await backend.loadExercises(), hasLength(2));
      expect(requests, hasLength(2));
    });

    test('Übung vollständig: Beschreibung und Bilder sortiert', () async {
      answer = (http.Request r) => json(r, <Object?>[
        exRow(
          'a',
          images: <Object?>[
            <String, Object?>{
              'id': 'i2',
              'kind': 'other',
              'position': 1,
              'alt_text': ' Seitenansicht ',
            },
            <String, Object?>{
              'id': 'i1',
              'kind': 'start',
              'position': 0,
              'alt_text': null,
            },
          ],
        ),
      ]);
      final ExerciseRecord? e = await backend.loadExercise('a');
      expect(e!.description, 'Auf den Rücken legen.');
      expect(e.images.map((ExerciseImageInfo i) => i.id), <String>['i1', 'i2']);
      expect(e.images.last.altText, 'Seitenansicht');
      expect(e.weightKg, 2.5);
      expect(requests.single.url.queryParameters['id'], 'eq.a');
      expect(
        requests.single.url.queryParameters['select'],
        contains('description'),
      );
    });

    test('unbekannte Übung: null', () async {
      expect(await backend.loadExercise('x'), isNull);
    });

    test('unbekannte Bildlage macht die Zeile unlesbar', () async {
      answer = (http.Request r) => json(r, <Object?>[
        exRow(
          'a',
          images: <Object?>[
            <String, Object?>{'id': 'i', 'kind': 'seite', 'position': 0},
          ],
        ),
      ]);
      await expectLater(
        backend.loadExercise('a'),
        throwsA(
          isA<BackendFailure>().having(
            (BackendFailure f) => f.kind,
            'kind',
            FailureKind.rejected,
          ),
        ),
      );
    });
  });

  group('Anlegen', () {
    test('INSERT nur mit freigegebenen Spalten, nie is_example', () async {
      answer = (http.Request r) => json(r, <Object?>[exRow('e1')], status: 201);
      final ExerciseRecord saved = await backend.createExercise(
        formOf('e1', name: '  Brücke  '),
        'pr1',
      );
      final http.Request r = requests.single;
      expect(r.method, 'POST');
      expect(r.url.path, '/rest/v1/exercises');
      final Map<String, Object?> body =
          jsonDecode(r.body) as Map<String, Object?>;
      expect(body.keys.toSet(), <String>{
        'id',
        'practice_id',
        'name',
        'description',
        'short_instruction',
        'default_sets',
        'default_reps',
        'default_duration_sec',
        'default_weight_kg',
        'pause_sec',
        'materials',
        'locations',
      });
      expect(body['practice_id'], 'pr1');
      expect(body['name'], 'Brücke');
      expect(body.containsKey('is_example'), isFalse);
      expect(body.containsKey('created_at'), isFalse);
      expect(body.containsKey('updated_at'), isFalse);
      expect(saved.updatedAt, isNotNull);
    });

    test('23505 mit gleichem Inhalt: Erfolg ohne zweites INSERT', () async {
      answer = (http.Request r) => r.method == 'POST'
          ? pgError(r, '23505', 'duplicate key', status: 409)
          : json(r, <Object?>[exRow('e1')]);
      final ExerciseRecord saved = await backend.createExercise(
        formOf('e1'),
        'pr1',
      );
      expect(saved.id, 'e1');
      expect(
        requests.where((http.Request r) => r.method == 'POST'),
        hasLength(1),
      );
    });

    test('23505 mit anderem Inhalt: conflict', () async {
      answer = (http.Request r) => r.method == 'POST'
          ? pgError(r, '23505', 'duplicate key', status: 409)
          : json(r, <Object?>[exRow('e1', name: 'Anderes')]);
      await expectLater(
        backend.createExercise(formOf('e1'), 'pr1'),
        throwsA(
          isA<BackendFailure>().having(
            (BackendFailure f) => physioErrorKindOf(f),
            'kind',
            PhysioErrorKind.conflict,
          ),
        ),
      );
    });

    test('23505 mit unsichtbarer fremder Zeile: nicht erlaubt', () async {
      answer = (http.Request r) => r.method == 'POST'
          ? pgError(r, '23505', 'duplicate key', status: 409)
          : json(r, <Object?>[]);
      await expectLater(
        backend.createExercise(formOf('e1'), 'pr1'),
        throwsA(
          isA<BackendFailure>().having(
            (BackendFailure f) => physioErrorKindOf(f),
            'kind',
            PhysioErrorKind.notAllowed,
          ),
        ),
      );
    });

    test('Servertext zu lang: Fehlerart, kein Inhalt im Fehler', () async {
      answer = (http.Request r) =>
          pgError(r, '23514', 'text_too_long', details: 'name');
      try {
        await backend.createExercise(formOf('e1'), 'pr1');
        fail('erwartet');
      } on BackendFailure catch (f) {
        expect(physioErrorKindOf(f), PhysioErrorKind.textTooLong);
        expect(f.toString(), isNot(contains('Brücke')));
      }
    });
  });

  group('Ändern', () {
    test('Konfliktschutz: updated_at als Text, + wird maskiert', () async {
      answer = (http.Request r) => json(r, <Object?>[exRow('e1')]);
      await backend.updateExercise(
        formOf('e1'),
        '2026-12-22T10:00:00.123456+00:00',
      );
      final http.Request r = requests.single;
      expect(r.method, 'PATCH');
      expect(r.url.queryParameters['id'], 'eq.e1');
      expect(
        r.url.queryParameters['updated_at'],
        'eq.2026-12-22T10:00:00.123456+00:00',
      );
      expect(r.url.query, contains('%2B00'));
      final Map<String, Object?> body =
          jsonDecode(r.body) as Map<String, Object?>;
      expect(body.containsKey('id'), isFalse);
      expect(body.containsKey('practice_id'), isFalse);
      expect(body.containsKey('is_example'), isFalse);
      expect(body.containsKey('updated_at'), isFalse);
      expect(body['name'], 'Brücke');
    });

    test('0 Zeilen, gleicher Inhalt: Erfolg (Antwort war verloren)', () async {
      answer = (http.Request r) => r.method == 'PATCH'
          ? json(r, <Object?>[])
          : json(r, <Object?>[
              exRow('e1', updatedAt: '2026-12-22T10:01:00+00:00'),
            ]);
      final ExerciseRecord saved = await backend.updateExercise(
        formOf('e1'),
        '2026-12-22T10:00:00.123456+00:00',
      );
      expect(saved.updatedAt, '2026-12-22T10:01:00+00:00');
      expect(requests, hasLength(2));
    });

    test('0 Zeilen, anderer Inhalt: conflict, nichts überschrieben', () async {
      answer = (http.Request r) => r.method == 'PATCH'
          ? json(r, <Object?>[])
          : json(r, <Object?>[exRow('e1', description: 'Fremde Änderung')]);
      await expectLater(
        backend.updateExercise(formOf('e1'), 'alt'),
        throwsA(
          isA<BackendFailure>().having(
            (BackendFailure f) => physioErrorKindOf(f),
            'kind',
            PhysioErrorKind.conflict,
          ),
        ),
      );
      expect(
        requests.where((http.Request r) => r.method == 'PATCH'),
        hasLength(1),
      );
    });

    test('0 Zeilen und Zeile unsichtbar oder Katalog: nicht erlaubt', () async {
      for (final List<Object?> reload in <List<Object?>>[
        <Object?>[],
        <Object?>[exRow('e1', practice: null)],
      ]) {
        answer = (http.Request r) =>
            r.method == 'PATCH' ? json(r, <Object?>[]) : json(r, reload);
        await expectLater(
          backend.updateExercise(formOf('e1'), 'alt'),
          throwsA(
            isA<BackendFailure>().having(
              (BackendFailure f) => physioErrorKindOf(f),
              'kind',
              PhysioErrorKind.notAllowed,
            ),
          ),
        );
      }
    });
  });

  group('Zuweisung', () {
    test('Ziele: Patienten, Pläne, Phasen, „schon im Plan“', () async {
      answer = (http.Request r) {
        switch (r.url.path) {
          case '/rest/v1/v_patient_list':
            return json(r, <Object?>[
              <String, Object?>{
                'patient_id': 'p1',
                'first_name': 'Jonas',
                'last_name': 'Berg',
                'status': 'active',
                'injury_id': 'i1',
                'injury_label': 'Knie',
              },
              <String, Object?>{
                'patient_id': 'p2',
                'first_name': 'Lea',
                'status': 'invited',
              },
              <String, Object?>{
                'patient_id': 'p3',
                'first_name': 'Max',
                'status': 'active',
                'injury_id': 'i3',
              },
            ]);
          case '/rest/v1/plans':
            return json(r, <Object?>[
              <String, Object?>{
                'id': 'pl1',
                'patient_id': 'p1',
                'injury_id': 'i1',
                'current_phase_id': 'ph2',
                'closed': false,
              },
              <String, Object?>{
                'id': 'pl3',
                'patient_id': 'p3',
                'injury_id': 'i3',
                'current_phase_id': null,
                'closed': false,
              },
            ]);
          case '/rest/v1/phases':
            return json(r, <Object?>[
              <String, Object?>{
                'id': 'ph1',
                'plan_id': 'pl1',
                'position': 0,
                'title': 'Aufbau',
              },
              <String, Object?>{
                'id': 'ph2',
                'plan_id': 'pl1',
                'position': 1,
                'title': 'Belastung',
              },
            ]);
          case '/rest/v1/plan_items':
            return json(r, <Object?>[
              <String, Object?>{'plan_id': 'pl1'},
            ]);
        }
        return json(r, <Object?>[]);
      };
      final List<AssignTarget> t = await backend.loadAssignTargets('e1');
      expect(t.map((AssignTarget x) => x.patientId), <String>[
        'p1',
        'p2',
        'p3',
      ]);
      expect(t[0].isSelectable, isTrue);
      expect(t[0].currentPhaseId, 'ph2');
      expect(t[0].phases.map((AssignPhase p) => p.title), <String>[
        'Aufbau',
        'Belastung',
      ]);
      expect(t[0].alreadyInPlan, isTrue);
      expect(t[0].displayName, contains('Jonas'));
      expect(t[1].block, AssignBlock.noActiveInjury);
      expect(t[2].block, AssignBlock.planWithoutPhase);
      expect(t[2].status, PatientStatus.active);
      final http.Request items = requests.firstWhere(
        (http.Request r) => r.url.path == '/rest/v1/plan_items',
      );
      expect(items.url.queryParameters['exercise_id'], 'eq.e1');
      final http.Request phases = requests.firstWhere(
        (http.Request r) => r.url.path == '/rest/v1/phases',
      );
      expect(phases.url.queryParameters['order'], startsWith('position.asc'));
    });

    test('Ziele: viele Patienten in Teilanfragen', () async {
      answer = (http.Request r) {
        if (r.url.path == '/rest/v1/v_patient_list') {
          return json(r, <Object?>[
            for (int i = 0; i < 95; i++)
              <String, Object?>{
                'patient_id': 'p$i',
                'first_name': 'P$i',
                'status': 'active',
                'injury_id': 'i$i',
              },
          ]);
        }
        return json(r, <Object?>[]);
      };
      final List<AssignTarget> t = await backend.loadAssignTargets('e1');
      expect(t, hasLength(95));
      expect(
        requests.where((http.Request r) => r.url.path == '/rest/v1/plans'),
        hasLength(3),
      );
    });

    AssignRequest request() => const AssignRequest(
      exerciseId: 'e1',
      assignments: <Map<String, Object?>>[
        <String, Object?>{
          'item_id': 'it1',
          'patient_id': 'p1',
          'phase_id': 'ph1',
          'release': 'active',
          'release_on': null,
          'release_with_phase_id': null,
        },
      ],
    );

    test('RPC mit Übung und Liste', () async {
      answer = (http.Request r) => http.Response('', 204, request: r);
      await backend.assignExercise(request());
      final http.Request r = requests.single;
      expect(r.url.path, '/rest/v1/rpc/assign_exercise');
      final Map<String, Object?> body =
          jsonDecode(r.body) as Map<String, Object?>;
      expect(body['p_exercise_id'], 'e1');
      expect((body['p_assignments']! as List<Object?>).single, isA<Map>());
    });

    test(
      'Fehler je Patient aus dem DETAIL, Meldung nur der erste Code',
      () async {
        answer = (http.Request r) => pgError(
          r,
          'P0001',
          'plan_closed',
          details:
              '[{"patient_id":"p1","code":"plan_closed"},'
              '{"patient_id":"p2","code":"foreign_id"}]',
        );
        try {
          await backend.assignExercise(request());
          fail('erwartet');
        } on AssignFailure catch (f) {
          expect(f.patientErrors, const <AssignPatientError>[
            AssignPatientError('p1', 'plan_closed'),
            AssignPatientError('p2', 'foreign_id'),
          ]);
          expect(f.message, 'plan_closed');
          expect(physioErrorKindOf(f), PhysioErrorKind.planClosed);
          expect(f.toString(), isNot(contains('foreign_id')));
        }
      },
    );

    test('globaler Fehler ohne Liste bleibt ein BackendFailure', () async {
      answer = (http.Request r) =>
          pgError(r, '42501', 'not_allowed', status: 403);
      try {
        await backend.assignExercise(request());
        fail('erwartet');
      } on BackendFailure catch (f) {
        expect(f, isNot(isA<AssignFailure>()));
        expect(physioErrorKindOf(f), PhysioErrorKind.notAllowed);
      }
    });

    test('unlesbares DETAIL: nur der Code', () async {
      answer = (http.Request r) =>
          pgError(r, 'P0001', 'no_phase', details: 'kein JSON');
      try {
        await backend.assignExercise(request());
        fail('erwartet');
      } on BackendFailure catch (f) {
        expect(f, isNot(isA<AssignFailure>()));
        expect(physioErrorKindOf(f), PhysioErrorKind.noPhase);
      }
    });
  });

  group('Bildzeilen', () {
    const ExerciseImageInfo info = ExerciseImageInfo(
      id: 'i1',
      position: 0,
      kind: ImageKind.start,
      altText: 'Seitenansicht',
    );

    test('anlegen: nur freigegebene Spalten, kein Pfad', () async {
      answer = (http.Request r) => http.Response('', 201, request: r);
      await backend.addExerciseImage('e1', info);
      final http.Request r = requests.single;
      expect(r.url.path, '/rest/v1/exercise_images');
      expect(jsonDecode(r.body), <String, Object?>{
        'id': 'i1',
        'exercise_id': 'e1',
        'kind': 'start',
        'position': 0,
        'alt_text': 'Seitenansicht',
      });
    });

    test(
      'Wiederholung (23505) derselben Übung: Zeile bekommt die Werte',
      () async {
        answer = (http.Request r) {
          if (r.method == 'POST') {
            return pgError(r, '23505', 'duplicate key', status: 409);
          }
          if (r.method == 'GET') {
            return json(r, <Object?>[
              <String, Object?>{'id': 'i1', 'exercise_id': 'e1'},
            ]);
          }
          return json(r, <Object?>[
            <String, Object?>{'id': 'i1'},
          ]);
        };
        await backend.addExerciseImage('e1', info);
        expect(requests.map((http.Request r) => r.method), <String>[
          'POST',
          'GET',
          'PATCH',
        ]);
      },
    );

    test('23505 bei Zeile einer anderen Übung: nicht erlaubt', () async {
      answer = (http.Request r) {
        if (r.method == 'POST') {
          return pgError(r, '23505', 'duplicate key', status: 409);
        }
        return json(r, <Object?>[
          <String, Object?>{'id': 'i1', 'exercise_id': 'andere'},
        ]);
      };
      await expectLater(
        backend.addExerciseImage('e1', info),
        throwsA(isA<BackendFailure>()),
      );
      expect(requests.where((http.Request r) => r.method == 'PATCH'), isEmpty);
    });

    test('mehr als vier: image_limit', () async {
      answer = (http.Request r) => pgError(r, 'P0001', 'image_limit');
      try {
        await backend.addExerciseImage('e1', info);
        fail('erwartet');
      } on BackendFailure catch (f) {
        expect(physioErrorKindOf(f), PhysioErrorKind.imageLimit);
      }
    });

    test(
      'ändern: nur Lage, Reihenfolge, Beschreibung; 0 Zeilen: nicht erlaubt',
      () async {
        answer = (http.Request r) => json(r, <Object?>[]);
        await expectLater(
          backend.updateExerciseImage(info),
          throwsA(isA<BackendFailure>()),
        );
        final http.Request r = requests.single;
        expect(r.method, 'PATCH');
        expect(r.url.queryParameters['id'], 'eq.i1');
        expect(jsonDecode(r.body), <String, Object?>{
          'kind': 'start',
          'position': 0,
          'alt_text': 'Seitenansicht',
        });
      },
    );

    test(
      'löschen: true mit Zeile, false ohne (Kollege war schneller)',
      () async {
        answer = (http.Request r) => json(r, <Object?>[
          <String, Object?>{'id': 'i1'},
        ]);
        expect(await backend.removeExerciseImage('i1'), isTrue);
        expect(requests.single.method, 'DELETE');
        expect(requests.single.url.queryParameters['id'], 'eq.i1');
        answer = (http.Request r) => json(r, <Object?>[]);
        expect(await backend.removeExerciseImage('i1'), isFalse);
      },
    );
  });

  group('replace_exercise_image (Plan 1.3a)', () {
    const String path = 'pr1/e1/old.jpg';

    test(
      'Aufruf: IDs, Werte; leerer Text bleibt leer, null entfällt',
      () async {
        answer = (http.Request r) => json(r, path);
        final String old = await backend.replaceExerciseImage(
          oldId: 'old',
          newId: 'neu',
          kind: ImageKind.start,
          position: 0,
          altText: '',
        );
        expect(old, path);
        final http.Request r = requests.single;
        expect(r.method, 'POST');
        expect(r.url.path, '/rest/v1/rpc/replace_exercise_image');
        expect(jsonDecode(r.body), <String, Object?>{
          'p_old_id': 'old',
          'p_new_id': 'neu',
          'p_kind': 'start',
          'p_position': 0,
          'p_alt_text': '',
        });
      },
    );

    test('ohne Werte: nur die beiden IDs (alte Werte gelten)', () async {
      answer = (http.Request r) => json(r, path);
      await backend.replaceExerciseImage(oldId: 'old', newId: 'neu');
      expect(jsonDecode(requests.single.body), <String, Object?>{
        'p_old_id': 'old',
        'p_new_id': 'neu',
      });
    });

    test('Antwort ohne Pfad ist nicht lesbar', () async {
      answer = (http.Request r) => json(r, null);
      await expectLater(
        backend.replaceExerciseImage(oldId: 'old', newId: 'neu'),
        throwsA(isA<BackendFailure>()),
      );
    });

    Future<Object> failure(http.Response Function(http.Request r) f) async {
      answer = f;
      try {
        await backend.replaceExerciseImage(oldId: 'old', newId: 'neu');
      } on Object catch (e) {
        return e;
      }
      fail('erwartet');
    }

    test('eindeutig: Datenbankantwort mit SQLSTATE und Code', () async {
      final Object notAllowed = await failure(
        (http.Request r) => pgError(r, '42501', 'not_allowed', status: 403),
      );
      expect(isDefiniteRowFailure(notAllowed, requireCode: true), isTrue);
      expect(isImageIdInUse(notAllowed), isFalse);
      final Object text = await failure(
        (http.Request r) => pgError(
          r,
          '23514',
          'text_too_long',
          details: 'alt_text',
          status: 400,
        ),
      );
      expect(isDefiniteRowFailure(text, requireCode: true), isTrue);
      expect(
        physioErrorKindOf(text as BackendFailure),
        PhysioErrorKind.textTooLong,
      );
    });

    test('id_in_use (23505): Fehler, nie „Wiederholung“', () async {
      final Object e = await failure(
        (http.Request r) => pgError(r, '23505', 'id_in_use', status: 409),
      );
      expect(isImageIdInUse(e), isTrue);
      expect(isDefiniteRowFailure(e, requireCode: true), isTrue);
    });

    test('unklar: 502 und 504 (auch mit HTML), nicht lesbar, Netz', () async {
      for (final int status in <int>[500, 502, 503, 504]) {
        final Object e = await failure(
          (http.Request r) => http.Response(
            '<html>Bad Gateway</html>',
            status,
            headers: const <String, String>{'content-type': 'text/html'},
            request: r,
          ),
        );
        expect(isDefiniteRowFailure(e), isFalse, reason: '$status');
        expect(isDefiniteRowFailure(e, requireCode: true), isFalse);
      }
      // Gateway mit JSON, das wie eine Ablehnung aussieht, aber ohne SQLSTATE.
      final Object gw = await failure(
        (http.Request r) =>
            json(r, <String, Object?>{'message': 'not_allowed'}, status: 502),
      );
      expect(isDefiniteRowFailure(gw, requireCode: true), isFalse);
    });
  });

  group('Dateien der Bilder (Storage)', () {
    final Uint8List bytes = Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF, 0xD9]);

    http.Response storageError(
      http.Request r,
      int status,
      String message, {
      String? error,
    }) => json(r, <String, Object?>{
      'statusCode': '$status',
      'error': error ?? 'error',
      'message': message,
    }, status: status);

    test(
      'Hochladen: Pfad, image/jpeg, ohne Upsert, keine Wiederholung',
      () async {
        answer = (http.Request r) => json(r, <String, Object?>{
          'Key': 'exercise-images/pr1/e1/neu.jpg',
          'Id': 'x',
        });
        await backend.uploadExerciseImageFile('pr1/e1/neu.jpg', bytes);
        final http.Request r = requests.single;
        expect(r.method, 'POST');
        expect(r.url.path, '/storage/v1/object/exercise-images/pr1/e1/neu.jpg');
        expect(r.headers['content-type'], contains('multipart/form-data'));
        // Der Dateiteil trägt den Inhaltstyp.
        expect(
          latin1.decode(r.bodyBytes),
          contains('content-type: image/jpeg'),
        );
        expect(r.headers['x-upsert'], 'false');
        // Private Bilder nie ungeprüft aus dem Browser-Cache (Plan 5).
        expect(
          latin1.decode(r.bodyBytes),
          matches(RegExp(r'name="cacheControl"\s+0\s')),
        );
        expect(latin1.decode(r.bodyBytes), contains(latin1.decode(bytes)));
      },
    );

    test('Fehler: 409 vorhanden, 413, 415, 403, 502', () async {
      Future<BackendFailure> upload(int status, String message) async {
        answer = (http.Request r) => storageError(r, status, message);
        try {
          await backend.uploadExerciseImageFile('pr1/e1/neu.jpg', bytes);
        } on BackendFailure catch (f) {
          return f;
        }
        fail('erwartet');
      }

      final BackendFailure exists = await upload(
        409,
        'The resource already exists',
      );
      expect(exists.hasMessage('storage_exists'), isTrue);
      expect(
        (await upload(
          413,
          'The object exceeded the maximum allowed size',
        )).hasMessage('storage_too_large'),
        isTrue,
      );
      expect(
        (await upload(
          415,
          'mime type image/gif is not supported',
        )).hasMessage('storage_type'),
        isTrue,
      );
      final BackendFailure denied = await upload(
        403,
        'new row violates row-level security policy',
      );
      expect(physioErrorKindOf(denied), PhysioErrorKind.notAllowed);
      final BackendFailure gateway = await upload(502, 'Bad Gateway');
      expect(gateway.kind, FailureKind.server);
      expect(gateway.toString(), isNot(contains('pr1/e1')));
      expect(requests.every((http.Request r) => r.method == 'POST'), isTrue);
      expect(requests, hasLength(5), reason: 'keine verdeckten Wiederholungen');
    });

    test('Löschen: Pfad im Körper', () async {
      answer = (http.Request r) => json(r, <Object?>[]);
      await backend.removeExerciseImageFile('pr1/e1/old.jpg');
      final http.Request r = requests.single;
      expect(r.method, 'DELETE');
      expect(r.url.path, '/storage/v1/object/exercise-images');
      expect(jsonDecode(r.body), <String, Object?>{
        'prefixes': <String>['pr1/e1/old.jpg'],
      });
    });

    test('Laden', () async {
      answer = (http.Request r) => http.Response.bytes(bytes, 200, request: r);
      expect(await backend.downloadExerciseImageFile('pr1/e1/old.jpg'), bytes);
      expect(requests.single.method, 'GET');
      expect(
        requests.single.url.path,
        '/storage/v1/object/exercise-images/pr1/e1/old.jpg',
      );
    });

    test('Auflisten: Ordner, Anlegezeit, in Seiten', () async {
      int calls = 0;
      answer = (http.Request r) {
        calls++;
        return json(r, <Object?>[
          for (int i = 0; i < (calls == 1 ? 100 : 2); i++)
            <String, Object?>{
              'name': 'f$calls-$i.jpg',
              'id': 'id$i',
              'created_at': '2026-12-01T10:00:00.000Z',
              'updated_at': null,
              'last_accessed_at': null,
              'metadata': <String, Object?>{},
            },
        ]);
      };
      final List<StoredImageFile> list = await backend.listExerciseImageFiles(
        'pr1/e1',
      );
      expect(list, hasLength(102));
      expect(list.first.createdAt, DateTime.utc(2026, 12, 1, 10));
      final Map<String, Object?> body =
          jsonDecode(requests.first.body) as Map<String, Object?>;
      expect(body['prefix'], 'pr1/e1');
      expect(
        requests.first.url.path,
        '/storage/v1/object/list/exercise-images',
      );
    });
  });

  group('Storage-Fehler (echter Stack)', () {
    BackendFailure of(String message, String? status, [String? error]) =>
        failureFromStorage(
          StorageException(message, statusCode: status, error: error),
        );

    test('Download fehlender Datei: 400 mit JSON-Körper -> nicht gefunden', () {
      final BackendFailure f = of(
        '{"statusCode":"404","error":"not_found","message":"Object not found"}',
        '400',
      );
      expect(f.hasMessage('storage_not_found'), isTrue);
      expect(f.httpStatus, 404);
      final BackendFailure g = of(
        '{"statusCode":"404","error":"Not Found","message":"pr1/e1/x.jpg"}',
        '400',
      );
      expect(g.hasMessage('storage_not_found'), isTrue);
      expect(g.toString(), isNot(contains('pr1/e1')));
    });

    test('abgelaufenes JWT (403) -> Sitzung abgelaufen', () {
      final BackendFailure f = of('"exp" claim timestamp check failed', '403');
      expect(f.kind, FailureKind.auth);
      expect(f.hasMessage('storage_unauthorized'), isTrue);
    });

    // Download: `noResolveJson`, die Meldung ist der rohe JSON-Körper.
    String raw(Object? status, String error, String message) =>
        jsonEncode(<String, Object?>{
          'statusCode': status,
          'error': error,
          'message': message,
        });

    test('abgelaufenes JWT beim Download: 400 mit maskiertem Rohkörper', () {
      const String body =
          r'{"statusCode":"403","error":"Unauthorized",'
          r'"message":"\"exp\" claim timestamp check failed"}';
      expect(body, contains(r'\"exp\" claim'));
      for (final String status in <String>['400', '403']) {
        final BackendFailure f = of(body, status);
        expect(f.kind, FailureKind.auth, reason: status);
        expect(f.message, 'storage_unauthorized');
        expect(f.toString(), isNot(contains('claim')));
      }
    });

    test('unbrauchbares JWT (kein JWS, falsche Signatur) -> Anmeldefehler', () {
      for (final String m in <String>[
        'Invalid Compact JWS',
        'signature verification failed',
      ]) {
        final BackendFailure f = of(raw('403', 'Unauthorized', m), '400');
        expect(f.kind, FailureKind.auth, reason: m);
        expect(f.message, 'storage_unauthorized');
        expect(of(m, '403').kind, FailureKind.auth, reason: m);
      }
    });

    test('Download ohne Recht: Rohkörper mit 403 bleibt nicht erlaubt', () {
      final BackendFailure f = of(
        raw('403', 'Unauthorized', 'new row violates row-level security'),
        '400',
      );
      expect(f.kind, FailureKind.rejected);
      expect(f.message, 'not_allowed');
    });

    test('Rohkörper mit unbrauchbarem Code wirft nicht', () {
      for (final String body in <String>[
        '{"statusCode":1e400}',
        '{"statusCode":-1e400}',
        '{"statusCode":"99999999999999999999999"}',
        '{"statusCode":200}',
        '{"statusCode":399}',
        '{"statusCode":600}',
        '{"statusCode":[],"error":{},"message":{"a":1}}',
        '{"statusCode":null}',
        '{}',
        '{"statusCode":',
        '{\u0000',
      ]) {
        final BackendFailure f = of(body, '400');
        expect(f.message, 'storage_error', reason: body);
        expect(f.httpStatus, 400, reason: body);
      }
      expect(of('{"statusCode":404.0}', '400').httpStatus, 404);
      expect(of('{"statusCode":599}', '400').httpStatus, 599);
    });

    test('abgelaufenes JWT beim Download über das Storage-Paket', () async {
      answer = (http.Request r) => json(r, <String, Object?>{
        'statusCode': '403',
        'error': 'Unauthorized',
        'message': '"exp" claim timestamp check failed',
      }, status: 400);
      await expectLater(
        backend.downloadExerciseImageFile('pr1/e1/i1.jpg'),
        throwsA(
          isA<BackendFailure>()
              .having((BackendFailure f) => f.kind, 'kind', FailureKind.auth)
              .having(
                (BackendFailure f) => f.message,
                'message',
                'storage_unauthorized',
              ),
        ),
      );
    });

    test('Regression: bereits korrekte Abbildungen bleiben', () {
      expect(of('409 Duplicate', '400').hasMessage('storage_exists'), isTrue);
      expect(
        of(
          'The object exceeded the maximum allowed size',
          '413',
        ).hasMessage('storage_too_large'),
        isTrue,
      );
      final BackendFailure denied = of(
        'new row violates row-level security policy',
        '403',
      );
      expect(denied.hasMessage('not_allowed'), isTrue);
      expect(denied.kind, FailureKind.rejected);
      expect(of('kaputt {', '400').hasMessage('storage_error'), isTrue);
    });
  });

  group('Storage-Fehler', () {
    test('ohne Pfad im Text, mit eigener Fehlerart', () {
      BackendFailure of(String message, String? status, [String? error]) =>
          failureFromStorage(
            StorageException(message, statusCode: status, error: error),
          );
      const String secret = 'pr1/e1/i1.jpg';
      final BackendFailure large = of('The object exceeded $secret', '413');
      final BackendFailure type = of(
        'mime type image/gif is not supported',
        '415',
      );
      final BackendFailure denied = of(
        'new row violates row-level security policy for $secret',
        '403',
      );
      expect(physioErrorKindOf(large), PhysioErrorKind.fileTooLarge);
      expect(physioErrorKindOf(type), PhysioErrorKind.fileTypeNotAllowed);
      expect(physioErrorKindOf(denied), PhysioErrorKind.notAllowed);
      for (final BackendFailure f in <BackendFailure>[large, type, denied]) {
        expect(f.toString(), isNot(contains(secret)));
        expect(f.kind, FailureKind.rejected);
      }
      expect(of('x', '401').kind, FailureKind.auth);
      expect(of('x', null).kind, FailureKind.timeout);
      expect(of('x', '500').kind, FailureKind.server);
    });
  });

  group('Fehlerarten', () {
    BackendFailure f(String message, {String? sqlState}) => BackendFailure(
      FailureKind.rejected,
      sqlState: sqlState,
      message: message,
    );

    test('Codes der Migration 12', () {
      expect(physioErrorKindOf(f('no_phase')), PhysioErrorKind.noPhase);
      expect(physioErrorKindOf(f('image_limit')), PhysioErrorKind.imageLimit);
      expect(
        physioErrorKindOf(f('too_many_materials')),
        PhysioErrorKind.tooManyMaterials,
      );
      expect(
        physioErrorKindOf(f('violates foreign key', sqlState: '23503')),
        PhysioErrorKind.inUse,
      );
      expect(
        physioErrorKindOf(f('invalid_value')),
        PhysioErrorKind.invalidValue,
      );
    });
  });
}
