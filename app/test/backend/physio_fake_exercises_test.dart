// `PhysioFakeBackend`: Übungen, Bildzeilen und `assign_exercise` mit denselben
// Semantiken wie Migration 12 (Plan F2-9, 1.2, 1.3, 2): Grenzen, Fehlercodes,
// alles oder nichts, Wiederholung je Element, fremder Patient allgemein,
// `updated_at` wächst immer, Katalog nur lesen.
import 'dart:typed_data';

import 'package:curaone/backend/physio_backend.dart';
import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/exercise_assignment.dart';
import 'package:curaone/logic/exercise_form.dart';
import 'package:curaone/logic/exercise_image.dart';
import 'package:curaone/logic/exercise_list.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/physio_error_kind.dart';
import 'package:flutter_test/flutter_test.dart';

import '../physio/physio_test_support.dart';

void main() {
  late PhysioFakeBackend fake;

  setUp(() async {
    fake = standardFake();
    await fake.signIn(
      PhysioFakeBackend.annaEmail,
      PhysioFakeBackend.demoPassword,
    );
    fake.plans['plan-pat-mia']!
      ..phases = const <Phase>[
        Phase(id: 'mia-1', position: 0, title: 'Start', plannedWeeks: 2),
        Phase(id: 'mia-2', position: 1, title: 'Weiter', plannedWeeks: 2),
      ]
      ..currentPhaseId = 'mia-1';
  });

  ExerciseForm form(
    String id, {
    String name = 'Übung',
    String description = 'Beschreibung',
    int? sets,
    double? weight,
    List<String> materials = const <String>[],
  }) {
    ExerciseForm f = ExerciseForm.initial(newId: () => id).copyWith(
      name: name,
      description: description,
      sets: sets,
      weightKg: weight,
    );
    for (final String m in materials) {
      f = f.addMaterial(m).form;
    }
    return f;
  }

  Future<PhysioErrorKind?> kindOf(Future<Object?> call) async {
    try {
      await call;
      return null;
    } on BackendFailure catch (f) {
      return physioErrorKindOf(f);
    }
  }

  Map<String, Object?> el(
    String item,
    String patient,
    String phase, {
    String release = 'active',
    String? on,
    String? with_,
    Map<String, Object?> extra = const <String, Object?>{},
  }) => <String, Object?>{
    'item_id': item,
    'patient_id': patient,
    'phase_id': phase,
    'release': release,
    'release_on': on,
    'release_with_phase_id': with_,
    ...extra,
  };

  AssignRequest req(String ex, List<Map<String, Object?>> list) =>
      AssignRequest(exerciseId: ex, assignments: list);

  group('Übung anlegen und ändern', () {
    test('Grenzen: 100 / 2000 / 300 Zeichen, Leerraum, Material', () async {
      Future<PhysioErrorKind?> create(ExerciseForm f) =>
          kindOf(fake.createExercise(f, 'practice-1'));
      expect(await create(form('a', name: 'x' * 100)), isNull);
      expect(
        await create(form('b', name: 'x' * 101)),
        PhysioErrorKind.textTooLong,
      );
      expect(
        await create(form('c', description: 'y' * 2001)),
        PhysioErrorKind.textTooLong,
      );
      expect(await create(form('d', description: 'y' * 2000)), isNull);
      expect(
        await create(form('e').copyWith(shortInstruction: 'z' * 301)),
        PhysioErrorKind.textTooLong,
      );
      expect(
        await create(
          form('f', materials: <String>[for (int i = 0; i < 11; i++) 'M$i']),
        ),
        PhysioErrorKind.tooManyMaterials,
      );
      expect(
        await create(form('g', materials: <String>['m' * 41])),
        PhysioErrorKind.textTooLong,
      );
      expect(
        fake.exercises.where(
          (e) => <String>{'b', 'c', 'e', 'f', 'g'}.contains(e.id),
        ),
        isEmpty,
        reason: 'abgelehnte Übungen sind nicht angelegt',
      );
    });

    test('Zahlen: 0 und Gewicht über 9999,99 abgelehnt', () async {
      expect(
        await kindOf(fake.createExercise(form('a', sets: 0), 'practice-1')),
        isNotNull,
      );
      expect(
        await kindOf(
          fake.createExercise(form('b', weight: 10000), 'practice-1'),
        ),
        isNotNull,
      );
      expect(
        await kindOf(
          fake.createExercise(form('c', weight: 9999.99), 'practice-1'),
        ),
        isNull,
      );
    });

    test('nur die eigene Praxis: fremde practice_id wird abgelehnt', () async {
      expect(
        await kindOf(fake.createExercise(form('a'), 'practice-2')),
        PhysioErrorKind.notAllowed,
      );
      expect(fake.exercises.any((e) => e.id == 'a'), isFalse);
    });

    test(
      'gleiche ID, gleicher Inhalt: Erfolg; anderer Inhalt: Konflikt',
      () async {
        final ExerciseRecord first = await fake.createExercise(
          form('a'),
          'practice-1',
        );
        final ExerciseRecord again = await fake.createExercise(
          form('a'),
          'practice-1',
        );
        expect(again.updatedAt, first.updatedAt);
        expect(fake.exercises.where((e) => e.id == 'a'), hasLength(1));
        expect(
          await kindOf(
            fake.createExercise(form('a', name: 'Anders'), 'practice-1'),
          ),
          PhysioErrorKind.conflict,
        );
      },
    );

    test('updated_at wächst auch bei stehender Uhr', () async {
      final ExerciseRecord a = await fake.createExercise(
        form('a'),
        'practice-1',
      );
      final ExerciseRecord b = await fake.updateExercise(
        form('a', name: 'Zwei'),
        a.updatedAt!,
      );
      final ExerciseRecord c = await fake.updateExercise(
        form('a', name: 'Drei'),
        b.updatedAt!,
      );
      expect(
        DateTime.parse(b.updatedAt!).isAfter(DateTime.parse(a.updatedAt!)),
        isTrue,
      );
      expect(
        DateTime.parse(c.updatedAt!).isAfter(DateTime.parse(b.updatedAt!)),
        isTrue,
      );
    });

    test('Ändern mit altem Stand: Konflikt, Katalog nicht änderbar', () async {
      final ExerciseRecord a = await fake.createExercise(
        form('a'),
        'practice-1',
      );
      await fake.updateExercise(form('a', name: 'Zwei'), a.updatedAt!);
      expect(
        await kindOf(
          fake.updateExercise(form('a', name: 'Drei'), a.updatedAt!),
        ),
        PhysioErrorKind.conflict,
      );
      expect(
        await kindOf(fake.updateExercise(form('ex-kniebeuge'), 'x')),
        PhysioErrorKind.notAllowed,
      );
      expect(
        await kindOf(fake.updateExercise(form('ex-nord'), 'x')),
        PhysioErrorKind.notAllowed,
      );
    });

    test('Beschreibung nur Leerraum: invalid_text', () async {
      expect(
        await kindOf(
          fake.createExercise(form('a', description: ' \u00A0 '), 'practice-1'),
        ),
        PhysioErrorKind.invalidText,
      );
    });
  });

  group('Bildzeilen', () {
    setUp(() async {
      await fake.createExercise(form('ex'), 'practice-1');
    });

    ExerciseImageInfo img(String id, int pos, {String? alt}) =>
        ExerciseImageInfo(id: id, position: pos, altText: alt);

    test('höchstens vier je Übung, die eigene ID zählt nicht mit', () async {
      for (int i = 0; i < 4; i++) {
        await fake.addExerciseImage('ex', img('i$i', i));
      }
      expect(
        await kindOf(fake.addExerciseImage('ex', img('i4', 4))),
        PhysioErrorKind.imageLimit,
      );
      await fake.addExerciseImage('ex', img('i3', 3));
      expect(fake.exerciseImages, hasLength(4));
    });

    test('Beschreibung bis 200 Zeichen', () async {
      expect(
        await kindOf(fake.addExerciseImage('ex', img('a', 0, alt: 'x' * 201))),
        PhysioErrorKind.textTooLong,
      );
      expect(
        await kindOf(fake.addExerciseImage('ex', img('b', 0, alt: 'x' * 200))),
        isNull,
      );
    });

    test('Katalog und fremde Praxis: nicht erlaubt', () async {
      expect(
        await kindOf(fake.addExerciseImage('ex-kniebeuge', img('a', 0))),
        PhysioErrorKind.notAllowed,
      );
      expect(
        await kindOf(fake.addExerciseImage('ex-nord', img('a', 0))),
        PhysioErrorKind.notAllowed,
      );
    });

    test('ändern und löschen; Löschen ist wiederholbar', () async {
      await fake.addExerciseImage('ex', img('a', 0));
      await fake.updateExerciseImage(
        const ExerciseImageInfo(id: 'a', position: 2, kind: ImageKind.end),
      );
      expect(fake.exerciseImages['a']!.position, 2);
      expect(
        (await fake.loadExercise('ex'))!.images.single.kind,
        ImageKind.end,
      );
      await fake.removeExerciseImage('a');
      await fake.removeExerciseImage('a');
      expect(fake.exerciseImages, isEmpty);
      expect(
        await kindOf(fake.updateExerciseImage(img('a', 0))),
        PhysioErrorKind.notAllowed,
      );
    });
  });

  group('replace_exercise_image (Plan 1.3a)', () {
    setUp(() async {
      await fake.createExercise(form('ex'), 'practice-1');
    });

    ExerciseImageInfo img(
      String id,
      int pos, {
      String? alt,
      ImageKind kind = ImageKind.other,
    }) => ExerciseImageInfo(id: id, position: pos, altText: alt, kind: kind);

    String pathOf(String id) => exerciseImagePath('practice-1', 'ex', id);

    test(
      'tauscht in einer Zeile, liefert den alten Pfad, auch bei vier',
      () async {
        for (int i = 0; i < 4; i++) {
          await fake.addExerciseImage('ex', img('i$i', i, alt: 'Text $i'));
        }
        final String old = await fake.replaceExerciseImage(
          oldId: 'i1',
          newId: 'n1',
        );
        expect(old, pathOf('i1'));
        expect(fake.exerciseImages.keys.toSet(), <String>{
          'i0',
          'n1',
          'i2',
          'i3',
        });
        // NULL übernimmt die Werte der alten Zeile.
        expect(fake.exerciseImages['n1']!.position, 1);
        expect(fake.exerciseImages['n1']!.altText, 'Text 1');
        // Ein fünftes Bild bleibt unmöglich.
        expect(
          await kindOf(fake.addExerciseImage('ex', img('x', 9))),
          PhysioErrorKind.imageLimit,
        );
      },
    );

    test('Werte: Art, Position, Beschreibung; leer löscht den Text', () async {
      await fake.addExerciseImage(
        'ex',
        img('a', 0, alt: 'alt', kind: ImageKind.start),
      );
      await fake.replaceExerciseImage(
        oldId: 'a',
        newId: 'b',
        kind: ImageKind.end,
        position: 3,
        altText: '',
      );
      final FakeImageRow r = fake.exerciseImages['b']!;
      expect(r.kind, ImageKind.end);
      expect(r.position, 3);
      expect(r.altText, isNull);
    });

    test('Wiederholung: Erfolg ohne Wirkung, Werte werden ignoriert', () async {
      await fake.addExerciseImage('ex', img('a', 0, alt: 'alt'));
      await fake.replaceExerciseImage(oldId: 'a', newId: 'b');
      final String again = await fake.replaceExerciseImage(
        oldId: 'a',
        newId: 'b',
        altText: 'andere Fassung',
        position: 7,
      );
      expect(again, pathOf('a'));
      expect(fake.exerciseImages, hasLength(1));
      expect(fake.exerciseImages['b']!.altText, 'alt');
      expect(fake.exerciseImages['b']!.position, 0);
    });

    test('Fehler: gleiche IDs, Werte, unbekannt, id_in_use', () async {
      await fake.addExerciseImage('ex', img('a', 0));
      await fake.addExerciseImage('ex', img('b', 1));
      expect(
        await kindOf(fake.replaceExerciseImage(oldId: 'a', newId: 'a')),
        PhysioErrorKind.invalidPayload,
      );
      expect(
        await kindOf(
          fake.replaceExerciseImage(oldId: 'a', newId: 'n', position: -1),
        ),
        PhysioErrorKind.invalidValue,
      );
      expect(
        await kindOf(fake.replaceExerciseImage(oldId: 'x', newId: 'y')),
        PhysioErrorKind.notAllowed,
      );
      expect(
        await kindOf(fake.replaceExerciseImage(oldId: 'a', newId: 'b')),
        PhysioErrorKind.unknown,
        reason: 'id_in_use kennt kein eigenes Wort, ist aber SQLSTATE 23505',
      );
      try {
        await fake.replaceExerciseImage(oldId: 'a', newId: 'b');
        fail('erwartet');
      } on BackendFailure catch (f) {
        expect(isImageIdInUse(f), isTrue);
      }
      expect(
        await kindOf(
          fake.replaceExerciseImage(oldId: 'a', newId: 'n', altText: 'x' * 201),
        ),
        PhysioErrorKind.textTooLong,
      );
      expect(fake.exerciseImages.keys.toSet(), <String>{
        'a',
        'b',
      }, reason: 'alles zurück');
    });

    test(
      'fremde Praxis und Katalog: gleiche Antwort wie „unbekannt“',
      () async {
        fake.exerciseImages['kat'] = const FakeImageRow(
          id: 'kat',
          exerciseId: 'ex-kniebeuge',
          kind: ImageKind.other,
          position: 0,
        );
        fake.exerciseImages['nord'] = const FakeImageRow(
          id: 'nord',
          exerciseId: 'ex-nord',
          kind: ImageKind.other,
          position: 0,
        );
        for (final String id in <String>['kat', 'nord', 'unbekannt']) {
          expect(
            await kindOf(fake.replaceExerciseImage(oldId: id, newId: 'n')),
            PhysioErrorKind.notAllowed,
            reason: id,
          );
        }
        expect(fake.exerciseImages.keys.toSet(), <String>{'kat', 'nord'});
      },
    );
  });

  group('Dateien im Bucket (Fake)', () {
    final Uint8List jpeg = Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF, 0xD9]);
    String pathOf(String id, [String ex = 'ex']) =>
        exerciseImagePath('practice-1', ex, id);

    setUp(() async {
      await fake.createExercise(form('ex'), 'practice-1');
    });

    test('hochladen, laden, auflisten, löschen', () async {
      await fake.uploadExerciseImageFile(pathOf('a'), jpeg);
      expect(await fake.downloadExerciseImageFile(pathOf('a')), jpeg);
      final List<StoredImageFile> list = await fake.listExerciseImageFiles(
        'practice-1/ex',
      );
      expect(list.map((StoredImageFile f) => f.name), <String>['a.jpg']);
      await fake.removeExerciseImageFile(pathOf('a'));
      await fake.removeExerciseImageFile(pathOf('a'));
      expect(fake.files, isEmpty);
    });

    Future<String?> uploadFailure(String path, Uint8List bytes) async {
      try {
        await fake.uploadExerciseImageFile(path, bytes);
        return null;
      } on BackendFailure catch (f) {
        return f.message;
      }
    }

    test(
      'Regeln wie die Policies: Typ, Größe, kein Überschreiben, Praxis',
      () async {
        expect(
          await uploadFailure(
            pathOf('a'),
            Uint8List.fromList('GIF89a'.codeUnits),
          ),
          'storage_type',
        );
        expect(
          await uploadFailure(
            pathOf('a'),
            Uint8List(kImageMaxUploadBytes + 1)
              ..setRange(0, 3, <int>[0xFF, 0xD8, 0xFF]),
          ),
          'storage_too_large',
        );
        expect(await uploadFailure(pathOf('a'), jpeg), isNull);
        expect(await uploadFailure(pathOf('a'), jpeg), 'storage_exists');
        expect(
          await uploadFailure('practice-2/ex-nord/a.jpg', jpeg),
          'not_allowed',
        );
        expect(
          await uploadFailure(pathOf('a', 'ex-kniebeuge'), jpeg),
          'not_allowed',
          reason: 'Katalog: nicht schreiben',
        );
        expect(await uploadFailure('kein-pfad.jpg', jpeg), 'not_allowed');
      },
    );
  });

  group('assign_exercise', () {
    setUp(() async {
      await fake.createExercise(form('ex', sets: 4, weight: 2.5), 'practice-1');
    });

    int items(String plan) => fake.plans[plan]!.items
        .where((PlanItem i) => i.exerciseId == 'ex')
        .length;

    test('gültig: Ende der Phase, Version +1, Vorgaben der Übung', () async {
      await fake.assignExercise(
        req('ex', <Map<String, Object?>>[
          el('i1', 'pat-jonas', 'phase-1'),
          el('i2', 'pat-mia', 'mia-2'),
        ]),
      );
      final PlanItem j = fake.plans['plan-pat-jonas']!.items.last;
      expect(j.phaseId, 'phase-1');
      expect(j.sets, 4);
      expect(j.weightKg, 2.5);
      final int maxBefore = fake.plans['plan-pat-jonas']!.items
          .where((PlanItem i) => i.phaseId == 'phase-1' && i.id != 'i1')
          .fold<int>(
            -1,
            (int m, PlanItem i) => i.position > m ? i.position : m,
          );
      expect(j.position, maxBefore + 1);
      expect(fake.plans['plan-pat-jonas']!.version, 2);
      expect(fake.plans['plan-pat-mia']!.version, 2);
      expect(fake.plans['plan-pat-mia']!.items.single.position, 0);
    });

    test('Werte aus dem Element gelten, null heißt „ohne“', () async {
      await fake.assignExercise(
        req('ex', <Map<String, Object?>>[
          el(
            'i1',
            'pat-mia',
            'mia-1',
            extra: <String, Object?>{'sets': 2, 'weight_kg': null, 'reps': 8},
          ),
        ]),
      );
      final PlanItem i = fake.plans['plan-pat-mia']!.items.single;
      expect(i.sets, 2);
      expect(i.reps, 8);
      expect(i.weightKg, isNull);
    });

    test(
      'ein ungültiger Eintrag: nichts bei keinem, Liste je Patient',
      () async {
        try {
          await fake.assignExercise(
            req('ex', <Map<String, Object?>>[
              el('i1', 'pat-jonas', 'phase-1'),
              el('i2', 'pat-mia', 'phase-1'),
            ]),
          );
          fail('erwartet');
        } on AssignFailure catch (f) {
          expect(f.patientErrors, const <AssignPatientError>[
            AssignPatientError('pat-mia', 'foreign_id'),
          ]);
          expect(f.message, 'foreign_id');
          expect(f.sqlState, 'P0001');
        }
        expect(items('plan-pat-jonas'), 0);
        expect(fake.plans['plan-pat-jonas']!.version, 1);
      },
    );

    test(
      'alle fehlerhaften Patienten gesammelt, Priorität je Patient',
      () async {
        fake.plans['plan-pat-mia']!.closed = true;
        try {
          await fake.assignExercise(
            req('ex', <Map<String, Object?>>[
              el('i1', 'pat-jonas', 'phase-1', release: 'prepared'),
              el('i2', 'pat-mia', 'phase-1'),
            ]),
          );
          fail('erwartet');
        } on AssignFailure catch (f) {
          expect(f.patientErrors, const <AssignPatientError>[
            AssignPatientError('pat-jonas', 'invalid_release'),
            AssignPatientError('pat-mia', 'plan_closed'),
          ]);
          expect(f.message, 'invalid_release');
          expect(f.sqlState, '22023');
        }
      },
    );

    test('Plan ohne Phase: no_phase; Patient ohne Plan: plan_closed', () async {
      fake.plans['plan-pat-mia']!.phases = <Phase>[];
      try {
        await fake.assignExercise(
          req('ex', <Map<String, Object?>>[
            el('i1', 'pat-mia', 'x'),
            el('i2', 'pat-ida', 'x'),
          ]),
        );
        fail('erwartet');
      } on AssignFailure catch (f) {
        expect(f.patientErrors, const <AssignPatientError>[
          AssignPatientError('pat-mia', 'no_phase'),
          AssignPatientError('pat-ida', 'plan_closed'),
        ]);
      }
    });

    test(
      'Freischaltung: aktiv ohne Felder, vorbereitet mit genau einem',
      () async {
        Future<List<AssignPatientError>> errors(Map<String, Object?> e) async {
          try {
            await fake.assignExercise(req('ex', <Map<String, Object?>>[e]));
            return const <AssignPatientError>[];
          } on AssignFailure catch (f) {
            return f.patientErrors;
          }
        }

        expect(
          (await errors(el('a', 'pat-mia', 'mia-1', on: '2027-01-01')))
              .single
              .code,
          'invalid_release',
        );
        expect(
          (await errors(el('b', 'pat-mia', 'mia-1', release: 'prepared')))
              .single
              .code,
          'invalid_release',
        );
        expect(
          (await errors(
            el(
              'c',
              'pat-mia',
              'mia-1',
              release: 'prepared',
              on: '2027-01-01',
              with_: 'mia-2',
            ),
          )).single.code,
          'invalid_release',
        );
        expect(
          await errors(
            el('d', 'pat-mia', 'mia-1', release: 'prepared', with_: 'mia-2'),
          ),
          isEmpty,
        );
        expect(
          await errors(
            el('e', 'pat-mia', 'mia-1', release: 'prepared', on: '2027-01-01'),
          ),
          isEmpty,
        );
        expect(
          (await errors(
            el(
              'f',
              'pat-mia',
              'mia-1',
              release: 'prepared',
              with_: 'unbekannt',
            ),
          )).single.code,
          'foreign_id',
        );
      },
    );

    test('Zahlen: 0, Bruch und zu großes Gewicht sind invalid_value', () async {
      for (final Map<String, Object?> extra in <Map<String, Object?>>[
        <String, Object?>{'sets': 0},
        <String, Object?>{'reps': 1.5},
        <String, Object?>{'weight_kg': 10000},
        <String, Object?>{'weight_kg': 0},
      ]) {
        try {
          await fake.assignExercise(
            req('ex', <Map<String, Object?>>[
              el('i${extra.keys.first}', 'pat-mia', 'mia-1', extra: extra),
            ]),
          );
          fail('erwartet für $extra');
        } on AssignFailure catch (f) {
          expect(f.patientErrors.single.code, 'invalid_value');
          expect(f.sqlState, '22023');
        }
      }
    });

    test('fremder Patient: allgemeiner Fehler ohne Liste', () async {
      try {
        await fake.assignExercise(
          req('ex', <Map<String, Object?>>[
            el('i1', 'pat-mia', 'mia-1'),
            el('i2', 'pat-nord', 'x'),
          ]),
        );
        fail('erwartet');
      } on BackendFailure catch (f) {
        expect(f, isNot(isA<AssignFailure>()));
        expect(physioErrorKindOf(f), PhysioErrorKind.notAllowed);
      }
      expect(items('plan-pat-mia'), 0);
    });

    test('fremde oder unbekannte Übung: foreign_id', () async {
      expect(
        await kindOf(
          fake.assignExercise(
            req('ex-nord', <Map<String, Object?>>[
              el('i1', 'pat-mia', 'mia-1'),
            ]),
          ),
        ),
        PhysioErrorKind.foreignId,
      );
      expect(
        await kindOf(
          fake.assignExercise(
            req('gibt-es-nicht', <Map<String, Object?>>[
              el('i1', 'pat-mia', 'mia-1'),
            ]),
          ),
        ),
        PhysioErrorKind.foreignId,
      );
    });

    test('Katalogübung ist zuweisbar', () async {
      await fake.assignExercise(
        req('ex-kniebeuge', <Map<String, Object?>>[
          el('i1', 'pat-mia', 'mia-1'),
        ]),
      );
      expect(fake.plans['plan-pat-mia']!.items.single.sets, 3);
    });

    test(
      'Form: leer, doppelt, unbekannter Schlüssel: invalid_payload',
      () async {
        expect(
          await kindOf(
            fake.assignExercise(req('ex', <Map<String, Object?>>[])),
          ),
          PhysioErrorKind.invalidPayload,
        );
        expect(
          await kindOf(
            fake.assignExercise(
              req('ex', <Map<String, Object?>>[
                el('i1', 'pat-mia', 'mia-1'),
                el('i1', 'pat-jonas', 'phase-1'),
              ]),
            ),
          ),
          PhysioErrorKind.invalidPayload,
        );
        expect(
          await kindOf(
            fake.assignExercise(
              req('ex', <Map<String, Object?>>[
                el('i1', 'pat-mia', 'mia-1', extra: <String, Object?>{'x': 1}),
              ]),
            ),
          ),
          PhysioErrorKind.invalidPayload,
        );
      },
    );

    test(
      'Wiederholung je Element: keine zweite Position, keine Version',
      () async {
        final AssignRequest r = req('ex', <Map<String, Object?>>[
          el('i1', 'pat-mia', 'mia-1'),
        ]);
        await fake.assignExercise(r);
        await fake.assignExercise(r);
        expect(items('plan-pat-mia'), 1);
        expect(fake.plans['plan-pat-mia']!.version, 2);
        // gemischt: nur das neue Element wirkt
        await fake.assignExercise(
          req('ex', <Map<String, Object?>>[
            el('i1', 'pat-mia', 'mia-1'),
            el('i2', 'pat-jonas', 'phase-1'),
          ]),
        );
        expect(items('plan-pat-mia'), 1);
        expect(items('plan-pat-jonas'), 1);
        expect(fake.plans['plan-pat-mia']!.version, 2);
        expect(fake.plans['plan-pat-jonas']!.version, 2);
      },
    );

    test('item_id gehört anderswohin: foreign_id', () async {
      await fake.assignExercise(
        req('ex', <Map<String, Object?>>[el('i1', 'pat-mia', 'mia-1')]),
      );
      expect(
        await kindOf(
          fake.assignExercise(
            req('ex', <Map<String, Object?>>[el('i1', 'pat-jonas', 'phase-1')]),
          ),
        ),
        PhysioErrorKind.foreignId,
      );
      await fake.createExercise(form('ex2'), 'practice-1');
      expect(
        await kindOf(
          fake.assignExercise(
            req('ex2', <Map<String, Object?>>[el('i1', 'pat-mia', 'mia-1')]),
          ),
        ),
        PhysioErrorKind.foreignId,
      );
    });

    test('Ziele: Phasen, aktuelle Phase, „schon im Plan“, Praxis', () async {
      await fake.assignExercise(
        req('ex', <Map<String, Object?>>[el('i1', 'pat-mia', 'mia-1')]),
      );
      final List<AssignTarget> t = await fake.loadAssignTargets('ex');
      expect(
        t.map((AssignTarget x) => x.patientId),
        isNot(contains('pat-nord')),
      );
      final AssignTarget mia = t.firstWhere(
        (AssignTarget x) => x.patientId == 'pat-mia',
      );
      expect(mia.alreadyInPlan, isTrue);
      expect(mia.currentPhase!.title, 'Start');
      expect(mia.phases, hasLength(2));
      final AssignTarget jonas = t.firstWhere(
        (AssignTarget x) => x.patientId == 'pat-jonas',
      );
      expect(jonas.alreadyInPlan, isFalse);
      expect(jonas.currentPhaseId, 'phase-2');
      expect(
        t.firstWhere((AssignTarget x) => x.patientId == 'pat-ida').block,
        AssignBlock.noActiveInjury,
      );
    });
  });

  test('ohne Sitzung: 401, nichts geschrieben', () async {
    await fake.signOut();
    try {
      await fake.createExercise(form('a'), 'practice-1');
      fail('erwartet');
    } on BackendFailure catch (f) {
      expect(f.kind, FailureKind.auth);
    }
    expect(fake.exercises.any((e) => e.id == 'a'), isFalse);
  });
}
