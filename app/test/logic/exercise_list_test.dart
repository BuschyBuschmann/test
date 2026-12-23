import 'package:curaone/logic/exercise_image.dart';
import 'package:curaone/logic/exercise_list.dart';
import 'package:flutter_test/flutter_test.dart';

ExerciseRecord ex(
  String id,
  String name, {
  bool practice = true,
  List<String> materials = const <String>[],
  List<String> locations = const <String>[],
  bool image = false,
}) => ExerciseRecord(
  id: id,
  name: name,
  practiceId: practice ? 'p' : null,
  materials: materials,
  locations: locations,
  images: image
      ? <ExerciseImageInfo>[ExerciseImageInfo(id: 'img$id', position: 0)]
      : const <ExerciseImageInfo>[],
);

List<String> ids(List<ExerciseRecord> l) =>
    l.map((ExerciseRecord e) => e.id).toList();

void main() {
  final List<ExerciseRecord> all = <ExerciseRecord>[
    ex(
      '1',
      'Zehenstand',
      materials: <String>['Stufe'],
      locations: <String>['home'],
    ),
    ex('2', 'ärmkreisen', locations: <String>['practice']),
    ex(
      '3',
      'Brücke',
      materials: <String>['Matte'],
      locations: <String>['home', 'gym'],
      image: true,
    ),
    ex(
      '4',
      'Kniebeuge am Stuhl',
      practice: false,
      materials: <String>['Stuhl'],
      locations: <String>['home'],
    ),
    ex('5', 'Ausfallschritt', practice: false, locations: <String>['gym']),
    ex('6', 'Äpfel heben', materials: <String>['Theraband']),
  ];

  test('Gruppen getrennt, jede alphabetisch (ä = a, ohne Großschreibung)', () {
    final ExerciseListView v = buildExerciseList(all);
    expect(ids(v.practice), <String>['6', '2', '3', '1']);
    expect(ids(v.catalog), <String>['5', '4']);
    expect(v.totalCount, 6);
    expect(v.practiceCount, 4);
    expect(v.visibleCount, 6);
    expect(v.emptyReason, ExerciseListEmpty.none);
    expect(v.showsPracticeEmptyRow, isFalse);
  });

  test('gleicher Name: stabil nach ID', () {
    final ExerciseListView v = buildExerciseList(<ExerciseRecord>[
      ex('b', 'Gleich'),
      ex('a', 'gleich'),
    ]);
    expect(ids(v.practice), <String>['a', 'b']);
  });

  test('Quelle: Deine Praxis, Katalog; Zahlen bleiben Gesamtzahlen', () {
    final ExerciseListView p = buildExerciseList(
      all,
      source: ExerciseSource.practice,
    );
    expect(p.catalog, isEmpty);
    expect(p.practice.length, 4);
    expect(p.totalCount, 6);
    final ExerciseListView c = buildExerciseList(
      all,
      source: ExerciseSource.catalog,
    );
    expect(c.practice, isEmpty);
    expect(ids(c.catalog), <String>['5', '4']);
    expect(c.practiceCount, 4);
  });

  group('Suche in Name und Material', () {
    test('Groß-/Kleinschreibung und Akzente egal', () {
      expect(ids(buildExerciseList(all, query: 'BRUCKE').practice), <String>[
        '3',
      ]);
      expect(ids(buildExerciseList(all, query: 'brücke').practice), <String>[
        '3',
      ]);
      expect(
        ids(buildExerciseList(all, query: 'ARMKREISEN').practice),
        <String>['2'],
      );
      expect(foldText('Café Ärger Straße'), 'cafe arger strasse');
    });
    test('trifft Material', () {
      expect(ids(buildExerciseList(all, query: 'theraband').practice), <String>[
        '6',
      ]);
      expect(ids(buildExerciseList(all, query: 'stuhl').catalog), <String>[
        '4',
      ]);
    });
    test('mehrere Wörter: alle müssen vorkommen, über Name und Material', () {
      expect(
        ids(buildExerciseList(all, query: 'brücke matte').practice),
        <String>['3'],
      );
      expect(buildExerciseList(all, query: 'brücke stuhl').visibleCount, 0);
    });
    test('leer oder nur Leerraum: alle', () {
      expect(buildExerciseList(all, query: '  \u00A0').visibleCount, 6);
    });
    test('kein Treffer: Grund Suche', () {
      final ExerciseListView v = buildExerciseList(all, query: 'xyz');
      expect(v.emptyReason, ExerciseListEmpty.noMatchQuery);
      expect(v.totalCount, 6);
    });
  });

  group('Filter', () {
    test('Ort: einer der gewählten genügt', () {
      const ExerciseFilter f = ExerciseFilter(
        locations: <String>{'gym', 'practice'},
      );
      expect(ids(buildExerciseList(all, filter: f).practice), <String>[
        '2',
        '3',
      ]);
      expect(ids(buildExerciseList(all, filter: f).catalog), <String>['5']);
    });
    test('ohne Ort in der Übung fällt sie bei gewähltem Ortsfilter heraus', () {
      expect(
        buildExerciseList(
          all,
          filter: const ExerciseFilter(locations: <String>{'home'}),
        ).practice.any((ExerciseRecord e) => e.id == '6'),
        isFalse,
      );
    });
    test('Bild: mit und ohne', () {
      expect(
        ids(
          buildExerciseList(
            all,
            filter: const ExerciseFilter(image: ExerciseImageFilter.withImage),
          ).practice,
        ),
        <String>['3'],
      );
      expect(
        buildExerciseList(
          all,
          filter: const ExerciseFilter(image: ExerciseImageFilter.withImage),
        ).catalog,
        isEmpty,
      );
      expect(
        buildExerciseList(
          all,
          filter: const ExerciseFilter(image: ExerciseImageFilter.withoutImage),
        ).visibleCount,
        5,
      );
    });
    test('kombiniert mit Suche und Quelle', () {
      final ExerciseListView v = buildExerciseList(
        all,
        source: ExerciseSource.practice,
        query: 'e',
        filter: const ExerciseFilter(locations: <String>{'home'}),
      );
      expect(ids(v.practice), <String>['3', '1']);
    });
    test(
      'Zahl aktiver Filter, Umschalten, Zurücksetzen, Reihenfolge der Orte',
      () {
        ExerciseFilter f = const ExerciseFilter();
        expect(f.isActive, isFalse);
        expect(f.activeCount, 0);
        f = f.toggleLocation('gym').toggleLocation('home');
        expect(f.activeCount, 1);
        expect(f.orderedLocations, <String>['home', 'gym']);
        f = f.withImage(ExerciseImageFilter.withoutImage);
        expect(f.activeCount, 2);
        expect(f.toggleLocation('gym').toggleLocation('home').activeCount, 1);
        expect(f.reset().isActive, isFalse);
      },
    );
    test('kein Treffer durch Filter ohne Suche', () {
      final ExerciseListView v = buildExerciseList(
        all,
        filter: const ExerciseFilter(
          locations: <String>{'practice'},
          image: ExerciseImageFilter.withImage,
        ),
      );
      expect(v.emptyReason, ExerciseListEmpty.noMatchFilter);
    });
    test('Suche hat Vorrang in der Begründung', () {
      final ExerciseListView v = buildExerciseList(
        all,
        query: 'xyz',
        filter: const ExerciseFilter(locations: <String>{'gym'}),
      );
      expect(v.emptyReason, ExerciseListEmpty.noMatchQuery);
    });
  });

  group('leere Zustände', () {
    test('gar keine Übung', () {
      final ExerciseListView v = buildExerciseList(const <ExerciseRecord>[]);
      expect(v.emptyReason, ExerciseListEmpty.noExercises);
      expect(v.totalCount, 0);
      expect(v.showsPracticeEmptyRow, isTrue);
    });
    test('nur Katalog: Zeile „Noch keine eigenen Übungen“ außer bei Quelle Katalog', () {
      final List<ExerciseRecord> cat = <ExerciseRecord>[
        ex('c', 'A', practice: false),
      ];
      expect(buildExerciseList(cat).showsPracticeEmptyRow, isTrue);
      expect(buildExerciseList(cat).emptyReason, ExerciseListEmpty.none);
      expect(
        buildExerciseList(
          cat,
          source: ExerciseSource.catalog,
        ).showsPracticeEmptyRow,
        isFalse,
      );
      expect(
        buildExerciseList(cat, source: ExerciseSource.practice).emptyReason,
        ExerciseListEmpty.noMatchSource,
      );
    });
    test('Zeile „keine eigenen“ hängt nicht an Suche oder Filter', () {
      expect(
        buildExerciseList(all, query: 'xyz').showsPracticeEmptyRow,
        isFalse,
      );
    });
  });

  group('Datensatz', () {
    test('Katalog, Bild, Vorgaben', () {
      expect(ex('1', 'a').isCatalog, isFalse);
      expect(ex('1', 'a', practice: false).isCatalog, isTrue);
      expect(ex('1', 'a').hasNoDefaults, isTrue);
      expect(ex('1', 'a', image: true).titleImage!.id, 'img1');
      expect(
        const ExerciseRecord(id: 'x', name: 'n', sets: 1).hasNoDefaults,
        isFalse,
      );
    });
  });

  group('Material-Vorschläge', () {
    List<ExerciseRecord> recs() => <ExerciseRecord>[
      ex('1', 'a', materials: <String>['Stuhl', 'Theraband', 'Ball']),
      ex('2', 'b', materials: <String>['stuhl', 'Matte']),
      ex(
        '3',
        'c',
        practice: false,
        materials: <String>['Stuhl', 'Theraband', 'Theraband'],
      ),
      ex('4', 'd', materials: <String>['  ', 'Hantel']),
    ];
    test('häufigste zuerst, dann alphabetisch; erste Schreibweise', () {
      expect(materialSuggestions(recs()), <String>[
        'Stuhl',
        'Theraband',
        'Ball',
        'Hantel',
        'Matte',
      ]);
    });
    test('schon gewähltes ausgeschlossen (ohne Beachtung der Schreibung)', () {
      expect(materialSuggestions(recs(), exclude: <String>['STUHL ']), <String>[
        'Theraband',
        'Ball',
        'Hantel',
        'Matte',
      ]);
    });
    test('höchstens 8, ohne Daten leer', () {
      final List<ExerciseRecord> many = <ExerciseRecord>[
        ex(
          '1',
          'a',
          materials: <String>[
            for (int i = 0; i < 12; i++) 'M${i.toString().padLeft(2, '0')}',
          ],
        ),
      ];
      expect(materialSuggestions(many).length, 8);
      expect(materialSuggestions(many, max: 3).length, 3);
      expect(materialSuggestions(const <ExerciseRecord>[]), isEmpty);
    });
  });
}
