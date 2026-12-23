import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/exercise_assignment.dart';
import 'package:curaone/logic/framework.dart' show PatientStatus;
import 'package:flutter_test/flutter_test.dart';

const List<AssignPhase> phases = <AssignPhase>[
  AssignPhase(id: 'ph1', title: 'Aufbau', position: 0),
  AssignPhase(id: 'ph2', title: 'Kraft', position: 1),
  AssignPhase(id: 'ph3', title: 'Rückkehr', position: 2),
];

AssignTarget target(
  String id, {
  PatientStatus status = PatientStatus.active,
  bool plan = true,
  List<AssignPhase> ph = phases,
  String? current = 'ph2',
  bool already = false,
}) => AssignTarget(
  patientId: id,
  displayName: 'Name $id',
  status: status,
  hasActivePlan: plan,
  phases: ph,
  currentPhaseId: current,
  alreadyInPlan: already,
);

const LocalDay today = LocalDay(2026, 12, 22);

String Function() counter() {
  int n = 0;
  return () => 'item-${n++}';
}

void main() {
  final AssignTarget a = target('a');
  final AssignTarget b = target('b', current: 'ph1');
  final AssignTarget c = target('c', current: null);

  group('Wählbarkeit', () {
    test('Gründe in fester Reihenfolge', () {
      expect(
        target('x', status: PatientStatus.accessDeleted).block,
        AssignBlock.accessDeleted,
      );
      expect(
        target('x', status: PatientStatus.deleting).block,
        AssignBlock.deleting,
      );
      expect(target('x', plan: false).block, AssignBlock.noActiveInjury);
      expect(
        target('x', ph: const <AssignPhase>[]).block,
        AssignBlock.planWithoutPhase,
      );
      expect(
        target('x', status: PatientStatus.deleting, plan: false).block,
        AssignBlock.deleting,
      );
    });
    test('Eingeladen und Verbunden sind wählbar', () {
      expect(target('x', status: PatientStatus.invited).isSelectable, isTrue);
      expect(a.isSelectable, isTrue);
    });
    test('Phasen werden nach Position sortiert', () {
      final AssignTarget t = target(
        'x',
        ph: <AssignPhase>[phases[2], phases[0], phases[1]],
      );
      expect(t.phases.map((AssignPhase p) => p.id), <String>[
        'ph1',
        'ph2',
        'ph3',
      ]);
    });
  });

  group('Voreinstellung', () {
    test('Damit anfangen ist an', () {
      expect(const ExerciseAssignment.empty().startNow, isTrue);
      expect(const ExerciseAssignment.empty().isEmpty, isTrue);
    });
    test('Phase = aktuelle, ohne aktuelle die erste', () {
      expect(a.defaultPhase!.id, 'ph2');
      expect(c.defaultPhase!.id, 'ph1');
      expect(target('x', current: 'gibt-es-nicht').defaultPhase!.id, 'ph1');
      final ExerciseAssignment s = const ExerciseAssignment.empty()
          .select(a)
          .select(c);
      expect(s.entryOf('a')!.phaseId, 'ph2');
      expect(s.entryOf('c')!.phaseId, 'ph1');
    });
  });

  group('Auswahl', () {
    test('Reihenfolge der Wahl; doppelt und nicht wählbar ändern nichts', () {
      ExerciseAssignment s = const ExerciseAssignment.empty()
          .select(b)
          .select(a);
      expect(s.entries.map((AssignEntry e) => e.patientId), <String>['b', 'a']);
      expect(s.select(a), same(s));
      expect(s.select(target('z', plan: false)), same(s));
      expect(s.select(target('z', ph: const <AssignPhase>[])), same(s));
      expect(s.count, 2);
      expect(s.isDirty, isTrue);
      s = s.deselect('b');
      expect(s.entries.single.patientId, 'a');
    });
    test('Obergrenze 200', () {
      ExerciseAssignment s = const ExerciseAssignment.empty();
      for (int i = 0; i < 205; i++) {
        s = s.select(target('p$i'));
      }
      expect(s.count, kMaxAssignments);
    });
    test('Phase wählen: nur Phasen dieses Patienten, nur gewählte', () {
      final ExerciseAssignment s = const ExerciseAssignment.empty().select(a);
      expect(s.setPhase(a, 'ph3').entryOf('a')!.phaseId, 'ph3');
      expect(s.setPhase(a, 'fremd'), same(s));
      expect(s.setPhase(b, 'ph1'), same(s));
    });
    test(
      'applySelection: behält Phase und Stelle, nimmt neue ans Ende, wirft ab',
      () {
        ExerciseAssignment s = const ExerciseAssignment.empty()
            .select(a)
            .select(b);
        s = s.setPhase(a, 'ph3');
        final AssignTarget blocked = target('d', plan: false);
        s = s.applySelection(<AssignTarget>[c, a, blocked]);
        expect(
          s.entries.map((AssignEntry e) => '${e.patientId}@${e.phaseId}'),
          <String>['a@ph3', 'c@ph1'],
        );
      },
    );
    test('Auswahl ist Entwurf: leer nach Neuanlage', () {
      expect(const ExerciseAssignment.empty().isDirty, isFalse);
    });
  });

  group('Folge von „Damit anfangen“', () {
    test(
      'ja: aktuelle Phase heute, spätere erst bei Erreichen, frühere nie',
      () {
        final ExerciseAssignment s = const ExerciseAssignment.empty().select(a);
        expect(s.effectFor(a), AssignEffect.visibleNow);
        expect(
          s.setPhase(a, 'ph3').effectFor(a),
          AssignEffect.visibleWhenPhaseReached,
        );
        expect(s.setPhase(a, 'ph1').effectFor(a), AssignEffect.inEarlierPhase);
      },
    );
    test('nein: Datum oder Phase', () {
      final ExerciseAssignment s = const ExerciseAssignment.empty()
          .select(a)
          .withStartNow(false);
      expect(
        s.withReleaseKind(AssignReleaseKind.onDate).effectFor(a),
        AssignEffect.preparedOnDate,
      );
      expect(
        s.withReleaseKind(AssignReleaseKind.withPhase).effectFor(a),
        AssignEffect.preparedWithPhase,
      );
    });
    test('nicht gewählt: null', () {
      expect(const ExerciseAssignment.empty().effectFor(a), isNull);
    });
  });

  group('Prüfung', () {
    ExerciseAssignment base() =>
        const ExerciseAssignment.empty().select(a).select(b);

    test('Voreinstellung ist gültig', () {
      expect(base().validate(<AssignTarget>[a, b], today), isEmpty);
    });
    test('Patient unbekannt, nicht wählbar, Phase nicht mehr im Plan', () {
      final ExerciseAssignment s = base();
      final List<AssignIssue> i1 = s.validate(<AssignTarget>[a], today);
      expect(
        i1.single,
        const AssignIssue(
          AssignIssueCode.patientUnknown,
          'patient',
          patientId: 'b',
        ),
      );
      final List<AssignIssue> i2 = s.validate(<AssignTarget>[
        a,
        target('b', status: PatientStatus.deleting),
      ], today);
      expect(i2.single.code, AssignIssueCode.patientBlocked);
      expect(i2.single.patientId, 'b');
      final List<AssignIssue> i3 = s.validate(<AssignTarget>[
        a,
        target('b', ph: <AssignPhase>[phases[1]], current: 'ph2'),
      ], today);
      expect(
        i3.single,
        const AssignIssue(
          AssignIssueCode.phaseUnknown,
          'phaseId',
          patientId: 'b',
        ),
      );
    });
    test('mehrere Fehler: jeder betroffene Patient wird genannt', () {
      final List<AssignIssue> i = base().validate(<AssignTarget>[
        target('a', plan: false),
        target('b', status: PatientStatus.accessDeleted),
      ], today);
      expect(i.map((AssignIssue x) => x.patientId), <String>['a', 'b']);
    });
    test(
      'Damit anfangen aus: Art fehlt, Datum fehlt, Datum in der Vergangenheit',
      () {
        final ExerciseAssignment off = base().withStartNow(false);
        expect(
          off.validate(<AssignTarget>[a, b], today).single.code,
          AssignIssueCode.releaseKindMissing,
        );
        final ExerciseAssignment d = off.withReleaseKind(
          AssignReleaseKind.onDate,
        );
        expect(
          d.validate(<AssignTarget>[a, b], today).single,
          const AssignIssue(AssignIssueCode.dateMissing, 'releaseOn'),
        );
        expect(
          d
              .withReleaseOn(const LocalDay(2026, 12, 21))
              .validate(<AssignTarget>[a, b], today)
              .single
              .code,
          AssignIssueCode.datePast,
        );
        expect(
          d.withReleaseOn(today).validate(<AssignTarget>[a, b], today),
          isEmpty,
        );
        expect(
          d.withReleaseOn(const LocalDay(2027, 1, 5)).validate(<AssignTarget>[
            a,
            b,
          ], today),
          isEmpty,
        );
      },
    );
    test('Mit Phase braucht kein Datum; Damit anfangen an ignoriert Rest', () {
      expect(
        base()
            .withStartNow(false)
            .withReleaseKind(AssignReleaseKind.withPhase)
            .validate(<AssignTarget>[a, b], today),
        isEmpty,
      );
      expect(
        base().withReleaseKind(AssignReleaseKind.onDate).validate(
          <AssignTarget>[a, b],
          today,
        ),
        isEmpty,
      );
    });
    test('ohne Auswahl keine Meldung zur Freischaltung', () {
      expect(
        const ExerciseAssignment.empty()
            .withStartNow(false)
            .validate(<AssignTarget>[], today),
        isEmpty,
      );
    });
    test('Servercodes', () {
      expect(AssignIssueCode.phaseUnknown.serverCode, 'foreign_id');
      expect(AssignIssueCode.datePast.serverCode, 'invalid_release');
    });
  });

  group('Payload', () {
    test('aktiv: Position je Patient, keine Wertschlüssel, Phase gewählt', () {
      final AssignPreparation p = const ExerciseAssignment.empty()
          .select(a)
          .select(b)
          .setPhase(a, 'ph3')
          .prepare(
            exerciseId: 'ex-1',
            targets: <AssignTarget>[a, b],
            today: today,
            newId: counter(),
          );
      expect(p.isValid, isTrue);
      expect(p.request!.exerciseId, 'ex-1');
      expect(p.request!.assignments, <Map<String, Object?>>[
        <String, Object?>{
          'item_id': 'item-0',
          'patient_id': 'a',
          'phase_id': 'ph3',
          'release': 'active',
          'release_on': null,
          'release_with_phase_id': null,
        },
        <String, Object?>{
          'item_id': 'item-1',
          'patient_id': 'b',
          'phase_id': 'ph1',
          'release': 'active',
          'release_on': null,
          'release_with_phase_id': null,
        },
      ]);
      for (final String k in <String>[
        'sets',
        'reps',
        'duration_sec',
        'weight_kg',
        'pause_sec',
      ]) {
        expect(p.request!.assignments.first.containsKey(k), isFalse);
      }
    });
    test('vorbereitet ab Datum', () {
      final AssignPreparation p = const ExerciseAssignment.empty()
          .select(a)
          .withStartNow(false)
          .withReleaseKind(AssignReleaseKind.onDate)
          .withReleaseOn(const LocalDay(2027, 1, 5))
          .prepare(
            exerciseId: 'e',
            targets: <AssignTarget>[a],
            today: today,
            newId: counter(),
          );
      final Map<String, Object?> m = p.request!.assignments.single;
      expect(m['release'], 'prepared');
      expect(m['release_on'], '2027-01-05');
      expect(m['release_with_phase_id'], isNull);
    });
    test('vorbereitet mit Phase: die für den Patienten gewählte Phase', () {
      final AssignPreparation p = const ExerciseAssignment.empty()
          .select(a)
          .select(b)
          .setPhase(a, 'ph3')
          .withStartNow(false)
          .withReleaseKind(AssignReleaseKind.withPhase)
          .prepare(
            exerciseId: 'e',
            targets: <AssignTarget>[a, b],
            today: today,
            newId: counter(),
          );
      expect(
        p.request!.assignments.map(
          (Map<String, Object?> m) => m['release_with_phase_id'],
        ),
        <Object?>['ph3', 'ph1'],
      );
      expect(
        p.request!.assignments.every(
          (Map<String, Object?> m) =>
              m['release_on'] == null && m['release'] == 'prepared',
        ),
        isTrue,
      );
    });
    test(
      'ungültig: keine Anfrage, Zuweisung unverändert, keine IDs verbraucht',
      () {
        final ExerciseAssignment s = const ExerciseAssignment.empty()
            .select(a)
            .withStartNow(false);
        final AssignPreparation p = s.prepare(
          exerciseId: 'e',
          targets: <AssignTarget>[a],
          today: today,
          newId: counter(),
        );
        expect(p.isValid, isFalse);
        expect(p.request, isNull);
        expect(p.issues, isNotEmpty);
        expect(p.assignment, same(s));
      },
    );
    test('leere Auswahl: keine Anfrage und keine Meldung', () {
      final AssignPreparation p = const ExerciseAssignment.empty().prepare(
        exerciseId: 'e',
        targets: const <AssignTarget>[],
        today: today,
      );
      expect(p.request, isNull);
      expect(p.issues, isEmpty);
      expect(p.isValid, isFalse);
    });
    test('echte IDs sind UUIDs, wenn kein Erzeuger übergeben wird', () {
      final AssignPreparation p = const ExerciseAssignment.empty()
          .select(a)
          .prepare(exerciseId: 'e', targets: <AssignTarget>[a], today: today);
      expect(
        p.request!.assignments.single['item_id'],
        matches(RegExp(r'^[0-9a-f]{8}-')),
      );
    });
  });

  group('stabile IDs bei Wiederholung', () {
    AssignPreparation send(ExerciseAssignment s, String Function() gen) =>
        s.prepare(
          exerciseId: 'e',
          targets: <AssignTarget>[a, b],
          today: today,
          newId: gen,
        );

    test(
      'gleiche Eingaben: gleiche IDs, auch wenn der Erzeuger weiterzählt',
      () {
        final String Function() gen = counter();
        final AssignPreparation p1 = send(
          const ExerciseAssignment.empty().select(a).select(b),
          gen,
        );
        final AssignPreparation p2 = send(p1.assignment, gen);
        expect(p2.request!.assignments, p1.request!.assignments);
      },
    );
    test('Änderung nach dem Versuch: alle neue IDs', () {
      final String Function() gen = counter();
      final AssignPreparation p1 = send(
        const ExerciseAssignment.empty().select(a).select(b),
        gen,
      );
      final AssignPreparation p2 = send(p1.assignment.setPhase(a, 'ph3'), gen);
      final List<Object?> ids1 = p1.request!.assignments
          .map((Map<String, Object?> m) => m['item_id'])
          .toList();
      final List<Object?> ids2 = p2.request!.assignments
          .map((Map<String, Object?> m) => m['item_id'])
          .toList();
      expect(ids1.toSet().intersection(ids2.toSet()), isEmpty);
    });
    test('Patient abwählen und wieder wählen nach Versuch: neue IDs', () {
      final String Function() gen = counter();
      final AssignPreparation p1 = send(
        const ExerciseAssignment.empty().select(a),
        gen,
      );
      final AssignPreparation p2 = send(
        p1.assignment.deselect('a').select(a).select(b),
        gen,
      );
      expect(
        p2.request!.assignments.first['item_id'],
        isNot(p1.request!.assignments.first['item_id']),
      );
    });
    test(
      'Änderung und Rücknahme: trotzdem neue IDs (Bindung war verworfen)',
      () {
        final String Function() gen = counter();
        final AssignPreparation p1 = send(
          const ExerciseAssignment.empty().select(a),
          gen,
        );
        final ExerciseAssignment back = p1.assignment
            .setPhase(a, 'ph3')
            .setPhase(a, 'ph2');
        // Zwischenstand verwirft die Bindung; die Wiederholung gilt als geänderte Eingabe.
        final AssignPreparation p2 = send(back, gen);
        expect(
          p2.request!.assignments.single['item_id'],
          isNot(p1.request!.assignments.single['item_id']),
        );
      },
    );
    test('Datum ändern bei „mit Phase“ ändert nichts am Signaturinhalt', () {
      final String Function() gen = counter();
      final ExerciseAssignment s = const ExerciseAssignment.empty()
          .select(a)
          .withStartNow(false)
          .withReleaseKind(AssignReleaseKind.withPhase);
      final AssignPreparation p1 = send(s, gen);
      final AssignPreparation p2 = send(
        p1.assignment.withReleaseOn(const LocalDay(2027, 2, 1)),
        gen,
      );
      expect(p2.request!.assignments, p1.request!.assignments);
    });
    test('toString ohne Namen', () {
      expect(a.toString(), 'AssignTarget(a)');
      expect(
        const ExerciseAssignment.empty().select(a).toString(),
        'ExerciseAssignment(1)',
      );
    });
  });
}
