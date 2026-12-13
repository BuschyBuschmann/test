// Formate und Ansagen der Session (Brief E-V3-8, 9.2; F2-5b2).
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/session_machine.dart';
import 'package:curaone/logic/streak.dart';
import 'package:curaone/ui/session/session_format.dart';
import 'package:flutter_test/flutter_test.dart';

const LocalDay d0 = LocalDay(2026, 10, 7);

const SessionItem repsItem = SessionItem(
  itemId: 'a',
  exerciseId: 'ex-a',
  exerciseName: 'Übung a',
  sets: 2,
  reps: 3,
  pauseSec: 30,
);

const SessionItem timedItem = SessionItem(
  itemId: 'b',
  exerciseId: 'ex-b',
  exerciseName: 'Übung b',
  sets: 2,
  durationSec: 30,
  pauseSec: 20,
);

SessionState create(DateTime now) => SessionState.create(
  sessionId: 's',
  patientId: 'p',
  startDay: d0,
  now: now,
  streakAtStart: const StreakState(),
  planId: 'plan',
  items: const <SessionItem>[repsItem, timedItem],
  withPacking: false,
);

String nameOf(SessionItem i) => i.exerciseName ?? '';

void main() {
  final DateTime t0 = DateTime(2026, 10, 7, 12);

  test('formatClock: m:ss, ab einer Stunde h:mm:ss', () {
    expect(formatClock(0), '0:00');
    expect(formatClock(9), '0:09');
    expect(formatClock(754), '12:34');
    expect(formatClock(3600), '1:00:00');
    expect(formatClock(3725), '1:02:05');
    expect(formatClock(-4), '0:00');
  });

  test('formatRemaining rundet auf volle Sekunden auf', () {
    expect(formatRemaining(30000), '0:30');
    expect(formatRemaining(29001), '0:30');
    expect(formatRemaining(0), '0:00');
  });

  test('Gesamtzeit-Label in vollen Minuten', () {
    expect(totalMinutes(719), 11);
    expect(S.sessionTotalLabel(12), 'Gesamtzeit, 12 Minuten');
    expect(S.sessionTotalLabel(1), 'Gesamtzeit, 1 Minute');
  });

  test('Ziel erreicht wird genau einmal angesagt', () {
    SessionState s = create(t0);
    s = reduceSession(s, SessionEvent.tapCount, t0);
    s = reduceSession(s, SessionEvent.tapCount, t0);
    final SessionState before = s;
    final SessionState after = reduceSession(s, SessionEvent.tapCount, t0);
    final SessionChange c = sessionChange(before, after, t0, nameOf);
    expect(c.announcements, <String>[S.annGoal]);
    final SessionState over = reduceSession(after, SessionEvent.tapCount, t0);
    expect(sessionChange(after, over, t0, nameOf).announcements, isEmpty);
    // Zählerstand je Tipp wird nicht angesagt.
    expect(
      sessionChange(
        create(t0),
        reduceSession(create(t0), SessionEvent.tapCount, t0),
        t0,
        nameOf,
      ).isEmpty,
      isTrue,
    );
  });

  test('Pause, Fortsetzen, Überspringen, neue Übung', () {
    final SessionState s = create(t0);
    final SessionState paused = reduceSession(s, SessionEvent.pause, t0);
    expect(sessionChange(s, paused, t0, nameOf).announcements, <String>[
      S.annPaused,
    ]);
    final SessionState back = reduceSession(paused, SessionEvent.resume, t0);
    expect(sessionChange(paused, back, t0, nameOf).announcements, <String>[
      S.annResumed,
    ]);
    final SessionState skipped = reduceSession(
      s,
      SessionEvent.skipExercise,
      t0,
    );
    final SessionChange c = sessionChange(s, skipped, t0, nameOf);
    expect(c.snack, S.skippedSnack);
    expect(c.announcements, <String>[
      S.skippedSnack,
      S.annNextExercise(2, 2, 'Übung b'),
    ]);
  });

  test('Zeitübung: läuft, noch 10 Sekunden, Zeit abgelaufen, Satzpause', () {
    SessionState s = reduceSession(create(t0), SessionEvent.skipExercise, t0);
    final SessionState started = reduceSession(s, SessionEvent.startTimer, t0);
    expect(sessionChange(s, started, t0, nameOf).announcements, <String>[
      S.timerRunningAnn,
    ]);
    s = started;
    final DateTime t20 = t0.add(const Duration(seconds: 21));
    final SessionState ten = reduceSession(s, SessionEvent.tick, t20);
    expect(sessionChange(s, ten, t20, nameOf).announcements, <String>[
      S.timerTenLeftAnn,
    ]);
    final DateTime t31 = t0.add(const Duration(seconds: 31));
    final SessionState rest = reduceSession(ten, SessionEvent.tick, t31);
    expect(sessionChange(ten, rest, t31, nameOf).announcements, <String>[
      S.timerEnded,
      S.restAnn(20),
    ]);
    // Vorzeitiges Ende ist kein „Zeit abgelaufen“.
    final SessionState early = reduceSession(
      started,
      SessionEvent.setDone,
      t0.add(const Duration(seconds: 3)),
    );
    expect(
      sessionChange(
        started,
        early,
        t0.add(const Duration(seconds: 3)),
        nameOf,
      ).announcements,
      <String>[S.restAnn(20)],
    );
    // Satzpause vorbei.
    final DateTime t52 = t31.add(const Duration(seconds: 21));
    final SessionState next = reduceSession(rest, SessionEvent.tick, t52);
    expect(sessionChange(rest, next, t52, nameOf).announcements, <String>[
      S.annRestEnd(2, 2),
    ]);
  });
}
