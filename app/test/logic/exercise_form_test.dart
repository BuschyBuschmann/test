import 'package:curaone/logic/exercise_form.dart';
import 'package:curaone/logic/exercise_image.dart';
import 'package:curaone/logic/exercise_list.dart';
import 'package:flutter_test/flutter_test.dart';

ExerciseRecord rec({
  String id = 'e1',
  String? practiceId = 'p1',
  String name = 'Kniebeuge',
  String description = 'Aufrecht stehen.',
  List<ExerciseImageInfo> images = const <ExerciseImageInfo>[],
  List<String> materials = const <String>['Stuhl'],
  List<String> locations = const <String>['gym', 'home'],
}) => ExerciseRecord(
  id: id,
  name: name,
  practiceId: practiceId,
  description: description,
  shortInstruction: 'Langsam.',
  sets: 3,
  reps: 12,
  weightKg: 2.5,
  materials: materials,
  locations: locations,
  images: images,
  updatedAt: '2026-12-01T10:00:00.123456+00:00',
);

ExerciseForm filled() =>
    ExerciseForm.initial(newId: () => 'new-1')
        .copyWith(name: 'Brücke', description: 'Auf dem Rücken liegen.');

void main() {
  group('Pflicht und Leerraum', () {
    test('neu: Name und Beschreibung fehlen, jede Meldung nennt ihr Feld', () {
      final ExerciseForm f = ExerciseForm.initial(newId: () => 'x');
      expect(f.issues, const <ExerciseIssue>[
        ExerciseIssue(ExerciseIssueCode.missing, 'name'),
        ExerciseIssue(ExerciseIssueCode.missing, 'description'),
      ]);
      expect(f.isValid, isFalse);
    });
    test(
      'nur Unicode-Leerraum gilt als leer (NBSP, \\v, ZWSP, Zeilenumbruch)',
      () {
        for (final String t in <String>[
          '  ',
          '\u00A0\u00A0',
          '\v',
          '\u200B\n',
        ]) {
          final ExerciseForm f = filled().copyWith(name: t, description: t);
          expect(f.issues.map((ExerciseIssue i) => i.field), <String>[
            'name',
            'description',
          ], reason: t);
        }
      },
    );
    test('gültig mit Pflichtfeldern allein', () {
      expect(filled().isValid, isTrue);
    });
  });

  group('Längen in Codepunkten nach dem Trimmen', () {
    test('Name 100', () {
      expect(filled().copyWith(name: 'x' * 100).isValid, isTrue);
      expect(filled().copyWith(name: 'x' * 101).issues, const <ExerciseIssue>[
        ExerciseIssue(ExerciseIssueCode.tooLong, 'name'),
      ]);
      expect(filled().copyWith(name: '\u00A0${'x' * 100}\v').isValid, isTrue);
      expect(filled().copyWith(name: '😀' * 100).isValid, isTrue);
      expect(filled().copyWith(name: '😀' * 101).isValid, isFalse);
    });
    test('Beschreibung 2000, Kurzanleitung 300', () {
      expect(filled().copyWith(description: 'x' * 2000).isValid, isTrue);
      expect(
        filled().copyWith(description: 'x' * 2001).issues.single.field,
        'description',
      );
      expect(filled().copyWith(shortInstruction: 'x' * 300).isValid, isTrue);
      expect(
        filled().copyWith(shortInstruction: 'x' * 301).issues.single,
        const ExerciseIssue(ExerciseIssueCode.tooLong, 'shortInstruction'),
      );
      // leere Kurzanleitung ist erlaubt
      expect(filled().copyWith(shortInstruction: '  ').isValid, isTrue);
    });
    test('Zähler ab 90 %, negative Restzahl darüber', () {
      expect(exerciseShowsCounter('x' * 89, 100), isFalse);
      expect(exerciseShowsCounter('x' * 90, 100), isTrue);
      expect(
        exerciseShowsCounter('x' * 1800, kExerciseDescriptionMaxLength),
        isTrue,
      );
      expect(exerciseCharsLeft('x' * 112, 100), -12);
      expect(exerciseCharsLeft(null, 100), 100);
    });
  });

  group('Zahlen wie im Plan', () {
    test('leer erlaubt, 0 und negativ nicht, Grenzen', () {
      expect(
        filled()
            .copyWith(
              sets: 3,
              reps: 12,
              durationSec: 30,
              pauseSec: 45,
              weightKg: 2.5,
            )
            .isValid,
        isTrue,
      );
      for (final String field in <String>[
        'sets',
        'reps',
        'durationSec',
        'pauseSec',
      ]) {
        ExerciseForm with0(int? v) => switch (field) {
          'sets' => filled().copyWith(sets: v),
          'reps' => filled().copyWith(reps: v),
          'durationSec' => filled().copyWith(durationSec: v),
          _ => filled().copyWith(pauseSec: v),
        };
        expect(
          with0(0).issues.single,
          ExerciseIssue(ExerciseIssueCode.numberNotPositive, field),
        );
        expect(with0(-1).isValid, isFalse);
        expect(with0(2147483647).isValid, isTrue);
        expect(with0(2147483648).isValid, isFalse);
        expect(with0(null).isValid, isTrue);
      }
      expect(
        filled().copyWith(weightKg: 0.0).issues.single.code,
        ExerciseIssueCode.weightOutOfRange,
      );
      expect(filled().copyWith(weightKg: 9999.99).isValid, isTrue);
      expect(filled().copyWith(weightKg: 10000.0).isValid, isFalse);
      expect(filled().copyWith(weightKg: 0.01).isValid, isTrue);
    });
    test('copyWith: Zahl auf null zurücksetzen, nicht genannt bleibt', () {
      final ExerciseForm f = filled().copyWith(sets: 3);
      expect(f.copyWith(name: 'A').sets, 3);
      expect(f.copyWith(sets: null).sets, isNull);
    });
  });

  group('Material', () {
    test(
      'getrimmt, ohne Leerwerte, ohne Dubletten (Groß-/Kleinschreibung)',
      () {
        ExerciseForm f = filled();
        MaterialAddResult r = f.addMaterial('  Theraband ');
        expect(r.outcome, MaterialAdd.added);
        expect(r.text, 'Theraband');
        f = r.form;
        expect(f.addMaterial('   ').outcome, MaterialAdd.empty);
        expect(f.addMaterial('\u00A0').form.materials, <String>['Theraband']);
        r = f.addMaterial('THERABAND');
        expect(r.outcome, MaterialAdd.duplicate);
        expect(r.text, 'Theraband');
        expect(r.form.materials, <String>['Theraband']);
      },
    );
    test('Reihenfolge bleibt wie eingegeben; Entfernen', () {
      ExerciseForm f = filled();
      f = f
          .addMaterial('Stuhl')
          .form
          .addMaterial('Ball')
          .form
          .addMaterial('Matte')
          .form;
      expect(f.materials, <String>['Stuhl', 'Ball', 'Matte']);
      expect(f.removeMaterial('ball').materials, <String>['Stuhl', 'Matte']);
      expect(f.removeMaterial('Unbekannt').materials.length, 3);
    });
  });

  group('Ort', () {
    test('Mehrfachauswahl in fester Reihenfolge, an und ab', () {
      ExerciseForm f = filled().toggleLocation('gym').toggleLocation('home');
      expect(f.locations, <String>['home', 'gym']);
      f = f.toggleLocation('practice');
      expect(f.locations, <String>['home', 'practice', 'gym']);
      expect(f.toggleLocation('home').locations, <String>['practice', 'gym']);
      expect(f.toggleLocation('mond').locations, f.locations);
      expect(filled().locations, isEmpty);
    });
  });

  group('Payload', () {
    test('Insert: nur erlaubte Spalten, getrimmt, leer als null', () {
      ExerciseForm f = filled().copyWith(
        name: '  Brücke \n',
        shortInstruction: '   ',
        sets: 3,
        weightKg: 1.5,
      );
      f = f.addMaterial(' Matte ').form.toggleLocation('home');
      final Map<String, Object?> p = f.toInsertPayload('prac-1');
      expect(p, <String, Object?>{
        'id': 'new-1',
        'practice_id': 'prac-1',
        'name': 'Brücke',
        'description': 'Auf dem Rücken liegen.',
        'short_instruction': null,
        'default_sets': 3,
        'default_reps': null,
        'default_duration_sec': null,
        'default_weight_kg': 1.5,
        'pause_sec': null,
        'materials': <String>['Matte'],
        'locations': <String>['home'],
      });
      expect(p.containsKey('is_example'), isFalse);
      expect(p.containsKey('created_at'), isFalse);
      expect(p.containsKey('updated_at'), isFalse);
    });
    test('Update: ohne id, practice_id und Zeitstempel', () {
      final Map<String, Object?> p = filled().toUpdatePayload();
      expect(p.containsKey('id'), isFalse);
      expect(p.containsKey('practice_id'), isFalse);
      expect(p['name'], 'Brücke');
    });
    test('Wiederholung: gleiche ID und gleicher Payload', () {
      final ExerciseForm f = filled();
      expect(f.toInsertPayload('p'), f.toInsertPayload('p'));
      expect(f.copyWith(name: 'Brücke 2').id, f.id);
    });
    test(
      'Bilderzeilen: Position = Index, Bild 1 start, Beschreibung getrimmt',
      () {
        ExerciseForm f = filled();
        f = f.withImages(addImage(addImage(f.images, 'i1'), 'i2'));
        f = f.withImages(setImageAltText(f.images, 'i2', ' Ende '));
        expect(f.imageRowPayloads(), <Map<String, Object?>>[
          <String, Object?>{
            'id': 'i1',
            'exercise_id': 'new-1',
            'kind': 'start',
            'position': 0,
            'alt_text': null,
          },
          <String, Object?>{
            'id': 'i2',
            'exercise_id': 'new-1',
            'kind': 'other',
            'position': 1,
            'alt_text': 'Ende',
          },
        ]);
      },
    );
  });

  group('Bilder im Formular', () {
    test(
      'Alt-Text zu lang meldet das Bild; mehr als 4 Bilder: image_limit',
      () {
        ExerciseForm f = filled();
        f = f.withImages(
          setImageAltText(addImage(f.images, 'i1'), 'i1', 'x' * 201),
        );
        expect(
          f.issues.single,
          const ExerciseIssue(
            ExerciseIssueCode.tooLong,
            'altText',
            imageId: 'i1',
          ),
        );
        final ExerciseForm g = filled().withImages(<ImageDraft>[
          for (int i = 0; i < 5; i++) ImageDraft(id: 'i$i'),
        ]);
        expect(
          g.issues.single,
          const ExerciseIssue(ExerciseIssueCode.imageLimit, 'images'),
        );
      },
    );
    test('imageChanges gegen den geladenen Stand', () {
      final ExerciseForm f = ExerciseForm.fromRecord(
        rec(
          images: const <ExerciseImageInfo>[
            ExerciseImageInfo(id: 'a', position: 0, kind: ImageKind.start),
            ExerciseImageInfo(id: 'b', position: 1),
          ],
        ),
      );
      expect(f.images.map((ImageDraft d) => d.id), <String>['a', 'b']);
      expect(f.imageChanges().isEmpty, isTrue);
      final ExerciseForm g = f.withImages(
        addImage(removeImage(f.images, 'a').drafts, 'n'),
      );
      expect(g.imageChanges().toRemove, <String>['a']);
      expect(g.imageChanges().toUpload.single.id, 'n');
    });
  });

  group('ungespeichert', () {
    test('neu: leer = nicht ungespeichert, Leerraum auch nicht', () {
      final ExerciseForm f = ExerciseForm.initial(newId: () => 'x');
      expect(f.isDirty, isFalse);
      expect(f.copyWith(name: '  \u00A0').isDirty, isFalse);
      expect(f.copyWith(name: 'A').isDirty, isTrue);
      expect(f.toggleLocation('home').isDirty, isTrue);
      expect(f.addMaterial('Ball').form.isDirty, isTrue);
      expect(f.copyWith(sets: 3).isDirty, isTrue);
    });
    test('gewählte, noch nicht hochgeladene Bilder zählen mit', () {
      final ExerciseForm f = ExerciseForm.initial(newId: () => 'x');
      expect(f.withImages(addImage(f.images, 'i')).isDirty, isTrue);
    });
    test(
      'Ändern: unverändert nicht; zurückgeändert nicht; Rand-Leerraum nicht',
      () {
        final ExerciseForm f = ExerciseForm.fromRecord(rec());
        expect(f.isDirty, isFalse);
        expect(f.copyWith(name: 'Kniebeuge ').isDirty, isFalse);
        final ExerciseForm g = f.copyWith(name: 'Anders');
        expect(g.isDirty, isTrue);
        expect(g.copyWith(name: 'Kniebeuge').isDirty, isFalse);
        expect(f.toggleLocation('practice').isDirty, isTrue);
        expect(f.removeMaterial('Stuhl').isDirty, isTrue);
        expect(f.copyWith(weightKg: null).isDirty, isTrue);
      },
    );
    test('Alt-Text und Reihenfolge der Bilder zählen', () {
      final ExerciseForm f = ExerciseForm.fromRecord(
        rec(
          images: const <ExerciseImageInfo>[
            ExerciseImageInfo(id: 'a', position: 0, kind: ImageKind.start),
            ExerciseImageInfo(id: 'b', position: 1),
          ],
        ),
      );
      expect(
        f.withImages(setImageAltText(f.images, 'a', 'Text')).isDirty,
        isTrue,
      );
      expect(f.withImages(moveImage(f.images, 'b', -1)).isDirty, isTrue);
      expect(
        f.withImages(setImageAltText(f.images, 'a', '  ')).isDirty,
        isFalse,
      );
    });
  });

  group('gleicher Inhalt (nach verlorener Antwort)', () {
    test('gleich trotz Rand-Leerraum und Orts-Reihenfolge', () {
      final ExerciseForm f = ExerciseForm.fromRecord(rec());
      expect(
        f
            .copyWith(name: ' Kniebeuge\n')
            .sameContentAs(rec(locations: const <String>['home', 'gym'])),
        isTrue,
      );
    });
    test('verschieden bei Name, Zahl, Material, Ort', () {
      final ExerciseForm f = ExerciseForm.fromRecord(rec());
      expect(f.copyWith(name: 'Anders').sameContentAs(rec()), isFalse);
      expect(f.copyWith(reps: 10).sameContentAs(rec()), isFalse);
      expect(f.addMaterial('Ball').form.sameContentAs(rec()), isFalse);
      expect(f.toggleLocation('practice').sameContentAs(rec()), isFalse);
      expect(f.sameContentAs(rec()), isTrue);
    });
    test('Bilder zählen nicht', () {
      final ExerciseForm f = ExerciseForm.fromRecord(rec());
      expect(
        f.withImages(addImage(f.images, 'n')).sameContentAs(rec()),
        isTrue,
      );
    });
  });

  group('Kopie anlegen', () {
    test('Texte, Vorgaben, Material und Ort übernommen, Name mit „(Kopie)“, neue ID, keine Bilder', () {
      final ExerciseRecord t = ExerciseRecord(
        id: 'cat-1',
        name: 'Kniebeuge am Stuhl',
        description: 'Beschreibung',
        shortInstruction: 'Kurz',
        isExample: true,
        sets: 3,
        reps: 12,
        durationSec: 30,
        weightKg: 5,
        pauseSec: 40,
        materials: const <String>['Stuhl'],
        locations: const <String>['home'],
        images: const <ExerciseImageInfo>[
          ExerciseImageInfo(id: 'x', position: 0),
        ],
      );
      final ExerciseForm f = ExerciseForm.copyOf(t, newId: () => 'copy-1');
      expect(f.id, 'copy-1');
      expect(f.name, 'Kniebeuge am Stuhl (Kopie)');
      expect(f.copiedFromName, 'Kniebeuge am Stuhl');
      expect(f.isCopy, isTrue);
      expect(f.isEdit, isFalse);
      expect(f.description, 'Beschreibung');
      expect(f.shortInstruction, 'Kurz');
      expect(
        <Object?>[f.sets, f.reps, f.durationSec, f.weightKg, f.pauseSec],
        <Object?>[3, 12, 30, 5.0, 40],
      );
      expect(f.materials, <String>['Stuhl']);
      expect(f.locations, <String>['home']);
      expect(f.images, isEmpty);
      expect(f.isValid, isTrue);
      final Map<String, Object?> p = f.toInsertPayload('prac');
      expect(p['id'], 'copy-1');
      expect(p.containsKey('is_example'), isFalse);
      // unveränderte Kopie: nichts Getipptes geht verloren
      expect(f.isDirty, isFalse);
      expect(f.copyWith(name: 'Neu').isDirty, isTrue);
    });
    test(
      'Namensbau ersetzbar; zu langer Name wird gemeldet, nicht gekürzt',
      () {
        final ExerciseRecord t = rec(practiceId: null, name: 'x' * 98);
        final ExerciseForm f = ExerciseForm.copyOf(t, newId: () => 'c');
        expect(f.name, '${'x' * 98} (Kopie)');
        expect(
          f.issues.single,
          const ExerciseIssue(ExerciseIssueCode.tooLong, 'name'),
        );
        expect(
          ExerciseForm.copyOf(
            rec(),
            newId: () => 'c',
            nameBuilder: (String n) => 'Kopie: $n',
          ).name,
          'Kopie: Kniebeuge',
        );
      },
    );
  });

  group('Ändern', () {
    test('fromRecord: Felder, ID bleibt, record mit updatedAt als Text', () {
      final ExerciseForm f = ExerciseForm.fromRecord(rec());
      expect(f.isEdit, isTrue);
      expect(f.id, 'e1');
      expect(f.record!.updatedAt, '2026-12-01T10:00:00.123456+00:00');
      expect(f.locations, <String>['home', 'gym']);
      expect(f.shortInstruction, 'Langsam.');
    });
    test(
      'unbekannte Orte und Material-Dubletten im Datensatz werden bereinigt',
      () {
        final ExerciseForm f = ExerciseForm.fromRecord(
          rec(
            materials: const <String>['Ball', ' ball ', ''],
            locations: const <String>['mond', 'gym'],
          ),
        );
        expect(f.materials, <String>['Ball']);
        expect(f.locations, <String>['gym']);
      },
    );
    test('toString ohne Text', () {
      expect(filled().toString(), 'ExerciseForm(new-1)');
      expect(rec().toString(), 'ExerciseRecord(e1)');
    });
  });
}
