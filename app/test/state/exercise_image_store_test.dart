// Bildspeicher der Patienten-App (F2-9c2): nur Arbeitsspeicher, Zustände,
// Wiederholung beim nächsten Öffnen, Grenze, Leeren mit verspäteten Antworten.
import 'dart:async';
import 'dart:typed_data';

import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/state/exercise_image_store.dart';
import 'package:flutter_test/flutter_test.dart';

ExerciseImageRef ref(String id) =>
    ExerciseImageRef(id: id, path: 'pr/ex/$id.jpg', position: 0);

final Uint8List bytes = Uint8List.fromList(<int>[1, 2, 3]);

void main() {
  late List<String> asked;
  late Future<Uint8List> Function(String path) answer;
  late ExerciseImageStore store;

  setUp(() {
    asked = <String>[];
    answer = (String path) async => bytes;
    store = ExerciseImageStore(
      download: (String path) {
        asked.add(path);
        return answer(path);
      },
      capacity: 2,
    );
    addTearDown(store.dispose);
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('lädt mit dem Pfad, einmal; danach liegt es im Speicher', () async {
    expect(store.phaseOf('a'), ExerciseImagePhase.idle);
    store.request(ref('a'));
    expect(store.phaseOf('a'), ExerciseImagePhase.loading);
    expect(store.providerOf('a'), isNull);
    await settle();
    expect(store.phaseOf('a'), ExerciseImagePhase.ready);
    expect(store.providerOf('a'), isNotNull);
    store.request(ref('a'));
    await settle();
    expect(asked, <String>['pr/ex/a.jpg'], reason: 'kein zweiter Abruf');
  });

  test('offline und Fehler sind verschieden; beides wird beim nächsten '
      'Öffnen erneut versucht', () async {
    answer = (String p) async =>
        throw const BackendFailure(FailureKind.unreachable);
    store.request(ref('a'));
    await settle();
    expect(store.phaseOf('a'), ExerciseImagePhase.offline);

    answer = (String p) async =>
        throw const BackendFailure(FailureKind.rejected, httpStatus: 404);
    store.request(ref('a'));
    await settle();
    expect(store.phaseOf('a'), ExerciseImagePhase.failed);

    answer = (String p) async =>
        throw const BackendFailure(FailureKind.timeout);
    store.retry(ref('a'));
    expect(store.phaseOf('a'), ExerciseImagePhase.loading);
    await settle();
    expect(store.phaseOf('a'), ExerciseImagePhase.offline);

    answer = (String p) async => bytes;
    store.request(ref('a'));
    await settle();
    expect(store.phaseOf('a'), ExerciseImagePhase.ready);
    expect(asked, hasLength(4));
  });

  test('eine leere Antwort gilt als Fehler (kaputte Datei)', () async {
    answer = (String p) async => Uint8List(0);
    store.request(ref('a'));
    await settle();
    expect(store.phaseOf('a'), ExerciseImagePhase.failed);
    expect(store.providerOf('a'), isNull);
  });

  test('begrenzt: das am längsten unbenutzte Bild geht', () async {
    store.request(ref('a'));
    store.request(ref('b'));
    await settle();
    store.request(ref('a')); // a zuletzt benutzt
    store.request(ref('c'));
    await settle();
    expect(store.length, 2);
    expect(store.phaseOf('b'), ExerciseImagePhase.idle);
    expect(store.phaseOf('a'), ExerciseImagePhase.ready);
    expect(store.phaseOf('c'), ExerciseImagePhase.ready);
  });

  test('Leeren (Abmelden, „Alles löschen“): nichts bleibt, eine verspätete '
      'Antwort wird verworfen', () async {
    final Completer<Uint8List> gate = Completer<Uint8List>();
    answer = (String p) => gate.future;
    store.request(ref('a'));
    await store.eraseAll();
    expect(store.length, 0);
    gate.complete(bytes);
    await settle();
    expect(store.length, 0);
    expect(store.phaseOf('a'), ExerciseImagePhase.idle);
    expect(store.providerOf('a'), isNull);
  });

  test('Vorladen wirft nie und wartet nie', () async {
    answer = (String p) async => throw StateError('kaputt');
    store.prefetch(<ExerciseImageRef>[ref('a'), ref('b')]);
    await settle();
    expect(store.phaseOf('a'), ExerciseImagePhase.failed);
    expect(store.phaseOf('b'), ExerciseImagePhase.failed);
  });

  test('Meldungen nennen keinen Pfad', () {
    store.request(ref('a'));
    expect(store.toString(), isNot(contains('pr/ex')));
    expect(ref('a').toString(), isNot(contains('pr/ex')));
  });

  test('Zwischenspeicher ohne Bildfeld bleibt lesbar; Bilder behalten ihren '
      'Pfad im JSON', () {
    final Exercise old = Exercise.fromJson(<String, Object?>{
      'id': 'e',
      'name': 'N',
      'description': 'D',
    });
    expect(old.images, isEmpty);
    expect(old.toJson().containsKey('images'), isFalse);
    final Exercise withImages = Exercise.fromJson(
      old.withImages(<ExerciseImageRef>[ref('a')]).toJson(),
    );
    expect(withImages.images.single, ref('a'));
    expect(titleImageOf(withImages), ref('a'));
    expect(titleImageOf(old), isNull);
  });
}
