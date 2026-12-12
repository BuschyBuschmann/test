// Entwurf des Check-ups nach der Einheit (Plan F2-5, 8.6, A8, A11, A15;
// Migration 08): Pflichtfrage, Positionen, Vorbelegung aus dem Schmerz-Merker,
// Schlüsselvertrag und stabile ID.
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/ids.dart';
import 'package:curaone/logic/json_support.dart';
import 'package:curaone/logic/session_checkup_draft.dart';
import 'package:curaone/logic/session_machine.dart';
import 'package:curaone/logic/streak.dart';
import 'package:flutter_test/flutter_test.dart';

const LocalDay d0 = LocalDay(2026, 10, 7);

const SessionItem easier = SessionItem(
  itemId: 'a',
  exerciseId: 'ex-a-leicht',
  exerciseName: 'Variante a',
  sets: 1,
  reps: 2,
);

const SessionItem weighted = SessionItem(
  itemId: 'a',
  exerciseId: 'ex-a',
  exerciseName: 'Übung a',
  sets: 1,
  reps: 2,
  weightKg: 5,
  variant: easier,
);
const SessionItem plain = SessionItem(
  itemId: 'b',
  exerciseId: 'ex-b',
  exerciseName: 'Übung b',
  sets: 1,
  reps: 2,
);
const SessionItem toAbort = SessionItem(
  itemId: 'c',
  exerciseId: 'ex-c',
  exerciseName: 'Übung c',
  sets: 1,
  reps: 2,
);
const SessionItem toSkip = SessionItem(
  itemId: 'd',
  exerciseId: 'ex-d',
  sets: 1,
);

DateTime now = DateTime(2026, 10, 7, 12);

SessionState on(SessionState s, SessionEvent e) {
  now = now.add(const Duration(seconds: 3));
  return reduceSession(s, e, now);
}

SessionState countedSet(SessionState s) {
  SessionState x = on(s, SessionEvent.tapCount);
  x = on(x, SessionEvent.tapCount);
  return on(x, SessionEvent.setDone);
}

SessionState start(List<SessionItem> items, {String id = 'sess-1'}) =>
    SessionState.create(
      sessionId: id,
      patientId: 'p1',
      startDay: d0,
      now: now,
      streakAtStart: const StreakState(),
      planId: 'plan-1',
      items: items,
      withPacking: false,
    );

/// a: Variante wegen Schmerz (erledigt), b: erledigt, c: abgebrochen
/// (Schmerz), d: übersprungen.
SessionState finishedMixed() {
  SessionState s = start(<SessionItem>[weighted, plain, toAbort, toSkip]);
  s = on(s, SessionEvent.reportPain);
  s = on(s, SessionEvent.acceptVariant);
  s = countedSet(s);
  s = countedSet(s);
  s = on(s, SessionEvent.reportPain);
  s = on(s, SessionEvent.abortExercise);
  s = on(s, SessionEvent.skipExercise);
  expect(s.phase, SessionPhase.finished);
  return s;
}

void main() {
  setUp(() => now = DateTime(2026, 10, 7, 12));

  group('Check-up-ID (A8)', () {
    test('aus der Session-ID abgeleitet, stabil, UUID, je Session eigene', () {
      final String a = checkupIdFor('sess-1');
      expect(isUuid(a), isTrue);
      expect(checkupIdFor('sess-1'), a);
      expect(checkupIdFor('sess-2'), isNot(a));
      expect(a, uuidFromSeed('checkup|sess-1'));
    });

    test('der Entwurf trägt die ID seiner Session', () {
      final CheckupDraft d = CheckupDraft.forSession(
        finishedMixed().copyWith(),
      );
      expect(d.checkupId, checkupIdFor('sess-1'));
      expect(d.sessionId, 'sess-1');
    });
  });

  group('Blöcke und Vorbelegung (A15)', () {
    test('je erledigter und übersprungener Übung ein Block, in Reihenfolge; '
        'offene Übungen nicht', () {
      SessionState s = start(<SessionItem>[plain, toAbort]);
      s = countedSet(s);
      s = on(s, SessionEvent.skipExercise);
      expect(CheckupDraft.forSession(s).blocks.map((b) => b.itemId), <String>[
        'b',
        'c',
      ]);
      // Mitten in der Session (zweite Übung offen): nur die erste.
      SessionState m = start(<SessionItem>[plain, toAbort]);
      m = countedSet(m);
      expect(CheckupDraft.forSession(m).blocks.map((b) => b.itemId), <String>[
        'b',
      ]);
    });

    test('Variante wegen Schmerz: erledigt mit „Schmerz“ vorbelegt, Block der '
        'ausgeführten Übung; Abbruch: Grund „Schmerz“; Details öffnen sich '
        'von selbst', () {
      final CheckupDraft d = CheckupDraft.forSession(finishedMixed());
      expect(d.blocks.map((b) => b.itemId), <String>['a', 'b', 'c', 'd']);
      final CheckupBlock a = d.blocks[0];
      expect(a.skipped, isFalse);
      expect(a.difficulty, CheckupDifficulty.pain);
      expect(a.exerciseId, 'ex-a-leicht', reason: 'E6: ausgeführte Übung');
      expect(a.itemId, 'a', reason: 'gelistete Position');
      expect(d.blocks[1].difficulty, isNull);
      final CheckupBlock c = d.blocks[2];
      expect(c.skipped, isTrue);
      expect(c.skipReason, SkipReason.pain);
      expect(
        d.blocks[3].skipReason,
        isNull,
        reason: 'Überspringen ohne Merker',
      );
      expect(d.prefilled, isTrue);
      expect(d.opensDetails, isTrue);
    });

    test('ohne Schmerz-Merker: nichts vorbelegt, Details bleiben zu; ohne '
        'erledigte und übersprungene Übung gibt es keine Details', () {
      SessionState s = start(<SessionItem>[plain]);
      s = countedSet(s);
      final CheckupDraft d = CheckupDraft.forSession(s);
      expect(d.opensDetails, isFalse);
      expect(d.hasDetails, isTrue);
      expect(d.toItems(), isEmpty, reason: 'keine Wahl = keine Angabe');
      final CheckupDraft none = CheckupDraft.forSession(
        start(<SessionItem>[plain]),
      );
      expect(none.hasDetails, isFalse);
    });

    test('Vorbelegung ist Teil der gesendeten Positionen (nichts '
        'Unsichtbares, nichts fehlt)', () {
      final List<Json> items = CheckupDraft.forSession(finishedMixed())
          .withRating(3)
          .toItems();
      expect(items, <Json>[
        <String, Object?>{
          'plan_item_id': 'a',
          'exercise_id': 'ex-a-leicht',
          'difficulty': 'pain',
        },
        <String, Object?>{
          'plan_item_id': 'c',
          'exercise_id': 'ex-c',
          'skip_reason': 'pain',
        },
      ]);
    });
  });

  group('Pflichtfrage', () {
    test('„Speichern“ erst nach der Bewertung 1 bis 5', () {
      CheckupDraft d = CheckupDraft.forSession(finishedMixed());
      expect(d.canSave, isFalse);
      expect(d.rating, isNull);
      d = d.withRating(0).withRating(6).withRating(-1);
      expect(d.canSave, isFalse);
      d = d.withRating(4);
      expect(d.canSave, isTrue);
      expect(d.rating, 4);
      expect(identical(d.withRating(4), d), isTrue);
      expect(d.withRating(1).rating, 1);
      expect(d.withRating(5).rating, 5);
    });
  });

  group('Antworten und Positionen', () {
    CheckupDraft base() => CheckupDraft.forSession(finishedMixed());

    test('Vierfachwahl: Wahl, Wechsel und erneutes Tippen hebt auf', () {
      CheckupDraft d = base();
      d = d.toggleDifficulty('b', CheckupDifficulty.hard);
      expect(d.blocks[1].difficulty, CheckupDifficulty.hard);
      d = d.toggleDifficulty('b', CheckupDifficulty.easy);
      expect(d.blocks[1].difficulty, CheckupDifficulty.easy);
      d = d.toggleDifficulty('b', CheckupDifficulty.easy);
      expect(d.blocks[1].difficulty, isNull);
      // Vorbelegung ist änderbar und aufhebbar.
      d = d.toggleDifficulty('a', CheckupDifficulty.pain);
      expect(d.blocks[0].difficulty, isNull);
    });

    test('Schwierigkeit bei einer übersprungenen, Grund bei einer erledigten '
        'Übung: wirkungslos', () {
      final CheckupDraft d = base();
      expect(
        identical(d.toggleDifficulty('c', CheckupDifficulty.easy), d),
        isTrue,
      );
      expect(identical(d.toggleSkipReason('b', SkipReason.time), d), isTrue);
      expect(identical(d.toggleSkipReason('zz', SkipReason.time), d), isTrue);
    });

    test('Grund: Wahl, Wechsel, erneutes Tippen hebt auf', () {
      CheckupDraft d = base();
      d = d.toggleSkipReason('d', SkipReason.material);
      expect(d.blocks[3].skipReason, SkipReason.material);
      d = d.toggleSkipReason('d', SkipReason.other);
      expect(d.blocks[3].skipReason, SkipReason.other);
      d = d.toggleSkipReason('d', SkipReason.other);
      expect(d.blocks[3].skipReason, isNull);
    });

    test('„Gewicht erhöht“ nur bei Positionen mit Gewicht (A11); „aus“ ist '
        'keine Angabe, `false` wird nie gesendet', () {
      CheckupDraft d = base();
      expect(d.blocks[0].hasWeight, isFalse, reason: 'Variante ohne Gewicht');
      expect(d.blocks[1].hasWeight, isFalse);
      expect(identical(d.setWeightIncreased('b', true), d), isTrue);
      expect(identical(d.setWeightIncreased('c', true), d), isTrue);

      // Eine erledigte Übung mit Gewicht (ohne Variante).
      SessionState s = start(<SessionItem>[
        const SessionItem(
          itemId: 'w',
          exerciseId: 'ex-w',
          sets: 1,
          reps: 2,
          weightKg: 7.5,
        ),
      ]);
      s = countedSet(s);
      d = CheckupDraft.forSession(s);
      expect(d.blocks.single.hasWeight, isTrue);
      expect(d.toItems(), isEmpty);
      d = d.setWeightIncreased('w', true);
      expect(d.toItems().single['weight_increased'], isTrue);
      d = d.setWeightIncreased('w', false);
      expect(d.toItems(), isEmpty);
      d = d
          .setWeightIncreased('w', true)
          .toggleDifficulty('w', CheckupDifficulty.right);
      expect(d.toItems().single, <String, Object?>{
        'plan_item_id': 'w',
        'exercise_id': 'ex-w',
        'difficulty': 'right',
        'weight_increased': true,
      });
    });

    test('Schlüsselvertrag: jede Position trägt nur die Schlüssel der '
        'Migration (kein weiteres Feld), je plan_item_id einmal', () {
      CheckupDraft d = base()
          .toggleDifficulty('b', CheckupDifficulty.hard)
          .toggleSkipReason('d', SkipReason.time)
          .withRating(2);
      final List<Json> items = d.toItems();
      expect(items, hasLength(4));
      for (final Json i in items) {
        expect(kCheckupItemKeys.containsAll(i.keys), isTrue, reason: '$i');
        expect(i.containsKey('plan_item_id'), isTrue);
        expect(i.values.contains(null), isFalse, reason: 'null fehlt');
      }
      expect(items.map((Json i) => i['plan_item_id']).toSet(), hasLength(4));
      // Erledigt: nie skip_reason; übersprungen: nie difficulty/weight.
      expect(items[1].containsKey('skip_reason'), isFalse);
      expect(items[3].containsKey('difficulty'), isFalse);
      expect(items[3].containsKey('weight_increased'), isFalse);
    });
  });
}
