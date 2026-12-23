// Ziel „Übungen“ (Plan F2-9, 2 „F2-9b2“; L8-A1): Laden, Fehler und
// „Nochmal versuchen“, Trennung Katalog/Praxis, fremde Praxis unsichtbar,
// Quelle, Suche, Filter, nur die letzte Antwort zählt, Abmelden verwirft.
import 'dart:async';

import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/logic/exercise_form.dart';
import 'package:curaone/logic/exercise_list.dart';
import 'package:curaone/logic/physio_error_kind.dart';
import 'package:curaone/physio/state/exercise_edit_controller.dart';
import 'package:curaone/physio/state/exercise_list_controller.dart';
import 'package:curaone/physio/state/patient_list_controller.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'physio_test_support.dart';

void main() {
  late PhysioFakeBackend fake;
  late PhysioSession s;
  late ExerciseListController c;

  setUp(() async {
    fake = standardFake();
    s = await signedInSession(fake);
    c = ExerciseListController(s);
  });

  test(
    'Laden: Katalog und eigene Praxis getrennt, fremde Praxis nie',
    () async {
      expect(c.state, ListLoadState.initial);
      await c.load();
      expect(c.state, ListLoadState.ready);
      final ExerciseListView v = c.view;
      expect(v.practice.map((ExerciseRecord e) => e.id), <String>['ex-band']);
      expect(
        v.catalog.map((ExerciseRecord e) => e.id),
        containsAll(<String>['ex-kniebeuge', 'ex-wadenheben', 'ex-bruecke']),
      );
      expect(c.byId('ex-nord'), isNull);
      expect(v.totalCount, 4);
      expect(v.practiceCount, 1);
      expect(c.byId('ex-kniebeuge')!.isCatalog, isTrue);
      expect(c.byId('ex-kniebeuge')!.isExample, isTrue);
    },
  );

  test('Fehler beim ersten Laden, „Nochmal versuchen“', () async {
    fake.failNext('loadExercises', PhysioFakeBackend.offline);
    await c.load();
    expect(c.state, ListLoadState.error);
    expect(c.error, PhysioErrorKind.offline);
    expect(c.hasData, isFalse);
    await c.load();
    expect(c.state, ListLoadState.ready);
    expect(c.error, isNull);
  });

  test('Aktualisieren scheitert: die Liste bleibt stehen', () async {
    await c.load();
    fake.failNext('loadExercises', PhysioFakeBackend.timeout);
    await c.load();
    expect(c.state, ListLoadState.ready);
    expect(c.error, PhysioErrorKind.timeout);
    expect(c.records, isNotEmpty);
  });

  test('Quelle, Suche und Filter bleiben beim Aktualisieren', () async {
    await c.load();
    c.setSource(ExerciseSource.practice);
    expect(c.view.catalog, isEmpty);
    c.setSource(ExerciseSource.all);
    c.setQuery('wade');
    expect(c.view.catalog.single.id, 'ex-wadenheben');
    c.setQuery('stuhl');
    expect(c.view.catalog.single.id, 'ex-kniebeuge', reason: 'Material');
    c.setQuery('');
    c.setFilter(const ExerciseFilter(locations: <String>{'practice'}));
    expect(c.view.practice.single.id, 'ex-band');
    await c.load();
    expect(c.filter.isActive, isTrue);
    expect(c.view.practice.single.id, 'ex-band');
  });

  test(
    'eine neu angelegte Übung steht nach dem nächsten Laden in der Liste',
    () async {
      await c.load();
      final ExerciseEditController e = ExerciseEditController(
        s,
        newId: () => 'ex-neu',
      );
      e.update(
        (ExerciseForm f) =>
            f.copyWith(name: 'Neu', description: 'Beschreibung'),
      );
      expect(await e.save(), isTrue);
      expect(c.byId('ex-neu'), isNull);
      await c.load();
      expect(c.byId('ex-neu')!.name, 'Neu');
      expect(c.byId('ex-neu')!.description, isEmpty, reason: 'Liste ohne Text');
      e.dispose();
    },
  );

  test('Fremde Praxis sieht sie nie', () async {
    final PhysioFakeBackend nord = standardFake();
    final PhysioSession other = await signedInSession(
      nord,
      email: PhysioFakeBackend.otherPracticeEmail,
    );
    final ExerciseListController oc = ExerciseListController(other);
    await oc.load();
    expect(oc.byId('ex-band'), isNull);
    expect(oc.byId('ex-nord'), isNotNull);
  });

  test('nur die Antwort des zuletzt gestarteten Ladens zählt', () async {
    final Completer<void> gate = fake.hold('loadExercises');
    final Future<void> first = c.load();
    await settle();
    fake.exercises.removeWhere((e) => e.id == 'ex-band');
    final Future<void> second = c.load();
    await second;
    expect(c.byId('ex-band'), isNull);
    gate.complete();
    await first;
    expect(c.byId('ex-band'), isNull, reason: 'ältere Antwort verworfen');
    expect(c.isLoading, isFalse);
  });

  test(
    'Abmelden verwirft Liste und Einstellungen; späte Antwort kommt nicht an',
    () async {
      await c.load();
      c.setQuery('x');
      final Completer<void> gate = fake.hold('loadExercises');
      final Future<void> pending = c.load();
      await settle();
      await s.signOut();
      expect(c.records, isEmpty);
      expect(c.query, isEmpty);
      expect(c.state, ListLoadState.initial);
      gate.complete();
      await pending;
      expect(c.records, isEmpty);
      expect(c.state, ListLoadState.initial);
    },
  );

  test('gespeicherte Übung wird in die geladene Liste übernommen', () async {
    await c.load();
    final ExerciseEditController e = ExerciseEditController(
      s,
      newId: () => 'ex-x',
    );
    e.update(
      (ExerciseForm f) => f.copyWith(name: 'Zebra', description: 'Text'),
    );
    await e.save();
    c.applySaved(e.savedRecord!);
    expect(c.byId('ex-x')!.name, 'Zebra');
    expect(c.byId('ex-x')!.description, isEmpty);
    expect(c.view.practiceCount, 2);
    e.dispose();
  });
}
