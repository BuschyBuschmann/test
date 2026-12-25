// Baukasten-Controller (Plan F2-9, 2 und 3.2 „F2-9b2“; L8-A4 bis A7, A15):
// Speicherfolge Übung, Zuweisung, Bilder; Teilerfolge; Wiederholung ohne
// Dubletten in jedem Schritt; Konflikt; Doppeltipp; späte Antworten;
// Sitzungsablauf; Entwurf nur im Arbeitsspeicher.
import 'dart:async';
import 'dart:typed_data';

import 'package:curaone/backend/physio_backend.dart';
import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/exercise_assignment.dart';
import 'package:curaone/logic/exercise_form.dart';
import 'package:curaone/logic/exercise_image.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/physio_error_kind.dart';
import 'package:curaone/physio/state/exercise_edit_controller.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'physio_test_support.dart';

/// Kleines JPEG (nur Kopf), das die Prüfung von Fake und Controller besteht.
final Uint8List kJpeg = Uint8List.fromList(<int>[
  0xFF, 0xD8, 0xFF, 0xE0, 0, 4, 0, 0, 0xFF, 0xD9, //
]);

/// Bytes der Bilder für Tests: merkt Aufrufe, scheitert auf Wunsch.
class FakeImageFiles implements ExerciseImageFiles {
  final List<String> prepares = <String>[];
  final List<String> rekeys = <String>[];
  final List<String> doneIds = <String>[];
  final Map<String, int> failures = <String, int>{};

  @override
  Future<Uint8List> prepared(ImageDraft draft) async {
    prepares.add(draft.id);
    final int left = failures[draft.id] ?? 0;
    if (left > 0) {
      failures[draft.id] = left - 1;
      throw PhysioFakeBackend.offline;
    }
    return kJpeg;
  }

  @override
  void rekey(String oldId, String newId) => rekeys.add('$oldId>$newId');

  @override
  void uploaded(String id) => doneIds.add(id);
}

void main() {
  late PhysioFakeBackend fake;
  late PhysioSession s;
  late FakeImageFiles files;
  late ExerciseEditController c;
  int ids = 0;

  ExerciseEditController make() =>
      ExerciseEditController(s, newId: () => 'id-${++ids}', imageFiles: files);

  setUp(() async {
    fake = standardFake();
    s = await signedInSession(fake);
    files = FakeImageFiles();
    ids = 0;
    c = make();
    // Mia bekommt eine Phase, damit sie zuweisbar ist.
    fake.plans['plan-pat-mia']!
      ..phases = const <Phase>[
        Phase(id: 'mia-1', position: 0, title: 'Start', plannedWeeks: 2),
      ]
      ..currentPhaseId = 'mia-1';
  });

  void fill({String name = 'Seitliches Beinheben'}) {
    c.update(
      (ExerciseForm f) => f.copyWith(
        name: name,
        description: 'Auf die Seite legen, Bein langsam anheben.',
        sets: 3,
        reps: 12,
      ),
    );
  }

  int exerciseCount() => fake.exercises
      .where((ExerciseOption e) => e.practiceId == 'practice-1')
      .length;

  int itemsOf(String plan, String exerciseId) => fake.plans[plan]!.items
      .where((PlanItem i) => i.exerciseId == exerciseId)
      .length;

  Future<void> selectBoth() async {
    await c.loadTargets();
    c.updateAssignment(
      (ExerciseAssignment a) => a.applySelection(
        c.targets.where(
          (AssignTarget t) =>
              t.patientId == 'pat-jonas' || t.patientId == 'pat-mia',
        ),
      ),
    );
  }

  group('Speichern ohne Zuweisung', () {
    test('legt die Übung der Praxis an, ohne Beispiel-Kennzeichen', () async {
      final int before = exerciseCount();
      fill();
      expect(c.hasUnsavedInput, isTrue);
      expect(await c.save(), isTrue);
      expect(c.saveState, ExerciseSaveState.saved);
      expect(c.exerciseStep, SaveStep.done);
      expect(exerciseCount(), before + 1);
      final ExerciseOption e = fake.exercises.firstWhere(
        (ExerciseOption e) => e.id == c.form.id,
      );
      expect(e.practiceId, 'practice-1');
      expect(e.isExample, isFalse);
      expect(c.savedRecord!.updatedAt, isNotNull);
      expect(c.hasUnsavedInput, isFalse);
    });

    test('Eingabefehler: kein Aufruf, jedes Feld genannt', () async {
      c.update((ExerciseForm f) => f.copyWith(name: '\u00A0 ', sets: 0));
      expect(await c.save(), isFalse);
      expect(c.saveState, ExerciseSaveState.idle);
      expect(
        c.issues.map((ExerciseIssue i) => i.field),
        containsAll(<String>['name', 'description', 'sets']),
      );
      expect(fake.calls['createExercise'], isNull);
      fill();
      expect(c.issues, isEmpty, reason: 'neue Eingabe räumt die Meldungen');
      expect(await c.save(), isTrue);
    });

    test(
      'Doppeltipp: ein Aufruf, Änderungen währenddessen wirkungslos',
      () async {
        fill();
        final Completer<void> gate = fake.hold('createExercise');
        final Future<bool> first = c.save();
        await settle();
        expect(c.isSaving, isTrue);
        expect(c.isBusy, isTrue);
        expect(await c.save(), isFalse);
        c.update((ExerciseForm f) => f.copyWith(name: 'Anderer Name'));
        expect(c.form.name, 'Seitliches Beinheben');
        gate.complete();
        expect(await first, isTrue);
        expect(fake.calls['createExercise'], 1);
      },
    );

    test(
      'verlorene Antwort beim Anlegen: Wiederholung ohne zweite Übung',
      () async {
        final int before = exerciseCount();
        fill();
        fake.failNext(
          'createExercise',
          PhysioFakeBackend.timeout,
          afterEffect: true,
        );
        expect(await c.save(), isFalse);
        expect(c.saveState, ExerciseSaveState.failed);
        expect(c.exerciseStep, SaveStep.failed);
        expect(c.exerciseError, PhysioErrorKind.timeout);
        expect(exerciseCount(), before + 1, reason: 'sie wurde angelegt');
        expect(c.hasUnsavedInput, isTrue);
        expect(await c.save(), isTrue);
        expect(exerciseCount(), before + 1);
        expect(fake.calls['createExercise'], 2);
      },
    );

    test(
      'Fehler vor der Wirkung: Eingaben bleiben, Wiederholung gelingt',
      () async {
        fill();
        fake.failNext('createExercise', PhysioFakeBackend.offline);
        expect(await c.save(), isFalse);
        expect(c.exerciseError, PhysioErrorKind.offline);
        expect(c.form.name, 'Seitliches Beinheben');
        expect(c.savedRecord, isNull);
        expect(await c.save(), isTrue);
      },
    );

    test('Wiederholung nach Fehler: die ID bleibt gleich', () async {
      fill();
      final String id = c.form.id;
      fake.failNext('createExercise', PhysioFakeBackend.offline);
      await c.save();
      await c.save();
      expect(c.savedRecord!.id, id);
    });

    test('Text zu lang (Server): eigene Fehlerart, nichts angelegt', () async {
      fill();
      // Der Server prüft zusätzlich; ein Vorab-Fehler des Fakes simuliert es.
      fake.failNext(
        'createExercise',
        const BackendFailure(
          FailureKind.rejected,
          sqlState: '23514',
          message: 'text_too_long',
        ),
      );
      expect(await c.save(), isFalse);
      expect(c.exerciseError, PhysioErrorKind.textTooLong);
    });
  });

  group('Zuweisung', () {
    test(
      'zwei Patienten in einem Aufruf, Version +1, Ende der Phase',
      () async {
        fill();
        await selectBoth();
        expect(c.assignment.count, 2);
        final int jonasItems = fake.plans['plan-pat-jonas']!.items.length;
        expect(await c.save(), isTrue);
        expect(c.assignStep, SaveStep.done);
        expect(c.assignedCount, 2);
        expect(fake.calls['assignExercise'], 1);
        final FakePlanRow jonas = fake.plans['plan-pat-jonas']!;
        final FakePlanRow mia = fake.plans['plan-pat-mia']!;
        expect(jonas.version, 2);
        expect(mia.version, 2);
        expect(jonas.items.length, jonasItems + 1);
        final PlanItem item = jonas.items.last;
        expect(item.exerciseId, c.form.id);
        expect(item.phaseId, 'phase-2');
        expect(item.release, Release.active);
        expect(item.sets, 3, reason: 'Vorgabe der Übung');
        expect(itemsOf('plan-pat-mia', c.form.id), 1);
        expect(c.assignment.isEmpty, isTrue, reason: 'erledigt');
        await settle();
        expect(
          c.targets.every(
            (AssignTarget t) => t.patientId != 'pat-jonas' || t.alreadyInPlan,
          ),
          isTrue,
          reason: 'Ziele neu geladen: „schon im Plan“',
        );
      },
    );

    test('„Damit anfangen“ nein: vorbereitet mit Datum', () async {
      fill();
      await c.loadTargets();
      c.updateAssignment(
        (ExerciseAssignment a) => a
            .select(
              c.targets.firstWhere(
                (AssignTarget t) => t.patientId == 'pat-jonas',
              ),
            )
            .withStartNow(false)
            .withReleaseKind(AssignReleaseKind.onDate)
            .withReleaseOn(const LocalDay(2027, 1, 5)),
      );
      expect(await c.save(), isTrue);
      final PlanItem item = fake.plans['plan-pat-jonas']!.items.last;
      expect(item.release, Release.prepared);
      expect(item.releaseOn, const LocalDay(2027, 1, 5));
    });

    test(
      'Eingabefehler der Zuweisung: kein Aufruf, auch nicht der Übung',
      () async {
        fill();
        await c.loadTargets();
        c.updateAssignment(
          (ExerciseAssignment a) => a
              .select(
                c.targets.firstWhere(
                  (AssignTarget t) => t.patientId == 'pat-jonas',
                ),
              )
              .withStartNow(false),
        );
        expect(await c.save(), isFalse);
        expect(c.assignIssues.single.code, AssignIssueCode.releaseKindMissing);
        expect(fake.calls['createExercise'], isNull);
        expect(fake.calls['assignExercise'], isNull);
      },
    );

    test(
      'ein Patient lehnt ab: nichts zugewiesen, Übung steht, Grund je Patient',
      () async {
        fill();
        await selectBoth();
        // Zwischen Laden und Speichern wird Mias Plan geschlossen.
        fake.plans['plan-pat-mia']!.closed = true;
        expect(await c.save(), isFalse);
        expect(c.saveState, ExerciseSaveState.failed);
        expect(c.exerciseStep, SaveStep.done);
        expect(c.assignStep, SaveStep.failed);
        expect(c.assignError, PhysioErrorKind.planClosed);
        expect(c.assignPatientErrors, <String, PhysioErrorKind>{
          'pat-mia': PhysioErrorKind.planClosed,
        });
        expect(
          itemsOf('plan-pat-jonas', c.form.id),
          0,
          reason: 'alles oder nichts',
        );
        expect(fake.plans['plan-pat-jonas']!.version, 1);
        expect(c.savedRecord, isNotNull);
        await settle();
        expect(
          c.targets
              .firstWhere((AssignTarget t) => t.patientId == 'pat-mia')
              .isSelectable,
          isFalse,
          reason: 'Ziele neu geladen',
        );
        // Mia abwählen: Wiederholung schickt die Übung nicht noch einmal.
        c.updateAssignment((ExerciseAssignment a) => a.deselect('pat-mia'));
        expect(c.assignPatientErrors, isEmpty);
        expect(await c.save(), isTrue);
        expect(fake.calls['createExercise'], 1);
        expect(itemsOf('plan-pat-jonas', c.form.id), 1);
      },
    );

    test(
      'verlorene Antwort der Zuweisung: Wiederholung ohne Dublette',
      () async {
        fill();
        await selectBoth();
        fake.failNext(
          'assignExercise',
          PhysioFakeBackend.timeout,
          afterEffect: true,
        );
        expect(await c.save(), isFalse);
        expect(c.assignError, PhysioErrorKind.timeout);
        expect(itemsOf('plan-pat-jonas', c.form.id), 1, reason: 'wirkte schon');
        expect(fake.plans['plan-pat-jonas']!.version, 2);
        expect(await c.save(), isTrue);
        expect(itemsOf('plan-pat-jonas', c.form.id), 1);
        expect(itemsOf('plan-pat-mia', c.form.id), 1);
        expect(
          fake.plans['plan-pat-jonas']!.version,
          2,
          reason: 'nicht erhöht',
        );
        expect(fake.plans['plan-pat-mia']!.version, 2);
        expect(fake.calls['createExercise'], 1);
      },
    );

    test(
      'Zuweisung scheitert offline: Übung gespeichert, Bilder nicht begonnen',
      () async {
        fill();
        c.update((ExerciseForm f) => f.withImages(addImage(f.images, 'img-1')));
        await selectBoth();
        fake.failNext('assignExercise', PhysioFakeBackend.offline);
        expect(await c.save(), isFalse);
        expect(c.exerciseStep, SaveStep.done);
        expect(c.assignStep, SaveStep.failed);
        expect(c.assignError, PhysioErrorKind.offline);
        expect(c.imageSteps, isEmpty);
        expect(files.prepares, isEmpty);
        expect(await c.save(), isTrue);
        expect(files.prepares, <String>['img-1']);
      },
    );

    test(
      'Patient wählbar nur mit Plan und Phase; „Zugang gelöscht“ ausgeblendet',
      () async {
        await c.loadTargets();
        expect(
          c.targets.map((AssignTarget t) => t.patientId),
          isNot(contains('pat-eva')),
        );
        expect(
          c.targets.map((AssignTarget t) => t.patientId),
          isNot(contains('pat-nord')),
          reason: 'fremde Praxis',
        );
        expect(
          c.targets
              .firstWhere((AssignTarget t) => t.patientId == 'pat-ida')
              .block,
          AssignBlock.noActiveInjury,
        );
      },
    );
  });

  group('Bilder', () {
    ExerciseImageInfo row(
      String id,
      int pos, [
      ImageKind k = ImageKind.other,
    ]) => ExerciseImageInfo(id: id, position: pos, kind: k);

    String pathOf(String id, [String ex = 'ex-band']) =>
        exerciseImagePath('practice-1', ex, id);

    /// Zeilen und Dateien wie nach einem früheren Speichern.
    void seedImages(List<ExerciseImageInfo> list) {
      for (final ExerciseImageInfo i in list) {
        fake.exerciseImages[i.id] = FakeImageRow(
          id: i.id,
          exerciseId: 'ex-band',
          kind: i.kind,
          position: i.position,
        );
        fake.files[pathOf(i.id)] = FakeStoredFile(kJpeg, fixedClock());
      }
    }

    void replaceDraft(String oldId, String newId) => c.update(
      (ExerciseForm f) => f.withImages(replaceImage(f.images, oldId, newId)),
    );

    test(
      'neue Bilder: Datei, dann Zeile; ein Fehler bricht die anderen nicht ab',
      () async {
        fill();
        c.update((ExerciseForm f) {
          List<ImageDraft> d = addImage(f.images, 'img-a');
          d = addImage(d, 'img-b');
          return f.withImages(d);
        });
        files.failures['img-a'] = 1;
        expect(await c.save(), isFalse);
        expect(c.saveState, ExerciseSaveState.failed);
        expect(c.exerciseStep, SaveStep.done);
        expect(c.imageStep('img-a'), SaveStep.failed);
        expect(c.imageStep('img-b'), SaveStep.done);
        expect(c.imageErrors['img-a'], PhysioErrorKind.offline);
        expect(
          fake.exerciseImages.values.map((FakeImageRow r) => r.id),
          <String>['img-b'],
        );
        expect(c.hasUnsavedInput, isTrue);
        expect(await c.save(), isTrue);
        expect(files.prepares, <String>['img-a', 'img-b', 'img-a']);
        final List<FakeImageRow> rows = fake.exerciseImages.values.toList()
          ..sort(
            (FakeImageRow a, FakeImageRow b) =>
                a.position.compareTo(b.position),
          );
        expect(rows.map((FakeImageRow r) => r.id), <String>['img-a', 'img-b']);
        expect(
          rows.first.kind,
          ImageKind.start,
          reason: 'Bild 1 ist das Titelbild',
        );
        expect(fake.files.keys.toSet(), <String>{
          pathOf('img-a', c.form.id),
          pathOf('img-b', c.form.id),
        });
        expect(c.hasUnsavedInput, isFalse);
      },
    );

    test('Upload ohne Antwort (Datei liegt): Wiederholung nutzt sie', () async {
      fill();
      c.update((ExerciseForm f) => f.withImages(addImage(f.images, 'img-a')));
      fake.failNext(
        'uploadExerciseImageFile',
        PhysioFakeBackend.timeout,
        afterEffect: true,
      );
      expect(await c.save(), isFalse);
      expect(c.imageStep('img-a'), SaveStep.failed);
      expect(fake.files, hasLength(1), reason: 'bei „unklar“ nichts löschen');
      expect(fake.exerciseImages, isEmpty);
      expect(await c.save(), isTrue);
      expect(fake.files, hasLength(1));
      expect(fake.exerciseImages, hasLength(1));
      expect(files.prepares, <String>['img-a', 'img-a']);
    });

    test('Server lehnt die Datei ab (zu groß): Fehler, keine Zeile', () async {
      fill();
      c.update((ExerciseForm f) => f.withImages(addImage(f.images, 'img-a')));
      fake.failNext(
        'uploadExerciseImageFile',
        const BackendFailure(
          FailureKind.rejected,
          httpStatus: 413,
          message: 'storage_too_large',
        ),
      );
      expect(await c.save(), isFalse);
      expect(c.imageErrors['img-a'], PhysioErrorKind.fileTooLarge);
      expect(fake.exerciseImages, isEmpty);
      expect(fake.files, isEmpty);
    });

    test('verlorene Antwort beim Eintragen: keine zweite Zeile', () async {
      fill();
      c.update((ExerciseForm f) => f.withImages(addImage(f.images, 'img-a')));
      fake.failNext(
        'addExerciseImage',
        PhysioFakeBackend.timeout,
        afterEffect: true,
      );
      expect(await c.save(), isFalse);
      expect(c.imageStep('img-a'), SaveStep.failed);
      expect(fake.exerciseImages, hasLength(1));
      expect(fake.files, hasLength(1), reason: 'unklar: Datei bleibt');
      expect(await c.save(), isTrue);
      expect(fake.exerciseImages, hasLength(1));
      expect(fake.files, hasLength(1));
    });

    test('Antwort verloren, Kollege löscht Bild samt Datei: erneut hochladen, '
        'keine Zeile ohne Datei', () async {
      fill();
      c.update((ExerciseForm f) => f.withImages(addImage(f.images, 'img-a')));
      fake.failNext(
        'addExerciseImage',
        PhysioFakeBackend.timeout,
        afterEffect: true,
      );
      expect(await c.save(), isFalse);
      expect(fake.exerciseImages, hasLength(1));
      // Der Kollege löscht Zeile und Datei.
      fake.exerciseImages.clear();
      fake.files.clear();
      expect(await c.save(), isTrue);
      expect(fake.exerciseImages, hasLength(1));
      expect(
        fake.files.keys.toSet(),
        fake.exerciseImages.keys
            .map((String i) => pathOf(i, c.form.id))
            .toSet(),
        reason: 'jede Zeile hat ihre Datei',
      );
      expect(files.prepares, <String>['img-a', 'img-a']);
    });

    test('Zeile eindeutig abgelehnt: die neue Datei wird gelöscht', () async {
      fill();
      c.update((ExerciseForm f) => f.withImages(addImage(f.images, 'img-a')));
      fake.failNext(
        'addExerciseImage',
        const BackendFailure(
          FailureKind.rejected,
          sqlState: '23514',
          message: 'image_limit',
        ),
      );
      expect(await c.save(), isFalse);
      expect(c.imageErrors['img-a'], PhysioErrorKind.imageLimit);
      await settle();
      expect(fake.files, isEmpty);
      expect(fake.exerciseImages, isEmpty);
      // Wiederholung lädt neu hoch.
      expect(await c.save(), isTrue);
      expect(fake.files, hasLength(1));
    });

    test('Zeile mit 502: unklar, die Datei bleibt liegen', () async {
      fill();
      c.update((ExerciseForm f) => f.withImages(addImage(f.images, 'img-a')));
      fake.failNext(
        'addExerciseImage',
        const BackendFailure(
          FailureKind.server,
          httpStatus: 502,
          message: 'bad gateway',
        ),
      );
      expect(await c.save(), isFalse);
      await settle();
      expect(fake.files, hasLength(1));
    });

    test(
      'ohne Dateien (kein ExerciseImageFiles): Fehler am Bild, Übung bleibt',
      () async {
        c = ExerciseEditController(s, newId: () => 'id-${++ids}');
        fill();
        c.update((ExerciseForm f) => f.withImages(addImage(f.images, 'img-a')));
        expect(await c.save(), isFalse);
        expect(c.exerciseStep, SaveStep.done);
        expect(c.imageStep('img-a'), SaveStep.failed);
        expect(c.imageErrors['img-a'], PhysioErrorKind.unknown);
        expect(fake.exerciseImages, isEmpty);
      },
    );

    test('vorhandene Übung: Reihenfolge, Beschreibung, Entfernen', () async {
      seedImages(<ExerciseImageInfo>[
        row('i1', 0, ImageKind.start),
        row('i2', 1),
        row('i3', 2),
      ]);
      await c.open('ex-band');
      expect(c.form.images, hasLength(3));
      c.update(
        (ExerciseForm f) => f.withImages(
          setImageAltText(
            moveImage(removeImage(f.images, 'i3').drafts, 'i2', -1),
            'i2',
            ' Seitenansicht ',
          ),
        ),
      );
      expect(c.hasUnsavedInput, isTrue);
      expect(await c.save(), isTrue);
      expect(fake.exerciseImages.keys.toSet(), <String>{'i1', 'i2'});
      expect(fake.exerciseImages['i2']!.position, 0);
      expect(fake.exerciseImages['i2']!.kind, ImageKind.start);
      expect(fake.exerciseImages['i2']!.altText, 'Seitenansicht');
      expect(fake.exerciseImages['i1']!.kind, ImageKind.other);
      expect(fake.files.keys.toSet(), <String>{pathOf('i1'), pathOf('i2')});
      expect(
        fake.calls['updateExercise'],
        isNull,
        reason: 'Inhalt unverändert',
      );
    });

    test(
      'Entfernen, Zeile schon weg (Kollege): neu laden, kein Fehler',
      () async {
        seedImages(<ExerciseImageInfo>[
          row('i1', 0, ImageKind.start),
          row('i2', 1),
        ]);
        await c.open('ex-band');
        c.update(
          (ExerciseForm f) => f.withImages(removeImage(f.images, 'i2').drafts),
        );
        fake.exerciseImages.remove('i2'); // der Kollege war schneller
        final int loads = fake.calls['loadExercise'] ?? 0;
        expect(await c.save(), isTrue);
        expect(c.imageStep('i2'), SaveStep.done);
        expect(fake.calls['loadExercise'], greaterThan(loads));
      },
    );

    group('Ersetzen (atomarer Tausch)', () {
      test('Datei hoch, Tausch, alte Datei weg; kein Anlegen', () async {
        seedImages(<ExerciseImageInfo>[row('i1', 0, ImageKind.start)]);
        await c.open('ex-band');
        replaceDraft('i1', 'n1');
        expect(await c.save(), isTrue);
        expect(fake.exerciseImages.keys, <String>['n1']);
        expect(fake.exerciseImages['n1']!.kind, ImageKind.start);
        expect(fake.files.keys, <String>[pathOf('n1')]);
        expect(fake.calls['replaceExerciseImage'], 1);
        expect(fake.calls['addExerciseImage'], isNull);
        expect(fake.calls['removeExerciseImage'], isNull);
        expect(c.imageStep('i1'), SaveStep.done);
        expect(c.imageStep('n1'), SaveStep.done);
        expect(files.doneIds, <String>["n1"]);
      });

      test('Beschreibung wird mitgesendet, leer löscht sie', () async {
        seedImages(<ExerciseImageInfo>[row('i1', 0, ImageKind.start)]);
        fake.exerciseImages['i1'] = FakeImageRow(
          id: 'i1',
          exerciseId: 'ex-band',
          kind: ImageKind.start,
          position: 0,
          altText: 'alter Text',
        );
        await c.open('ex-band');
        replaceDraft('i1', 'n1');
        c.update(
          (ExerciseForm f) =>
              f.withImages(setImageAltText(f.images, 'n1', null)),
        );
        expect(await c.save(), isTrue);
        expect(fake.exerciseImages['n1']!.altText, isNull);
      });

      test('bei vier Bildern: Tausch gelingt, nie fünf', () async {
        seedImages(<ExerciseImageInfo>[
          row('i1', 0, ImageKind.start),
          row('i2', 1),
          row('i3', 2),
          row('i4', 3),
        ]);
        await c.open('ex-band');
        replaceDraft('i2', 'n2');
        expect(await c.save(), isTrue);
        expect(fake.exerciseImages.keys.toSet(), <String>{
          'i1',
          'n2',
          'i3',
          'i4',
        });
        expect(fake.exerciseImages['n2']!.position, 1);
        expect(fake.files.keys.toSet(), <String>{
          pathOf('i1'),
          pathOf('n2'),
          pathOf('i3'),
          pathOf('i4'),
        });
      });

      test(
        'Upload scheitert: das alte Bild bleibt, nichts getauscht',
        () async {
          seedImages(<ExerciseImageInfo>[row('i1', 0, ImageKind.start)]);
          await c.open('ex-band');
          replaceDraft('i1', 'n1');
          files.failures['n1'] = 1;
          expect(await c.save(), isFalse);
          expect(fake.exerciseImages.keys, <String>[
            'i1',
          ], reason: 'nie ohne Bild');
          expect(c.imageStep('n1'), SaveStep.failed);
          expect(
            c.imageStep('i1'),
            SaveStep.pending,
            reason: 'nicht angefasst',
          );
          expect(fake.calls['replaceExerciseImage'], isNull);
          expect(await c.save(), isTrue);
          expect(fake.exerciseImages.keys, <String>['n1']);
        },
      );

      test(
        'Tausch eindeutig abgelehnt: neue Datei weg, altes Bild bleibt',
        () async {
          seedImages(<ExerciseImageInfo>[row('i1', 0, ImageKind.start)]);
          await c.open('ex-band');
          replaceDraft('i1', 'n1');
          fake.failNext(
            'replaceExerciseImage',
            const BackendFailure(
              FailureKind.rejected,
              sqlState: '22023',
              message: 'text_too_long',
            ),
          );
          expect(await c.save(), isFalse);
          await settle();
          expect(fake.exerciseImages.keys, <String>['i1']);
          expect(fake.files.keys, <String>[
            pathOf('i1'),
          ], reason: 'n1 gelöscht');
          expect(c.imageErrors['n1'], PhysioErrorKind.textTooLong);
          // Die Wiederholung lädt neu hoch und tauscht.
          expect(await c.save(), isTrue);
          expect(fake.exerciseImages.keys, <String>['n1']);
          expect(fake.files.keys, <String>[pathOf('n1')]);
        },
      );

      test(
        '„Bild nicht mehr da“ (Kollege zuerst): neu laden, neue Datei weg',
        () async {
          seedImages(<ExerciseImageInfo>[row('i1', 0, ImageKind.start)]);
          await c.open('ex-band');
          replaceDraft('i1', 'n1');
          fake.exerciseImages.remove('i1'); // Kollege hat es entfernt
          final int loads = fake.calls['loadExercise'] ?? 0;
          expect(await c.save(), isFalse);
          await settle();
          expect(c.imageErrors['n1'], PhysioErrorKind.notAllowed);
          expect(fake.calls['loadExercise'], greaterThan(loads));
          expect(fake.files.keys, <String>[
            pathOf('i1'),
          ], reason: 'n1 gelöscht');
          // Das alte Bild gibt es nicht mehr: die Wiederholung legt es neu an.
          expect(await c.save(), isTrue);
          expect(fake.exerciseImages.keys, <String>['n1']);
        },
      );

      for (final (String, BackendFailure) f in <(String, BackendFailure)>[
        ('Zeitüberschreitung', PhysioFakeBackend.timeout),
        (
          'Gateway 504',
          const BackendFailure(
            FailureKind.server,
            httpStatus: 504,
            message: 'gateway timeout',
          ),
        ),
        ('kein Netz', PhysioFakeBackend.offline),
      ]) {
        test(
          'Tausch unklar (${f.$1}): Datei bleibt, Wiederholung mit denselben IDs',
          () async {
            seedImages(<ExerciseImageInfo>[row('i1', 0, ImageKind.start)]);
            await c.open('ex-band');
            replaceDraft('i1', 'n1');
            fake.failNext('replaceExerciseImage', f.$2);
            expect(await c.save(), isFalse);
            await settle();
            expect(fake.files.keys.toSet(), <String>{
              pathOf('i1'),
              pathOf('n1'),
            });
            expect(fake.exerciseImages.keys, <String>['i1']);
            expect(await c.save(), isTrue);
            expect(fake.exerciseImages.keys, <String>['n1']);
            expect(fake.files.keys, <String>[pathOf('n1')]);
            expect(fake.calls['replaceExerciseImage'], 2);
            expect(
              files.prepares,
              <String>['n1', 'n1'],
              reason:
                  'ohne Zeile nach dem Nachlesen gilt die Datei nicht als '
                  'hochgeladen (storage_exists fängt das ab)',
            );
          },
        );
      }

      test(
        'Tausch gebucht, Antwort verloren: Erfolg, alte Datei weg',
        () async {
          seedImages(<ExerciseImageInfo>[row('i1', 0, ImageKind.start)]);
          await c.open('ex-band');
          replaceDraft('i1', 'n1');
          fake.failNext(
            'replaceExerciseImage',
            PhysioFakeBackend.timeout,
            afterEffect: true,
          );
          expect(await c.save(), isFalse);
          expect(fake.exerciseImages.keys, <String>['n1'], reason: 'gebucht');
          expect(await c.save(), isTrue);
          expect(fake.exerciseImages.keys, <String>['n1']);
          expect(fake.files.keys, <String>[pathOf('n1')]);
        },
      );

      test(
        'gebucht, danach Beschreibung geändert: Abgleich per UPDATE',
        () async {
          seedImages(<ExerciseImageInfo>[row('i1', 0, ImageKind.start)]);
          await c.open('ex-band');
          replaceDraft('i1', 'n1');
          c.update(
            (ExerciseForm f) =>
                f.withImages(setImageAltText(f.images, 'n1', 'Erste Fassung')),
          );
          fake.failNext(
            'replaceExerciseImage',
            PhysioFakeBackend.timeout,
            afterEffect: true,
          );
          expect(await c.save(), isFalse);
          expect(fake.exerciseImages['n1']!.altText, 'Erste Fassung');
          // Der Nutzer ändert den Text, bevor er es noch einmal versucht.
          c.update(
            (ExerciseForm f) =>
                f.withImages(setImageAltText(f.images, 'n1', 'Zweite Fassung')),
          );
          expect(await c.save(), isTrue);
          expect(
            fake.exerciseImages['n1']!.altText,
            'Zweite Fassung',
            reason: 'der Server ignoriert die Werte der Wiederholung',
          );
          expect(fake.calls['updateExerciseImage'], 1);
          expect(c.hasUnsavedInput, isFalse);
        },
      );

      test('id_in_use: nichts gelöscht, neue ID, neu hochladen', () async {
        seedImages(<ExerciseImageInfo>[
          row('i1', 0, ImageKind.start),
          row('i2', 1),
        ]);
        await c.open('ex-band');
        replaceDraft(
          'i1',
          'i2',
        ); // ID gehört einem anderen Bild derselben Übung
        // replaceImage lehnt eine vorhandene ID ab; also über eine Zwischen-ID.
        expect(c.form.images.map((ImageDraft d) => d.id), <String>['i1', 'i2']);
        replaceDraft('i1', 'n1');
        fake.exerciseImages['n1'] = FakeImageRow(
          id: 'n1',
          exerciseId: 'ex-band',
          kind: ImageKind.other,
          position: 3,
        );
        expect(await c.save(), isFalse);
        await settle();
        expect(c.imageErrors.values, contains(PhysioErrorKind.unknown));
        expect(
          fake.files.containsKey(pathOf('n1')),
          isTrue,
          reason: 'bisherige Datei bleibt liegen',
        );
        expect(fake.files.containsKey(pathOf('i1')), isTrue);
        expect(files.rekeys, hasLength(1));
        final String fresh = c.form.images.first.id;
        expect(fresh, isNot('n1'));
        expect(c.form.images.first.replacesId, 'i1');
        expect(await c.save(), isTrue);
        expect(fake.exerciseImages.containsKey(fresh), isTrue);
        expect(fake.exerciseImages.containsKey('i1'), isFalse);
      });
    });

    group('Kollegen und Teilerfolge (F2-9K1)', () {
      void colleagueAdds(String id, int pos, {String? alt}) {
        fake.exerciseImages[id] = FakeImageRow(
          id: id,
          exerciseId: 'ex-band',
          kind: pos == 0 ? ImageKind.start : ImageKind.other,
          position: pos,
          altText: alt,
        );
        fake.files[pathOf(id)] = FakeStoredFile(kJpeg, fixedClock());
      }

      void colleagueRemoves(String id) {
        fake.exerciseImages.remove(id);
        fake.files.remove(pathOf(id));
      }

      void editShort(String text) =>
          c.update((ExerciseForm f) => f.copyWith(shortInstruction: text));

      void addDraft(String id) =>
          c.update((ExerciseForm f) => f.withImages(addImage(f.images, id)));

      ImageRemoval removeDraft(String id) {
        final ImageRemoval removal = removeImage(c.form.images, id);
        c.update((ExerciseForm f) => f.withImages(removal.drafts));
        return removal;
      }

      List<String> draftIds() => <String>[
        for (final ImageDraft d in c.form.images) d.id,
      ];

      test('B1a: Kollege fügt ein Bild hinzu, ich ändere nur Text: sein Bild '
          'bleibt und steht im Entwurf', () async {
        seedImages(<ExerciseImageInfo>[row('one', 0, ImageKind.start)]);
        await c.open('ex-band');
        colleagueAdds('kollege', 1);
        editShort('Langsam.');
        expect(await c.save(), isTrue);
        expect(fake.exerciseImages.keys.toSet(), <String>{'one', 'kollege'});
        expect(fake.files.keys.toSet(), <String>{
          pathOf('one'),
          pathOf('kollege'),
        });
        expect(draftIds(), <String>['one', 'kollege']);
        expect(c.form.images.last.isStored, isTrue);
        expect(c.imagesChangedElsewhere, isTrue);
        expect(c.hasUnsavedInput, isFalse);
        await settle();
        expect(c.storedImageBytes('kollege'), isNotNull, reason: 'Vorschau');
        c.dismissImagesChanged();
        expect(c.imagesChangedElsewhere, isFalse);
      });

      test('B1b: Kollege ersetzt ein Bild, ich ändere nur Text: sein Bild '
          'bleibt, nichts wird hochgeladen', () async {
        seedImages(<ExerciseImageInfo>[row('one', 0, ImageKind.start)]);
        await c.open('ex-band');
        colleagueRemoves('one');
        colleagueAdds('neu-kollege', 0);
        editShort('Langsam.');
        expect(await c.save(), isTrue);
        expect(fake.exerciseImages.keys, <String>['neu-kollege']);
        expect(fake.files.keys, <String>[pathOf('neu-kollege')]);
        expect(draftIds(), <String>['neu-kollege']);
        expect(files.prepares, isEmpty);
        expect(c.imagesChangedElsewhere, isTrue);
      });

      test(
        'B1, eigene und fremde Bildänderung zugleich: beide gelten',
        () async {
          seedImages(<ExerciseImageInfo>[
            row('one', 0, ImageKind.start),
            row('two', 1),
          ]);
          await c.open('ex-band');
          colleagueAdds('kollege', 2);
          removeDraft('two');
          editShort('Langsam.');
          expect(await c.save(), isTrue);
          expect(fake.exerciseImages.keys.toSet(), <String>{'one', 'kollege'});
          expect(fake.files.keys.toSet(), <String>{
            pathOf('one'),
            pathOf('kollege'),
          });
          expect(c.hasUnsavedInput, isFalse);
        },
      );

      test('B1, gespeichertes Bild fehlt am Server, während eigene Bilder '
          'offen sind: kein Upload dafür', () async {
        seedImages(<ExerciseImageInfo>[row('one', 0, ImageKind.start)]);
        await c.open('ex-band');
        addDraft('meins');
        colleagueRemoves('one');
        colleagueAdds('neu-kollege', 0);
        editShort('Langsam.');
        expect(await c.save(), isTrue);
        expect(files.prepares, <String>['meins']);
        expect(fake.exerciseImages.keys.toSet(), <String>{
          'neu-kollege',
          'meins',
        });
        expect(draftIds(), <String>['neu-kollege', 'meins']);
      });

      test('Gegenprobe: ein bekanntes Bild bewusst entfernen entfernt es, '
          'auch zusammen mit einer Textänderung', () async {
        seedImages(<ExerciseImageInfo>[
          row('one', 0, ImageKind.start),
          row('two', 1),
        ]);
        await c.open('ex-band');
        removeDraft('two');
        editShort('Langsam.');
        expect(await c.save(), isTrue);
        expect(fake.exerciseImages.keys, <String>['one']);
        expect(fake.files.keys, <String>[pathOf('one')]);
        expect(c.imagesChangedElsewhere, isFalse);
      });

      test('ein übernommenes Bild darf danach entfernt werden', () async {
        seedImages(<ExerciseImageInfo>[row('one', 0, ImageKind.start)]);
        await c.open('ex-band');
        colleagueAdds('kollege', 1);
        editShort('Langsam.');
        await c.save();
        removeDraft('kollege');
        expect(await c.save(), isTrue);
        expect(fake.exerciseImages.keys, <String>['one']);
      });

      test('Beschreibung vom Kollegen bleibt, wenn ich sie nicht geändert '
          'habe', () async {
        seedImages(<ExerciseImageInfo>[
          row('one', 0, ImageKind.start),
          row('two', 1),
        ]);
        await c.open('ex-band');
        colleagueAdds('one', 0, alt: 'Text vom Kollegen');
        c.update(
          (ExerciseForm f) =>
              f.withImages(setImageAltText(f.images, 'two', 'Mein Text')),
        );
        editShort('Langsam.');
        expect(await c.save(), isTrue);
        expect(fake.exerciseImages['one']!.altText, 'Text vom Kollegen');
        expect(fake.exerciseImages['two']!.altText, 'Mein Text');
      });

      test('Grenze erreicht, weil ein Kollege schneller war: sein Bild '
          'erscheint, nichts geht verloren', () async {
        seedImages(<ExerciseImageInfo>[
          row('i1', 0, ImageKind.start),
          row('i2', 1),
          row('i3', 2),
        ]);
        await c.open('ex-band');
        colleagueAdds('kollege', 3);
        addDraft('meins');
        expect(await c.save(), isFalse);
        expect(c.imageErrors['meins'], PhysioErrorKind.imageLimit);
        expect(draftIds(), contains('kollege'));
        expect(fake.exerciseImages, hasLength(4));
        removeDraft('meins');
        expect(await c.save(), isTrue);
        expect(fake.exerciseImages.keys.toSet(), <String>{
          'i1',
          'i2',
          'i3',
          'kollege',
        });
      });

      test('M1: Eintragen gebucht, Antwort verloren, dann entfernt: Zeile und '
          'Datei sind nach dem Speichern weg', () async {
        fill();
        addDraft('img-a');
        fake.failNext(
          'addExerciseImage',
          PhysioFakeBackend.timeout,
          afterEffect: true,
        );
        expect(await c.save(), isFalse);
        expect(fake.exerciseImages, hasLength(1));
        removeDraft('img-a');
        expect(c.hasUnsavedInput, isTrue, reason: 'Ausgang noch unklar');
        // Solange das Lesen scheitert, ist nichts „gespeichert“.
        fake.failNext('loadExercise', PhysioFakeBackend.offline);
        expect(await c.save(), isFalse);
        expect(c.saveState, ExerciseSaveState.failed);
        expect(c.imageErrors['img-a'], PhysioErrorKind.offline);
        expect(await c.save(), isTrue);
        expect(fake.exerciseImages, isEmpty);
        expect(fake.files, isEmpty);
        expect(c.hasUnsavedInput, isFalse);
      });

      test('M1: Tausch gebucht, Antwort verloren, dann entfernt: neue Zeile, '
          'neue und alte Datei sind weg', () async {
        seedImages(<ExerciseImageInfo>[
          row('i1', 0, ImageKind.start),
          row('i2', 1),
        ]);
        await c.open('ex-band');
        replaceDraft('i1', 'n1');
        fake.failNext(
          'replaceExerciseImage',
          PhysioFakeBackend.timeout,
          afterEffect: true,
        );
        expect(await c.save(), isFalse);
        removeDraft('n1');
        expect(await c.save(), isTrue);
        expect(fake.exerciseImages.keys, <String>['i2']);
        expect(fake.files.keys, <String>[pathOf('i2')]);
        expect(c.imagesChangedElsewhere, isFalse, reason: 'es war der Nutzer');
      });

      test('M1: Tausch gebucht, dann noch einmal ersetzt und der Upload '
          'scheitert: das gebuchte Bild bleibt', () async {
        seedImages(<ExerciseImageInfo>[row('i1', 0, ImageKind.start)]);
        await c.open('ex-band');
        replaceDraft('i1', 'n1');
        fake.failNext(
          'replaceExerciseImage',
          PhysioFakeBackend.timeout,
          afterEffect: true,
        );
        await c.save();
        replaceDraft('n1', 'n2');
        files.failures['n2'] = 1;
        expect(await c.save(), isFalse);
        expect(fake.exerciseImages.keys, <String>['n1']);
        expect(await c.save(), isTrue);
        expect(fake.exerciseImages.keys, <String>['n2']);
        expect(fake.files.keys, <String>[pathOf('n2')]);
      });

      test('M2: Teilerfolg, dann Ersetzen scheitert: das gespeicherte Bild '
          'bleibt', () async {
        fill();
        addDraft('img-a');
        addDraft('img-b');
        files.failures['img-b'] = 1;
        expect(await c.save(), isFalse);
        expect(c.form.images.first.isStored, isTrue);
        replaceDraft('img-a', 'img-c');
        expect(c.form.images.first.replacesId, 'img-a');
        files.failures['img-c'] = 1;
        files.failures['img-b'] = 1;
        expect(await c.save(), isFalse);
        final String ex = c.form.id;
        expect(fake.exerciseImages.keys, <String>['img-a']);
        expect(fake.files.keys, <String>[pathOf('img-a', ex)]);
        expect(await c.save(), isTrue);
        expect(fake.exerciseImages.keys.toSet(), <String>{'img-b', 'img-c'});
        expect(fake.calls['replaceExerciseImage'], 1);
      });

      test('M2: dasselbe bei vier Bildern nach einem Tausch', () async {
        seedImages(<ExerciseImageInfo>[
          row('i1', 0, ImageKind.start),
          row('i2', 1),
          row('i3', 2),
          row('i4', 3),
        ]);
        await c.open('ex-band');
        replaceDraft('i1', 'n1');
        expect(await c.save(), isTrue);
        expect(c.form.images.first.isStored, isTrue);
        replaceDraft('n1', 'n2');
        files.failures['n2'] = 1;
        expect(await c.save(), isFalse);
        expect(fake.exerciseImages.keys.toSet(), <String>{
          'n1',
          'i2',
          'i3',
          'i4',
        });
        expect(fake.calls['removeExerciseImage'], isNull);
      });

      test('m2: Lücke aus einem Teilerfolg ist nach dem Öffnen keine Eingabe; '
          'das nächste Speichern schreibt sie glatt', () async {
        seedImages(<ExerciseImageInfo>[row('b', 1)]);
        await c.open('ex-band');
        expect(c.hasUnsavedInput, isFalse);
        editShort('Langsam.');
        expect(await c.save(), isTrue);
        expect(fake.exerciseImages['b']!.position, 0);
        expect(fake.exerciseImages['b']!.kind, ImageKind.start);
        expect(c.hasUnsavedInput, isFalse);
      });

      test('m3: das Löschen nach eindeutigem Fehler ist fertig, bevor ein '
          'neuer Versuch möglich ist', () async {
        fill();
        addDraft('img-a');
        fake.failNext(
          'addExerciseImage',
          const BackendFailure(
            FailureKind.rejected,
            sqlState: '23514',
            message: 'text_too_long',
          ),
        );
        final Completer<void> gate = fake.hold('removeExerciseImageFile');
        final Future<bool> saving = c.save();
        await settle();
        expect(c.isSaving, isTrue);
        gate.complete();
        expect(await saving, isFalse);
        expect(await c.save(), isTrue);
        expect(fake.files, hasLength(1));
        expect(fake.exerciseImages, hasLength(1));
      });

      test('m3: Löschen unklar: der neue Versuch nutzt eine neue ID', () async {
        fill();
        addDraft('img-a');
        fake
          ..failNext(
            'addExerciseImage',
            const BackendFailure(
              FailureKind.rejected,
              sqlState: '23514',
              message: 'text_too_long',
            ),
          )
          ..failNext('removeExerciseImageFile', PhysioFakeBackend.timeout);
        expect(await c.save(), isFalse);
        expect(await c.save(), isTrue);
        final String fresh = c.form.images.single.id;
        expect(fresh, isNot('img-a'));
        expect(files.rekeys, <String>['img-a>$fresh']);
        final String ex = c.form.id;
        // Das verspätete Löschen trifft keine gültige Zeile.
        await fake.removeExerciseImageFile(pathOf('img-a', ex));
        expect(fake.exerciseImages.keys, <String>[fresh]);
        expect(fake.files.keys, <String>[pathOf(fresh, ex)]);
      });

      test('m3: Abbrechen und sofort neu versuchen: neue ID, die alte Datei '
          'verschwindet', () async {
        fill();
        addDraft('img-a');
        final Completer<void> hold = fake.hold('uploadExerciseImageFile');
        final Future<bool> saving = c.save();
        await settle();
        c.cancelImageUpload('img-a');
        await saving;
        expect(await c.save(), isTrue);
        final String fresh = c.form.images.single.id;
        expect(fresh, isNot('img-a'));
        hold.complete();
        await settle();
        expect(fake.exerciseImages.keys, <String>[fresh]);
        expect(fake.files.keys, <String>[pathOf(fresh, c.form.id)]);
      });

      test('m7: SQLSTATE ohne bekannten Meldungscode ist unklar, die Datei '
          'bleibt', () async {
        fill();
        addDraft('img-a');
        fake.failNext(
          'addExerciseImage',
          const BackendFailure(
            FailureKind.rejected,
            sqlState: '42501',
            message: 'new row violates row-level security policy',
          ),
        );
        expect(await c.save(), isFalse);
        expect(fake.files, hasLength(1));
        expect(await c.save(), isTrue);
        expect(files.prepares, hasLength(2), reason: 'keine Zeile: neu hoch');
        expect(fake.files, hasLength(1));
      });

      test('n1: nach geklärtem Ausgang steht kein alter Fehler mehr', () async {
        fill();
        addDraft('img-a');
        fake.failNext(
          'addExerciseImage',
          PhysioFakeBackend.timeout,
          afterEffect: true,
        );
        await c.save();
        expect(c.imageStep('img-a'), SaveStep.failed);
        expect(await c.save(), isTrue);
        expect(c.imageStep('img-a'), isNot(SaveStep.failed));
        expect(c.imageErrors, isEmpty);
        expect(c.form.images.single.isStored, isTrue);
      });

      test('n2: Lage ändern, Zeile inzwischen gelöscht: neu laden statt '
          'Fehler', () async {
        seedImages(<ExerciseImageInfo>[
          row('i1', 0, ImageKind.start),
          row('i2', 1),
        ]);
        await c.open('ex-band');
        c.update(
          (ExerciseForm f) => f.withImages(moveImage(f.images, 'i2', -1)),
        );
        colleagueRemoves('i2');
        expect(await c.save(), isTrue);
        expect(draftIds(), <String>['i1']);
        expect(fake.exerciseImages['i1']!.position, 0);
        expect(fake.exerciseImages['i1']!.kind, ImageKind.start);
        expect(c.imagesChangedElsewhere, isTrue);
        expect(c.hasUnsavedInput, isFalse);
      });

      test('n3: „Rückgängig“ nach Teil-Speichern holt ein gelöschtes Bild '
          'nicht als gespeichert zurück', () async {
        seedImages(<ExerciseImageInfo>[
          row('i1', 0, ImageKind.start),
          row('i2', 1),
        ]);
        await c.open('ex-band');
        final ImageRemoval removal = removeDraft('i2');
        addDraft('neu');
        files.failures['neu'] = 1;
        expect(await c.save(), isFalse);
        expect(fake.exerciseImages.keys, <String>['i1']);
        c.update(
          (ExerciseForm f) => f.withImages(restoreImage(f.images, removal)),
        );
        expect(draftIds(), <String>['i1', 'neu']);
        expect(c.imageRestoreFailed, isTrue);
        editShort('x');
        expect(c.imageRestoreFailed, isFalse);
        // Vor dem Speichern geht „Rückgängig“ wie bisher.
        final ImageRemoval other = removeDraft('i1');
        c.update(
          (ExerciseForm f) => f.withImages(restoreImage(f.images, other)),
        );
        expect(draftIds(), <String>['i1', 'neu']);
        expect(c.imageRestoreFailed, isFalse);
      });

      test('n3: Entfernen gebucht, Antwort verloren, „Rückgängig“: nicht als '
          'gespeichert gemeldet', () async {
        seedImages(<ExerciseImageInfo>[
          row('i1', 0, ImageKind.start),
          row('i2', 1),
        ]);
        await c.open('ex-band');
        final ImageRemoval removal = removeDraft('i2');
        fake.failNext(
          'removeExerciseImage',
          PhysioFakeBackend.timeout,
          afterEffect: true,
        );
        expect(await c.save(), isFalse);
        c.update(
          (ExerciseForm f) => f.withImages(restoreImage(f.images, removal)),
        );
        expect(c.hasUnsavedInput, isTrue);
        expect(await c.save(), isTrue);
        expect(draftIds(), <String>['i1']);
        expect(c.imagesChangedElsewhere, isTrue);
      });

      test('gespeicherter Stand für die Liste enthält die Bilder', () async {
        fill();
        addDraft('img-a');
        expect(await c.save(), isTrue);
        expect(c.savedRecord!.titleImage!.id, 'img-a');
      });
    });

    group('Hochladen abbrechen', () {
      test(
        'Abbrechen vor dem Eintragen: keine Zeile, Datei wird gelöscht',
        () async {
          fill();
          c.update(
            (ExerciseForm f) => f.withImages(addImage(f.images, 'img-a')),
          );
          final Completer<void> hold = fake.hold('uploadExerciseImageFile');
          final Future<bool> saving = c.save();
          await settle();
          expect(c.imageStep('img-a'), SaveStep.running);
          expect(c.canCancelImage('img-a'), isTrue);
          c.cancelImageUpload('img-a');
          expect(await saving, isFalse);
          expect(c.imageCancelled('img-a'), isTrue);
          expect(c.imageStep('img-a'), SaveStep.failed);
          expect(c.canCancelImage('img-a'), isFalse);
          expect(fake.exerciseImages, isEmpty);
          // Die Datei kommt nachträglich an und wird entfernt.
          hold.complete();
          await settle();
          expect(fake.files, isEmpty);
          expect(fake.calls['addExerciseImage'], isNull);
        },
      );

      test(
        'Wiederholen nach Abbrechen lädt erneut hoch und trägt ein',
        () async {
          fill();
          c.update(
            (ExerciseForm f) => f.withImages(addImage(f.images, 'img-a')),
          );
          final Completer<void> hold = fake.hold('uploadExerciseImageFile');
          final Future<bool> saving = c.save();
          await settle();
          c.cancelImageUpload('img-a');
          await saving;
          hold.complete();
          await settle();
          expect(await c.save(), isTrue);
          expect(c.imageCancelled('img-a'), isFalse);
          expect(fake.exerciseImages.keys, <String>['img-a']);
          expect(fake.files, hasLength(1));
        },
      );

      test('ein abgebrochenes Bild hält die anderen nicht auf', () async {
        fill();
        c.update((ExerciseForm f) {
          List<ImageDraft> d = addImage(f.images, 'img-a');
          d = addImage(d, 'img-b');
          return f.withImages(d);
        });
        final Completer<void> hold = fake.hold('uploadExerciseImageFile');
        final Future<bool> saving = c.save();
        await settle();
        c.cancelImageUpload('img-a');
        expect(await saving, isFalse);
        hold.complete();
        await settle();
        expect(fake.exerciseImages.keys, <String>['img-b']);
      });

      test(
        'nach dem Aufruf der Zeile ist Abbrechen nicht mehr möglich',
        () async {
          fill();
          c.update(
            (ExerciseForm f) => f.withImages(addImage(f.images, 'img-a')),
          );
          final Completer<void> hold = fake.hold('addExerciseImage');
          final Future<bool> saving = c.save();
          await settle();
          expect(c.imageStep('img-a'), SaveStep.running);
          expect(c.canCancelImage('img-a'), isFalse);
          c.cancelImageUpload('img-a');
          hold.complete();
          expect(await saving, isTrue);
          expect(fake.exerciseImages.keys, <String>['img-a']);
        },
      );
    });

    test(
      'Aufräumen: Dateien ohne Zeile, älter als 24 Stunden, werden entfernt',
      () async {
        seedImages(<ExerciseImageInfo>[row('i1', 0, ImageKind.start)]);
        final DateTime now = fixedClock().toUtc();
        fake.files[pathOf('alt')] = FakeStoredFile(
          kJpeg,
          now.subtract(const Duration(hours: 25)),
        );
        fake.files[pathOf('jung')] = FakeStoredFile(
          kJpeg,
          now.subtract(const Duration(hours: 23)),
        );
        fake.files[pathOf('i1')] = FakeStoredFile(
          kJpeg,
          now.subtract(const Duration(days: 30)),
        );
        await c.open('ex-band');
        await settle();
        expect(fake.files.keys.toSet(), <String>{pathOf('jung'), pathOf('i1')});
      },
    );

    test('Vorschau gespeicherter Bilder wird geladen', () async {
      seedImages(<ExerciseImageInfo>[row('i1', 0, ImageKind.start)]);
      await c.open('ex-band');
      await settle();
      expect(c.storedImageBytes('i1'), isNotNull);
    });

    test('Katalogübung: kein Aufräumen, keine Vorschau', () async {
      final DateTime now = fixedClock().toUtc();
      fake.files[pathOf('alt', 'ex-katalog')] = FakeStoredFile(
        kJpeg,
        now.subtract(const Duration(hours: 40)),
      );
      final String catalog = fake.exercises
          .firstWhere((ExerciseOption e) => e.practiceId == null)
          .id;
      await c.open(catalog);
      await settle();
      expect(fake.calls['listExerciseImageFiles'], isNull);
    });

    test(
      'Übung ändern und Bild: gesendet wird mit dem geladenen Stand',
      () async {
        await c.open('ex-band');
        c.update((ExerciseForm f) => f.copyWith(name: 'Seitschritt (Band)'));
        expect(await c.save(), isTrue);
        expect(
          fake.exercises
              .firstWhere((ExerciseOption e) => e.id == 'ex-band')
              .name,
          'Seitschritt (Band)',
        );
        expect(fake.calls['updateExercise'], 1);
        expect(c.hasUnsavedInput, isFalse);
      },
    );
  });

  group('Ändern, Konflikt', () {
    test(
      'Konflikt: zweiter Physio war schneller, nichts wird überschrieben',
      () async {
        await c.open('ex-band');
        c.update((ExerciseForm f) => f.copyWith(description: 'Meine Fassung.'));
        // Ein anderer Physio ändert dieselbe Übung zuerst.
        final ExerciseEditController other = make();
        await other.open('ex-band');
        other.update(
          (ExerciseForm f) => f.copyWith(description: 'Fremde Fassung.'),
        );
        expect(await other.save(), isTrue);
        expect(await c.save(), isFalse);
        expect(c.saveState, ExerciseSaveState.conflict);
        expect(c.exerciseError, PhysioErrorKind.conflict);
        expect(c.form.description, 'Meine Fassung.', reason: 'Eingabe bleibt');
        expect(
          (await fake.loadExercise('ex-band'))!.description,
          'Fremde Fassung.',
        );
        expect(c.hasUnsavedInput, isTrue);
        await c.reloadFromServer();
        expect(c.form.description, 'Fremde Fassung.');
        expect(c.saveState, ExerciseSaveState.idle);
        expect(c.hasUnsavedInput, isFalse);
        other.dispose();
      },
    );

    test(
      'verlorene Antwort beim Ändern: Wiederholung gilt als Erfolg',
      () async {
        await c.open('ex-band');
        c.update(
          (ExerciseForm f) => f.copyWith(description: 'Neu formuliert.'),
        );
        fake.failNext(
          'updateExercise',
          PhysioFakeBackend.timeout,
          afterEffect: true,
        );
        expect(await c.save(), isFalse);
        expect(c.saveState, ExerciseSaveState.failed);
        expect(c.exerciseError, PhysioErrorKind.timeout);
        expect(await c.save(), isTrue);
        expect(c.saveState, ExerciseSaveState.saved);
        expect(
          (await fake.loadExercise('ex-band'))!.description,
          'Neu formuliert.',
        );
      },
    );

    test(
      'weiter bearbeiten nach einem Speichern nutzt den neuen Stand',
      () async {
        await c.open('ex-band');
        c.update((ExerciseForm f) => f.copyWith(description: 'Eins.'));
        expect(await c.save(), isTrue);
        c.update((ExerciseForm f) => f.copyWith(description: 'Zwei.'));
        expect(c.saveState, ExerciseSaveState.idle);
        expect(await c.save(), isTrue);
        expect((await fake.loadExercise('ex-band'))!.description, 'Zwei.');
      },
    );

    test('Katalog: nur lesen', () async {
      await c.open('ex-kniebeuge');
      expect(c.readOnly, isTrue);
      expect(c.hasUnsavedInput, isFalse);
      c.update((ExerciseForm f) => f.copyWith(name: 'x'));
      expect(c.form.name, 'Kniebeuge am Stuhl');
      expect(await c.save(), isFalse);
      expect(fake.calls['updateExercise'], isNull);
    });

    test('fremde Praxis oder unbekannt: nicht gefunden', () async {
      await c.open('ex-nord');
      expect(c.state, ExerciseEditState.notFound);
      await c.open('gibt-es-nicht');
      expect(c.state, ExerciseEditState.notFound);
    });

    test('Laden scheitert offline, „Nochmal versuchen“', () async {
      fake.failNext('loadExercise', PhysioFakeBackend.offline);
      await c.open('ex-band');
      expect(c.state, ExerciseEditState.error);
      expect(c.loadError, PhysioErrorKind.offline);
      await c.open('ex-band');
      expect(c.state, ExerciseEditState.ready);
    });

    test(
      'Kopie: neue ID, Name mit „Kopie“, ohne Bilder, normale Neuanlage',
      () async {
        await c.startCopy('ex-kniebeuge');
        expect(c.form.isCopy, isTrue);
        expect(c.form.id, isNot('ex-kniebeuge'));
        expect(c.form.name, contains('Kopie'));
        expect(c.hasUnsavedInput, isFalse, reason: 'unveränderte Kopie');
        expect(await c.save(), isTrue);
        final ExerciseOption copy = fake.exercises.firstWhere(
          (ExerciseOption e) => e.id == c.form.id,
        );
        expect(copy.practiceId, 'practice-1');
        expect(copy.isExample, isFalse);
        expect(copy.materials, <String>['Stuhl']);
      },
    );
  });

  group('Rennen und Sitzung', () {
    test('späte Antwort nach Abmelden wird nicht übernommen', () async {
      fill();
      final Completer<void> gate = fake.hold('createExercise');
      final Future<bool> save = c.save();
      await settle();
      await s.signOut();
      expect(c.form.name, isEmpty, reason: 'Entwurf verworfen');
      gate.complete();
      expect(await save, isFalse);
      expect(c.saveState, ExerciseSaveState.idle);
      expect(c.savedRecord, isNull);
      expect(c.hasUnsavedInput, isFalse);
    });

    test(
      'Sitzung abgelaufen beim Speichern: Eingaben bleiben, danach weiter',
      () async {
        fill();
        fake.expireSession();
        expect(await c.save(), isFalse);
        expect(c.exerciseError, PhysioErrorKind.sessionExpired);
        expect(s.status, PhysioSessionStatus.expired);
        expect(c.form.name, 'Seitliches Beinheben');
        expect(c.hasUnsavedInput, isTrue);
        await s.signIn(
          PhysioFakeBackend.annaEmail,
          PhysioFakeBackend.demoPassword,
        );
        expect(s.status, PhysioSessionStatus.signedIn);
        expect(c.form.name, 'Seitliches Beinheben', reason: 'dasselbe Konto');
        expect(await c.save(), isTrue);
      },
    );

    test('anderes Konto nach Ablauf: Entwurf verworfen', () async {
      fill();
      fake.expireSession();
      await c.save();
      await s.signIn(
        PhysioFakeBackend.otherPracticeEmail,
        PhysioFakeBackend.demoPassword,
      );
      expect(c.form.name, isEmpty);
      expect(c.hasUnsavedInput, isFalse);
    });

    test('nur die zuletzt gestartete Zielliste zählt', () async {
      final Completer<void> gate = fake.hold('loadAssignTargets');
      final Future<void> first = c.loadTargets();
      await settle();
      fake.plans['plan-pat-mia']!.phases = const <Phase>[];
      final Future<void> second = c.loadTargets();
      await second;
      gate.complete();
      await first;
      expect(
        c.targets
            .firstWhere((AssignTarget t) => t.patientId == 'pat-mia')
            .block,
        AssignBlock.planWithoutPhase,
      );
    });

    test('Zielliste scheitert: Fehler, „Nochmal versuchen“', () async {
      fake.failNext('loadAssignTargets', PhysioFakeBackend.offline);
      await c.loadTargets();
      expect(c.targetsState, ExerciseTargetsState.error);
      expect(c.targetsError, PhysioErrorKind.offline);
      await c.loadTargets();
      expect(c.targetsState, ExerciseTargetsState.ready);
    });

    test(
      'dispose mitten im Speichern: keine Fehler, keine Rückmeldung',
      () async {
        fill();
        final Completer<void> gate = fake.hold('createExercise');
        final Future<bool> save = c.save();
        await settle();
        c.dispose();
        gate.complete();
        expect(await save, isFalse);
      },
    );
  });
}
