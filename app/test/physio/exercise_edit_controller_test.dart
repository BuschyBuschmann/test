// Baukasten-Controller (Plan F2-9, 2 und 3.2 „F2-9b2“; L8-A4 bis A7, A15):
// Speicherfolge Übung, Zuweisung, Bilder; Teilerfolge; Wiederholung ohne
// Dubletten in jedem Schritt; Konflikt; Doppeltipp; späte Antworten;
// Sitzungsablauf; Entwurf nur im Arbeitsspeicher.
import 'dart:async';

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

/// Dateien der Bilder für Tests: merkt Aufrufe, scheitert auf Wunsch.
class FakeImageFiles implements ExerciseImageFiles {
  final List<String> uploads = <String>[];
  final List<String> removals = <String>[];
  final Map<String, int> failures = <String, int>{};

  @override
  Future<void> upload(String exerciseId, ImageDraft draft) async {
    uploads.add(draft.id);
    final int left = failures[draft.id] ?? 0;
    if (left > 0) {
      failures[draft.id] = left - 1;
      throw PhysioFakeBackend.offline;
    }
  }

  @override
  Future<void> remove(String exerciseId, String imageId) async {
    removals.add(imageId);
  }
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
        expect(files.uploads, isEmpty);
        expect(await c.save(), isTrue);
        expect(files.uploads, <String>['img-1']);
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

    void seedImages(List<ExerciseImageInfo> list) {
      for (final ExerciseImageInfo i in list) {
        fake.exerciseImages[i.id] = FakeImageRow(
          id: i.id,
          exerciseId: 'ex-band',
          kind: i.kind,
          position: i.position,
        );
      }
    }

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
        expect(files.uploads, <String>['img-a', 'img-b', 'img-a']);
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
        expect(c.hasUnsavedInput, isFalse);
      },
    );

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
      expect(await c.save(), isTrue);
      expect(fake.exerciseImages, hasLength(1));
    });

    test(
      'ohne Dateien (F2-9c1 fehlt): Fehler am Bild, Übung bleibt gespeichert',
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

    test(
      'vorhandene Übung: Reihenfolge ändern, Beschreibung, Entfernen',
      () async {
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
        expect(files.removals, <String>['i3']);
        expect(
          fake.calls['updateExercise'],
          isNull,
          reason: 'Inhalt unverändert',
        );
      },
    );

    test('Ersetzen scheitert: das alte Bild bleibt stehen', () async {
      seedImages(<ExerciseImageInfo>[row('i1', 0, ImageKind.start)]);
      await c.open('ex-band');
      c.update(
        (ExerciseForm f) => f.withImages(replaceImage(f.images, 'i1', 'n1')),
      );
      files.failures['n1'] = 1;
      expect(await c.save(), isFalse);
      expect(fake.exerciseImages.keys, <String>['i1'], reason: 'nie ohne Bild');
      expect(c.imageStep('n1'), SaveStep.failed);
      expect(await c.save(), isTrue);
      expect(fake.exerciseImages.keys, <String>['n1']);
      expect(files.removals, <String>['i1']);
    });

    test(
      'Ersetzen bei vier Bildern: alte Zeile direkt vor der neuen',
      () async {
        seedImages(<ExerciseImageInfo>[
          row('i1', 0, ImageKind.start),
          row('i2', 1),
          row('i3', 2),
          row('i4', 3),
        ]);
        await c.open('ex-band');
        c.update(
          (ExerciseForm f) => f.withImages(replaceImage(f.images, 'i2', 'n2')),
        );
        expect(await c.save(), isTrue);
        expect(fake.exerciseImages.keys.toSet(), <String>{
          'i1',
          'n2',
          'i3',
          'i4',
        });
        expect(fake.exerciseImages['n2']!.position, 1);
      },
    );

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
