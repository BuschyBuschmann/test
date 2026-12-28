// Verlorene Patientensitzung und Offline (F2-10e M1, M2, N5) über den echten
// `SupabaseClient` mit HTTP-Attrappe, kein Netz.
//
// M1: Eine Neubindung löscht das alte Auth-Konto. Läuft das Zugangstoken ab,
// antwortet GoTrue auf die Erneuerung mit 400 `refresh_token_not_found`;
// `gotrue` entfernt die Sitzung selbst, die nächste Anfrage geht mit dem
// öffentlichen Schlüssel hinaus und PostgREST lehnt sie mit `42501` ab. Die
// Antwortformen stammen vom lokalen Mini-Stack (GoTrue 2.180, PostgREST 13).
import 'dart:convert';
import 'dart:io';

import 'package:curaone/backend/outbox_sender.dart';
import 'package:curaone/backend/supabase_errors.dart';
import 'package:curaone/backend/supabase_patient_backend.dart';
import 'package:curaone/backend/supabase_physio_backend.dart';
import 'package:curaone/data/account_deleter.dart';
import 'package:curaone/data/data_eraser.dart';
import 'package:curaone/data/framework_cache.dart';
import 'package:curaone/data/framework_repository.dart';
import 'package:curaone/data/key_value_store.dart';
import 'package:curaone/data/outbox_store.dart';
import 'package:curaone/logic/account.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:curaone/logic/physio_error_kind.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../support/patient_client.dart';

const Duration _expired = Duration(hours: -1);
final DateTime _now = DateTime.utc(2026, 12, 28, 9);

OutboxEntry _checkup() => dailyCheckupEntry(
  entryId: 'e1',
  now: _now,
  checkupId: 'c1',
  localDay: '2026-12-28',
  pain: 2,
  wellbeing: 4,
  motivation: 4,
  swelling: 0,
  limitations: 'none',
  mood: 4,
);

class _Eraser implements DataEraser {
  int calls = 0;

  @override
  Future<void> eraseAll() async => calls++;
}

/// Warteschlange, Löschen und Framework über einem echten Client.
class _Rig {
  _Rig(
    this.client, {
    MemoryKeyValueStore? kv,
    Duration requestTimeout = const Duration(seconds: 20),
  }) : kv = kv ?? MemoryKeyValueStore() {
    backend = SupabasePatientBackend(client, requestTimeout: requestTimeout);
    sender = OutboxSender(
      store: StoreOutboxStore(this.kv),
      backend: backend,
      onBindingLost: lost.add,
    );
    marker = StoreDeletionMarkerStore(this.kv);
    deleter = AccountDeleter(
      backend: backend,
      sender: sender,
      marker: marker,
      localErasers: <DataEraser>[eraser],
    );
    frameworks = BackendFrameworkRepository(
      backend: backend,
      cache: StoreFrameworkCache(this.kv),
      clock: () => _now,
    );
    addTearDown(client.dispose);
  }

  final SupabaseClient client;
  final MemoryKeyValueStore kv;
  final List<BindingLostCause> lost = <BindingLostCause>[];
  final _Eraser eraser = _Eraser();
  late final SupabasePatientBackend backend;
  late final OutboxSender sender;
  late final StoreDeletionMarkerStore marker;
  late final AccountDeleter deleter;
  late final BackendFrameworkRepository frameworks;
}

http.Response _reply(http.Request r, int status, Object? body) => http.Response(
  jsonEncode(body),
  status,
  headers: const <String, String>{
    'content-type': 'application/json; charset=utf-8',
    'x-supabase-api-version': '2024-01-01',
  },
  request: r,
);

/// Der Server nach der Neubindung: Konto und Erneuerungstoken gibt es nicht
/// mehr, der öffentliche Schlüssel darf nichts.
class _ReboundServer {
  final List<http.Request> requests = <http.Request>[];

  late final MockClient client = MockClient((http.Request r) async {
    requests.add(r);
    if (r.url.path == '/auth/v1/token') {
      return _reply(r, 400, <String, Object?>{
        'code': 'refresh_token_not_found',
        'message': 'Invalid Refresh Token: Refresh Token Not Found',
      });
    }
    if (r.url.path.startsWith('/storage/')) {
      return _reply(r, 400, <String, Object?>{
        'statusCode': '404',
        'error': 'not_found',
        'message': 'Object not found',
      });
    }
    return _reply(r, 401, <String, Object?>{
      'code': '42501',
      'details': null,
      'hint': null,
      'message': 'permission denied for ${r.url.pathSegments.last}',
    });
  });

  /// Datenanfragen, die trotz fehlender Sitzung hinausgingen.
  Iterable<http.Request> get data =>
      requests.where((http.Request r) => !r.url.path.startsWith('/auth/'));
}

Matcher _failure(FailureKind kind) => throwsA(
  isA<BackendFailure>().having((BackendFailure f) => f.kind, 'kind', kind),
);

/// Wie `package:http` auf iOS und Android einen gescheiterten Aufbau meldet:
/// `ClientException`, die zugleich `SocketException` ist.
class _ClientSocketException extends http.ClientException
    implements SocketException {
  _ClientSocketException(this.cause, Uri uri) : super(cause.message, uri);

  final SocketException cause;

  @override
  InternetAddress? get address => cause.address;

  @override
  OSError? get osError => cause.osError;

  @override
  int? get port => cause.port;

  @override
  String toString() => 'ClientException with $cause, uri=$uri';
}

const SocketException _dns = SocketException(
  "Failed host lookup: 'x.example'",
  osError: OSError('No address associated with hostname', 7),
);

MockClient _failing(Object Function(http.Request r) error) =>
    MockClient((http.Request r) async => throw error(r));

void main() {
  group('M1: Konto nach Neubindung gelöscht, Token abgelaufen', () {
    late _ReboundServer server;
    late _Rig r;

    setUp(() async {
      server = _ReboundServer();
      r = _Rig(await patientClient(server.client, validFor: _expired));
    });

    test('erste Anfrage scheitert an der Erneuerung: Anmeldefehler, nie '
        'abgelehnt; gotrue entfernt die Sitzung', () async {
      await expectLater(r.backend.fetchFramework(), _failure(FailureKind.auth));
      expect(r.client.auth.currentSession, isNull);
      // `postgrest` wiederholt den GET selbst: Dieser zweite Versuch geht schon
      // mit dem öffentlichen Schlüssel hinaus und kommt als 42501 zurück.
      expect(
        server.data.single.headers['Authorization'],
        'Bearer $kTestAnonKey',
      );
      server.requests.clear();
      // Folgeanfrage: nicht noch einmal mit dem öffentlichen Schlüssel.
      await expectLater(r.backend.fetchFramework(), _failure(FailureKind.auth));
      expect(server.requests, isEmpty);
      expect(await r.backend.refreshSession(), SessionRefresh.accountGone);
    });

    test('Laden des Plans, auch wiederholt: BindingLostException', () async {
      for (int i = 0; i < 2; i++) {
        await expectLater(
          r.frameworks.load(),
          throwsA(isA<BindingLostException>()),
          reason: 'Versuch ${i + 1}',
        );
      }
    });

    for (final bool sessionAlreadyGone in <bool>[false, true]) {
      test('Warteschlange: nichts verworfen, Bindung gelöst '
          '(Sitzung schon entfernt: $sessionAlreadyGone)', () async {
        if (sessionAlreadyGone) {
          await expectLater(
            r.backend.fetchAccount(),
            _failure(FailureKind.auth),
          );
          expect(r.client.auth.currentSession, isNull);
        }
        await r.sender.enqueue(_checkup());
        final DrainReport rep = await r.sender.drain();
        expect(rep.stop, DrainStop.bindingLost);
        expect(rep.discarded, 0);
        expect(r.lost, <BindingLostCause>[BindingLostCause.other]);
        expect(r.sender.outbox.length, 1);
      });
    }

    test('„Alles löschen“: Sitzung weg, lokal aufgeräumt, Löschung nicht '
        'zugesagt (F2-10g)', () async {
      expect(await r.deleter.run(), DeletionOutcome.deviceDetached);
      expect(r.eraser.calls, 1);
      expect(await r.marker.read(), isNull);
    });

    test('Start mit Merkzeichen requested: aufgeräumt ohne Zusage, der Start '
        'bleibt nicht gesperrt', () async {
      await r.marker.write(DeletionPhase.requested);
      expect(await r.deleter.resumeOnStart(), DeletionResume.deviceDetached);
      expect(await r.marker.read(), isNull);
    });

    test('Bildabruf ohne Sitzung: Anmeldefehler statt „fehlt“', () async {
      await r.client.auth.signOut();
      await expectLater(
        r.backend.downloadExerciseImage('a/b/c.jpg'),
        _failure(FailureKind.auth),
      );
    });
  });

  group('F2-10g: Erneuerung vorübergehend abgelehnt', () {
    const String html = '<html>gesperrt</html>';
    String code(String c) => jsonEncode(<String, Object?>{'code': c});
    final Map<String, (int, String)> cases = <String, (int, String)>{
      '429 JSON': (429, code('over_request_rate_limit')),
      '429 HTML': (429, html),
      '403 HTML': (403, html),
      '401 Invalid API key': (401, '{"message":"Invalid API key"}'),
      '409 conflict': (409, code('conflict')),
      '408': (408, code('request_timeout')),
      '400 Wettlauf': (400, code('refresh_token_already_used')),
      '200 leer': (200, ''),
    };

    http.Response raw(http.Request r, int status, String body) => http.Response(
      body,
      status,
      headers: const <String, String>{'x-supabase-api-version': '2024-01-01'},
      request: r,
    );

    // Alle Fälle nebeneinander: `gotrue` wiederholt je Aufruf rund 10 s lang
    // in echter Zeit.
    test(
      'Sitzung und Warteschlange bleiben, nichts gilt als gelöscht',
      () async {
        await Future.wait(<Future<void>>[
          for (final MapEntry<String, (int, String)> c in cases.entries)
            () async {
              int data = 0;
              final _Rig r = _Rig(
                await patientClient(
                  MockClient((http.Request q) async {
                    if (q.url.path != '/auth/v1/token') data++;
                    return raw(q, c.value.$1, c.value.$2);
                  }),
                  validFor: _expired,
                ),
              );
              await r.sender.enqueue(_checkup());
              final DrainReport rep = await r.sender.drain();
              expect(rep.stop, DrainStop.retryLater, reason: c.key);
              // Zweite Runde: hier galt die Bindung früher als gelöst.
              expect(
                await r.deleter.run(),
                DeletionOutcome.notDeleted,
                reason: c.key,
              );
              expect(await r.marker.read(), isNull, reason: c.key);
              expect(
                await r.deleter.resumeOnStart(),
                DeletionResume.none,
                reason: c.key,
              );
              expect(r.client.auth.currentSession, isNotNull, reason: c.key);
              expect(r.sender.outbox.length, 1, reason: c.key);
              expect(r.lost, isEmpty, reason: c.key);
              expect(r.eraser.calls, 0, reason: c.key);
              expect(data, 0, reason: '${c.key}: Datenanfrage ohne Sitzung');
            }(),
        ]);
      },
      timeout: const Timeout(Duration(seconds: 90)),
    );

    test('429 beim Löschen, Neustart mit 429 beim Erneuern: nie '
        'abgeschlossen', () async {
      MockClient limited() =>
          MockClient((http.Request q) async => raw(q, 429, html));
      final _Rig first = _Rig(await patientClient(limited()));
      expect(await first.deleter.run(), DeletionOutcome.unclear);
      final _Rig second = _Rig(
        await patientClient(limited(), validFor: _expired),
        kv: first.kv,
        requestTimeout: const Duration(seconds: 1),
      );
      for (int i = 0; i < 2; i++) {
        expect(await second.deleter.resumeOnStart(), DeletionResume.unknown);
      }
      expect(await second.marker.read(), DeletionPhase.requested);
      expect(second.client.auth.currentSession, isNotNull);
      expect(second.eraser.calls, 0);
    });

    for (final String c in kAccountGoneAuthCodes) {
      test('endgültig ($c): accountGone, Sitzung weg', () async {
        final _Rig r = _Rig(
          await patientClient(
            MockClient((http.Request q) async => raw(q, 400, code(c))),
            validFor: _expired,
          ),
        );
        expect(await r.backend.refreshSession(), SessionRefresh.accountGone);
        expect(r.client.auth.currentSession, isNull);
      });
    }

    test('endgültig, aber ohne API-Version (gotrue liest keinen Code): die '
        'verworfene Sitzung zählt (MINOR 3)', () async {
      final _Rig r = _Rig(
        await patientClient(
          MockClient(
            (http.Request q) async =>
                http.Response(code('refresh_token_not_found'), 400, request: q),
          ),
          validFor: _expired,
        ),
      );
      expect(await r.backend.refreshSession(), SessionRefresh.accountGone);
      expect(r.client.auth.currentSession, isNull);
    });
  });

  test('M1: Sitzung verschwindet während der Anfrage: 42501 des öffentlichen '
      'Schlüssels ist ein Anmeldefehler', () async {
    late final SupabaseClient client;
    client = await patientClient(
      MockClient((http.Request r) async {
        await client.auth.signOut();
        return _reply(r, 401, <String, Object?>{
          'code': '42501',
          'message': 'permission denied',
        });
      }),
    );
    final _Rig r = _Rig(client);
    await expectLater(r.backend.fetchMannyLook(), _failure(FailureKind.auth));
  });

  test(
    'Gegenprobe: 42501 mit gültiger Sitzung bleibt eine Ablehnung',
    () async {
      final _Rig r = _Rig(
        await patientClient(
          MockClient(
            (http.Request r) async => _reply(r, 403, <String, Object?>{
              'code': '42501',
              'message': 'not_allowed',
            }),
          ),
        ),
      );
      await r.sender.enqueue(_checkup());
      final DrainReport rep = await r.sender.drain();
      expect(rep.stop, DrainStop.idle);
      expect(rep.discarded, 1);
      expect(r.lost, isEmpty);
    },
  );

  test('Gegenprobe: Einlösen ohne Sitzung meldet weiter anonym an', () async {
    final SupabaseClient client = SupabaseClient(
      'http://localhost',
      kTestAnonKey,
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient(
        (http.Request r) async => r.url.path == '/auth/v1/signup'
            ? _reply(r, 200, testSessionJson())
            : _reply(r, 200, 'ok'),
      ),
    );
    addTearDown(client.dispose);
    expect(
      await SupabasePatientBackend(client).redeemInvitation('ABCDEFGHJK'),
      RedeemResult.ok,
    );
  });

  group('M2: Verbindungsfehler über den echten Client', () {
    final Map<String, (Object Function(http.Request), FailureKind)> cases =
        <String, (Object Function(http.Request), FailureKind)>{
          'DNS (iOS/Android)': (
            (http.Request r) => _ClientSocketException(_dns, r.url),
            FailureKind.unreachable,
          ),
          'Verbindung abgelehnt': (
            (http.Request r) => _ClientSocketException(
              const SocketException(
                'Connection refused',
                osError: OSError('Connection refused', 111),
              ),
              r.url,
            ),
            FailureKind.unreachable,
          ),
          'Abbruch nach dem Absenden': (
            (http.Request r) =>
                http.ClientException('Connection reset by peer', r.url),
            FailureKind.timeout,
          ),
          'Web, Ursache unbekannt': (
            (http.Request r) => http.ClientException('Failed to fetch', r.url),
            FailureKind.timeout,
          ),
        };

    for (final MapEntry<String, (Object Function(http.Request), FailureKind)> c
        in cases.entries) {
      final (Object Function(http.Request) error, FailureKind kind) = c.value;
      final bool sure = kind == FailureKind.unreachable;

      test('${c.key}: Lesen, Bild und Schreiben → ${kind.name}', () async {
        final _Rig r = _Rig(await patientClient(_failing(error)));
        // Lesen wiederholt `postgrest` selbst (1, 2, 4 s): als RPC (POST)
        // geprüft, die Einordnung ist dieselbe.
        await expectLater(r.backend.fetchMannyLook(), _failure(kind));
        await expectLater(
          r.backend.downloadExerciseImage('a/b/c.jpg'),
          _failure(kind),
        );
        await r.sender.enqueue(_checkup());
        final DrainReport rep = await r.sender.drain();
        expect(rep.stop, DrainStop.retryLater);
        expect(r.sender.outbox.length, 1);
      });

      test('${c.key}: „Alles löschen“ → '
          '${sure ? 'notDeleted, Merkzeichen weg' : 'unclear'}', () async {
        final _Rig r = _Rig(await patientClient(_failing(error)));
        expect(
          await r.deleter.run(),
          sure ? DeletionOutcome.notDeleted : DeletionOutcome.unclear,
        );
        expect(await r.marker.read(), sure ? isNull : DeletionPhase.requested);
        expect(r.eraser.calls, 0);
        // Nächster Start: nur nach einem unklaren Ergebnis zu klären.
        if (sure) {
          expect(await r.deleter.resumeOnStart(), DeletionResume.none);
        }
      });
    }

    test('Lesen (GET) offline: Fehler unreachable trotz Wiederholungen des '
        'Pakets', () async {
      final _Rig r = _Rig(
        await patientClient(
          _failing((http.Request r) => _ClientSocketException(_dns, r.url)),
        ),
      );
      await expectLater(
        r.backend.fetchAccount(),
        _failure(FailureKind.unreachable),
      );
    });

    test('Physio: offline ist „Keine Verbindung“, ein Abbruch nach dem '
        'Absenden bleibt unklar', () async {
      Future<PhysioErrorKind> kindOf(
        Object Function(http.Request r) error,
      ) async {
        final SupabaseClient client = await patientClient(_failing(error));
        addTearDown(client.dispose);
        try {
          await SupabasePhysioBackend(client).regenerateInvitation('p1');
          fail('kein Fehler');
        } on BackendFailure catch (f) {
          return physioErrorKindOf(f);
        }
      }

      expect(
        await kindOf((http.Request r) => _ClientSocketException(_dns, r.url)),
        PhysioErrorKind.offline,
      );
      expect(
        await kindOf(
          (http.Request r) =>
              http.ClientException('Connection reset by peer', r.url),
        ),
        PhysioErrorKind.timeout,
      );
    });

    test('Bild offline: die Meldung nennt den Pfad nicht', () async {
      final _Rig r = _Rig(
        await patientClient(
          _failing((http.Request r) => _ClientSocketException(_dns, r.url)),
        ),
      );
      await expectLater(
        r.backend.downloadExerciseImage('p/geheim.jpg'),
        throwsA(
          isA<BackendFailure>().having(
            (BackendFailure f) => f.message,
            'message',
            isNot(contains('geheim')),
          ),
        ),
      );
    });
  });
}
