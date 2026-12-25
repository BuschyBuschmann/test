// Titelbilder für Übungsliste und Plan-Katalog (F2-9K1): Titelbild je Übung,
// nur eigene Praxis, einmal laden, Grenze ohne Ladeschleife, Leeren beim
// Abmelden, Tausch, Naht zur Oberfläche.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:curaone/backend/physio_backend.dart';
import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/logic/exercise_image.dart';
import 'package:curaone/logic/exercise_list.dart';
import 'package:curaone/logic/plan_draft.dart' show ExerciseDefaults;
import 'package:curaone/physio/exercises/exercise_thumbnail_host.dart';
import 'package:curaone/physio/exercises/exercise_thumbnails.dart';
import 'package:curaone/physio/state/exercise_thumbnails.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'exercise_edit_controller_test.dart' show kJpeg;
import 'physio_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PhysioFakeBackend fake;
  late PhysioSession s;

  void addRow(
    String id,
    int pos, {
    String exercise = 'ex-band',
    ImageKind kind = ImageKind.other,
  }) {
    fake.exerciseImages[id] = FakeImageRow(
      id: id,
      exerciseId: exercise,
      kind: kind,
      position: pos,
    );
    fake.files[exerciseImagePath('practice-1', exercise, id)] = FakeStoredFile(
      kJpeg,
      fixedClock(),
    );
  }

  setUp(() async {
    fake = standardFake();
    s = await signedInSession(fake);
  });

  test('lädt das Titelbild genau einmal und meldet sich', () async {
    addRow('zwei', 1);
    addRow('titel', 0, kind: ImageKind.start);
    await s.exercises.load();
    final ExerciseThumbnails t = s.thumbnails;
    int calls = 0;
    t.addListener(() => calls++);
    expect(t.lookup('ex-band'), isNull);
    expect(calls, 0, reason: 'im build erlaubt: keine synchrone Meldung');
    expect(t.lookup('ex-band'), isNull);
    await settle();
    expect(calls, 1);
    expect(t.lookup('ex-band'), isA<MemoryImage>());
    expect(fake.calls['downloadExerciseImageFile'], 1);
    expect(
      s.exercises.byId('ex-band')!.titleImagePath,
      'practice-1/ex-band/titel.jpg',
    );
  });

  test(
    'Liste noch nicht geladen (Plan-Editor zuerst): lädt sie einmal',
    () async {
      addRow('titel', 0);
      expect(s.thumbnails.lookup('ex-band'), isNull);
      s.thumbnails.lookup('ex-kniebeuge');
      await settle();
      expect(fake.calls['loadExercises'], 1);
      s.thumbnails.lookup('ex-band');
      await settle();
      expect(s.thumbnails.lookup('ex-band'), isNotNull);
    },
  );

  test('Katalog, ohne Bild, unbekannt: kein Abruf', () async {
    await s.exercises.load();
    expect(s.thumbnails.lookup('ex-kniebeuge'), isNull);
    expect(s.thumbnails.lookup('ex-band'), isNull);
    expect(s.thumbnails.lookup('ex-nord'), isNull);
    await settle();
    expect(fake.calls['downloadExerciseImageFile'], isNull);
  });

  test('Fehler: Rückfall, keine Wiederholung bis zum nächsten Laden der '
      'Liste', () async {
    addRow('titel', 0);
    await s.exercises.load();
    fake.failNext('downloadExerciseImageFile', PhysioFakeBackend.offline);
    s.thumbnails.lookup('ex-band');
    await settle();
    expect(s.thumbnails.lookup('ex-band'), isNull);
    await settle();
    expect(fake.calls['downloadExerciseImageFile'], 1);
    await s.exercises.load();
    s.thumbnails.lookup('ex-band');
    await settle();
    expect(s.thumbnails.lookup('ex-band'), isNotNull);
  });

  test('mehr Bilder als die Grenze: keine Ladeschleife', () async {
    const List<String> all = <String>['ex-band', 'ex-x', 'ex-y'];
    for (final String id in all.skip(1)) {
      fake.exercises.add(
        ExerciseOption(
          id: id,
          name: id,
          practiceId: 'practice-1',
          defaults: ExerciseDefaults(exerciseId: id),
        ),
      );
    }
    for (final String id in all) {
      addRow('t-$id', 0, exercise: id);
    }
    await s.exercises.load();
    final ExerciseThumbnails t = ExerciseThumbnails(s, capacity: 2);
    addTearDown(t.dispose);
    // Wie die Oberfläche: bei jeder Meldung alle Zeilen neu bauen.
    void build() => all.forEach(t.lookup);
    t.addListener(build);
    build();
    for (int i = 0; i < 5; i++) {
      await settle();
    }
    expect(t.length, 2);
    expect(fake.calls['downloadExerciseImageFile'], 3);
  });

  test('Abmelden leert; eine späte Antwort zählt nicht', () async {
    addRow('titel', 0);
    await s.exercises.load();
    final ExerciseThumbnails t = s.thumbnails;
    final Completer<void> gate = fake.hold('downloadExerciseImageFile');
    t.lookup('ex-band');
    await settle();
    await s.signOut();
    gate.complete();
    await settle();
    expect(t.length, 0);
    expect(t.lookup('ex-band'), isNull);
    // Andere Praxis: nichts von vorher.
    await s.signIn(
      PhysioFakeBackend.otherPracticeEmail,
      PhysioFakeBackend.demoPassword,
    );
    await s.exercises.load();
    expect(t.lookup('ex-band'), isNull);
    expect(t.length, 0);
  });

  test('neues Titelbild nach dem Speichern: das neue wird geladen', () async {
    addRow('titel', 0);
    await s.exercises.load();
    s.thumbnails.lookup('ex-band');
    await settle();
    final ImageProvider? before = s.thumbnails.lookup('ex-band');
    addRow('neu', 0, kind: ImageKind.start);
    final ExerciseRecord saved = (await fake.loadExercise('ex-band'))!;
    s.exercises.applySaved(saved);
    s.thumbnails.lookup('ex-band');
    await settle();
    final ImageProvider? after = s.thumbnails.lookup('ex-band');
    expect(after, isNotNull);
    expect(after, isNot(before));
  });

  testWidgets('Naht: die Zeile baut neu, sobald das Bild da ist', (
    WidgetTester tester,
  ) async {
    addRow('titel', 0);
    unawaited(s.exercises.load());
    await tester.pump(const Duration(milliseconds: 1));
    ImageProvider? seen;
    await tester.pumpWidget(
      ExerciseThumbnailHost(
        thumbnails: s.thumbnails,
        child: ThumbnailSight(
          exerciseId: 'ex-band',
          child: Builder(
            builder: (BuildContext context) {
              seen = ExerciseThumbnailScope.imageOf(context, 'ex-band');
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    expect(seen, isNull);
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 1));
    }
    expect(seen, isA<ResizeImage>());
  });

  group('nur sichtbare Zeilen (F2-9K3)', () {
    void addExercises(int n) {
      for (int i = 0; i < n; i++) {
        final String id = 'ex-$i';
        fake.exercises.add(
          ExerciseOption(
            id: id,
            name: 'Übung ${i.toString().padLeft(2, '0')}',
            practiceId: 'practice-1',
            defaults: ExerciseDefaults(exerciseId: id),
          ),
        );
        addRow('t-$id', 0, exercise: id);
      }
    }

    int downloads() => fake.calls['downloadExerciseImageFile'] ?? 0;

    test(
      'ohne Sichtbarkeit wird nichts abgerufen; sichtbar: genau das',
      () async {
        addExercises(3);
        await s.exercises.load();
        final ExerciseThumbnails t = s.thumbnails;
        expect(t.peek('ex-0'), isNull);
        await settle();
        expect(downloads(), 0);
        t.setVisible('ex-1', true);
        await settle();
        expect(downloads(), 1);
        expect(t.peek('ex-1'), isNotNull);
        expect(t.peek('ex-0'), isNull);
      },
    );

    testWidgets('Liste mit 12 Zeilen, 3 sichtbar: Abrufe ≈ sichtbare Zeilen', (
      WidgetTester tester,
    ) async {
      addExercises(12);
      await tester.runAsync(() => s.exercises.load());
      final ScrollController scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(),
            child: ExerciseThumbnailHost(
              thumbnails: s.thumbnails,
              child: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  height: 300,
                  width: 300,
                  child: SingleChildScrollView(
                    controller: scroll,
                    child: Column(
                      children: <Widget>[
                        for (int i = 0; i < 12; i++)
                          ThumbnailSight(
                            key: ValueKey<String>('sight-$i'),
                            exerciseId: 'ex-$i',
                            child: const SizedBox(height: 100),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      for (int i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 1));
      }
      // Zeilen 0 bis 2 sichtbar, Zeile 3 im Vorlauf (96 dp).
      expect(downloads(), inInclusiveRange(3, 4));
      expect(s.thumbnails.peek('ex-8'), isNull);
      final int first = downloads();
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pump();
      await tester.pump();
      for (int i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 1));
      }
      expect(downloads(), inInclusiveRange(first + 3, first + 4));
      expect(downloads(), lessThan(12));
    });

    test(
      'sichtbare Bilder verdrängt die Grenze nicht, unsichtbare schon',
      () async {
        addExercises(4);
        await s.exercises.load();
        final ExerciseThumbnails t = ExerciseThumbnails(s, capacity: 2);
        addTearDown(t.dispose);
        for (int i = 0; i < 3; i++) {
          t.setVisible('ex-$i', true);
        }
        await settle();
        expect(t.length, 3, reason: 'alle drei sichtbar: keins verdrängt');
        t.setVisible('ex-0', false);
        t.setVisible('ex-1', false);
        t.setVisible('ex-3', true);
        await settle();
        expect(t.length, 2);
        expect(t.peek('ex-2'), isNotNull);
        expect(t.peek('ex-3'), isNotNull);
      },
    );

    test(
      'verdrängtes Bild wird beim erneuten Sichtbarwerden neu geholt',
      () async {
        addExercises(2);
        await s.exercises.load();
        final ExerciseThumbnails t = ExerciseThumbnails(s, capacity: 1);
        addTearDown(t.dispose);
        t.setVisible('ex-0', true);
        await settle();
        t.setVisible('ex-0', false);
        t.setVisible('ex-1', true);
        await settle();
        expect(t.peek('ex-0'), isNull);
        expect(downloads(), 2);
        t.setVisible('ex-1', false);
        t.setVisible('ex-0', true);
        await settle();
        expect(t.peek('ex-0'), isNotNull);
        expect(downloads(), 3);
      },
    );

    test('höchstens vier gleichzeitige Abrufe', () async {
      addExercises(6);
      await s.exercises.load();
      final List<Completer<void>> gates = <Completer<void>>[
        for (int i = 0; i < 6; i++) fake.hold('downloadExerciseImageFile'),
      ];
      final ExerciseThumbnails t = s.thumbnails;
      for (int i = 0; i < 6; i++) {
        t.setVisible('ex-$i', true);
      }
      await settle();
      expect(downloads(), kThumbnailParallel);
      expect(kThumbnailParallel, 4);
      for (final Completer<void> g in gates) {
        g.complete();
      }
      await settle();
      expect(downloads(), 6);
      expect(t.length, 6);
    });

    test('Übung einer anderen Praxis in der Liste: kein Abruf', () async {
      await s.exercises.load();
      s.exercises.applySaved(
        const ExerciseRecord(
          id: 'ex-fremd',
          name: 'Fremd',
          practiceId: 'practice-2',
          images: <ExerciseImageInfo>[
            ExerciseImageInfo(id: 'f1', position: 0, kind: ImageKind.start),
          ],
        ),
      );
      expect(s.exercises.byId('ex-fremd'), isNotNull);
      expect(s.thumbnails.lookup('ex-fremd'), isNull);
      s.thumbnails.setVisible('ex-fremd', true);
      await settle();
      expect(downloads(), 0);
      expect(s.thumbnails.peek('ex-fremd'), isNull);
    });

    testWidgets('Abmelden leert den ImageCache auch ohne Titelbilder', (
      WidgetTester tester,
    ) async {
      final ui.Image image = (await tester.runAsync(
        () => decodeImageFromList(
          File('test/fixtures/images/plain.png').readAsBytesSync(),
        ),
      ))!;
      final ImageCache cache = PaintingBinding.instance.imageCache;
      cache.clear();
      cache.putIfAbsent(
        'fremd',
        () => OneFrameImageStreamCompleter(
          SynchronousFuture<ImageInfo>(ImageInfo(image: image)),
        ),
      );
      expect(cache.containsKey('fremd'), isTrue);
      expect(s.thumbnails.length, 0);
      await tester.runAsync(s.signOut);
      expect(cache.containsKey('fremd'), isFalse);
    });

    test(
      'abgelaufene Sitzung: nach erneuter Anmeldung kommt das Bild',
      () async {
        addRow('titel', 0);
        await s.exercises.load();
        final ExerciseThumbnails t = s.thumbnails;
        fake.expireSession();
        await settle();
        expect(s.isSignedIn, isFalse);
        t.setVisible('ex-band', true); // Neubau bei abgelaufener Sitzung
        expect(t.peek('ex-band'), isNull);
        await settle();
        expect(downloads(), 0);
        await s.signIn(s.lastEmail!, PhysioFakeBackend.demoPassword);
        await settle();
        expect(t.peek('ex-band'), isNotNull);
        expect(downloads(), 1, reason: 'einmal, keine Ladeschleife');
      },
    );
  });
}
