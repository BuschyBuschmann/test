import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/daily_checkup_draft.dart';
import 'package:curaone/logic/framework.dart' show QuestionStatus;
import 'package:curaone/logic/json_support.dart';
import 'package:curaone/logic/patient_board.dart';
import 'package:curaone/logic/physio_warnings.dart';
import 'package:curaone/logic/session_checkup_draft.dart';
import 'package:flutter_test/flutter_test.dart';

WarningNotice wn(
  String reason,
  String at, {
  bool unseen = true,
  List<String> signs = const <String>[],
}) => WarningNotice(
  reasonCode: reason,
  createdAt: DateTime.parse(at),
  unseen: unseen,
  signIds: signs,
);

ExerciseFeedback fb(
  String id, {
  int easy = 0,
  int right = 0,
  int hard = 0,
  int pain = 0,
  String? name,
  LocalDay? last,
}) => ExerciseFeedback(
  exerciseId: id,
  exerciseName: name ?? id,
  easyCount: easy,
  rightCount: right,
  hardCount: hard,
  painCount: pain,
  lastLocalDay: last,
);

PracticeQuestion q(
  String id,
  String at, {
  QuestionStatus s = QuestionStatus.open,
  String? disc,
}) => PracticeQuestion(
  id: id,
  text: 't$id',
  status: s,
  createdAt: DateTime.parse(at),
  discussedAt: disc == null ? null : DateTime.parse(disc),
);

void main() {
  const LocalDay today = LocalDay(2026, 12, 21);

  group('Kachel 2: Warnmeldungen', () {
    test('ungesehene zuerst, dann neueste, Gleichstand stabil', () {
      final List<WarningNotice> out = orderWarningNotices(<WarningNotice>[
        wn('pain_high', '2026-12-10T10:00:00Z', unseen: false),
        wn('pain_rise', '2026-12-18T10:00:00Z'),
        wn('pain_high', '2026-12-20T10:00:00Z', unseen: false),
        wn('swelling_severe', '2026-12-19T10:00:00Z'),
        wn('mood_low_streak', '2026-12-19T10:00:00Z'),
      ]);
      expect(out.map((WarningNotice n) => n.reasonCode), <String>[
        'swelling_severe',
        'mood_low_streak',
        'pain_rise',
        'pain_high',
        'pain_high',
      ]);
      expect(out[3].createdAt.day, 20);
      expect(unseenNoticeCount(out), 3);
    });

    test('Zeichen-IDs nur der angezeigten ungesehenen, ohne Doppelte', () {
      final List<String> ids = signIdsToMarkSeen(<WarningNotice>[
        wn(
          'mood_low_streak',
          '2026-12-19T10:00:00Z',
          signs: <String>['a', 'b', 'c'],
        ),
        wn(
          'pain_high',
          '2026-12-18T10:00:00Z',
          unseen: false,
          signs: <String>['x'],
        ),
        wn('pain_high', '2026-12-17T10:00:00Z', signs: <String>['c', 'd']),
      ]);
      expect(ids, <String>['a', 'b', 'c', 'd']);
      expect(signIdsToMarkSeen(const <WarningNotice>[]), isEmpty);
      expect(
        signIdsToMarkSeen(<WarningNotice>[
          wn(
            'pain_high',
            '2026-12-18T10:00:00Z',
            unseen: false,
            signs: <String>['x'],
          ),
        ]),
        isEmpty,
      );
    });

    test('Marker: bekannte Gründe, unbekannter Grund bleibt sichtbar', () {
      final WarningSummary s = summarizeUnseenNotices(<WarningNotice>[
        wn('pain_rise', '2026-12-18T10:00:00Z'),
        wn('neu_vom_server', '2026-12-18T10:00:00Z'),
        wn('pain_high', '2026-12-18T10:00:00Z', unseen: false),
      ]);
      expect(s.count, 2);
      expect(s.reasons, <WarningReason>[WarningReason.painRise]);
      expect(s.hasUnknownReason, isTrue);
      expect(
        summarizeUnseenNotices(const <WarningNotice>[]).hasWarning,
        isFalse,
      );
    });

    test(
      'Zeile von v_warning_messages: Tage sortiert, IDs, unbekannter Grund',
      () {
        final WarningNotice n = WarningNotice.fromViewRow(<String, Object?>{
          'reason_code': 'mood_low_streak',
          'created_at': '2026-12-20T08:00:00+00:00',
          'local_days': <Object?>['2026-12-20', '2026-12-18', '2026-12-19'],
          'sign_ids': <Object?>['s1', 's2', 's3'],
          'checkup_ids': <Object?>['c1'],
          'unseen': false,
        });
        expect(n.localDays.first, const LocalDay(2026, 12, 18));
        expect(n.localDays.length, 3);
        expect(n.unseen, isFalse);
        expect(n.reason, WarningReason.moodLowStreak);
        expect(wn('xyz', '2026-12-20T08:00:00Z').reason, isNull);
        expect(n.toString(), 'WarningNotice');
      },
    );

    test('Wohlbefinden: Zeile, leer, Wertebereich, Alter des Check-ups', () {
      final WellbeingSnapshot w = WellbeingSnapshot.fromViewRow(
        <String, Object?>{
          'last_local_day': '2026-12-20',
          'pain': 3,
          'wellbeing': 4,
          'motivation': 2,
          'swelling': 1,
          'limitations': 'mild',
          'mood': 5,
          'unseen_warning_count': 2,
        },
      );
      expect(w.hasCheckup, isTrue);
      expect(w.limitations, DailyLimitation.mild);
      expect(w.unseenWarningCount, 2);
      final WellbeingSnapshot none = WellbeingSnapshot.fromViewRow(
        <String, Object?>{'patient_id': 'p', 'last_local_day': null},
      );
      expect(none.hasCheckup, isFalse);
      expect(none.wellbeing, isNull);
      expect(
        () => WellbeingSnapshot.fromViewRow(<String, Object?>{'mood': 9}),
        throwsA(isA<Object>()),
      );
      expect(
        () => WellbeingSnapshot.fromViewRow(<String, Object?>{
          'limitations': 'x',
        }),
        throwsA(isA<Object>()),
      );
      expect(relativeDay(today, today), RelativeDay.today);
      expect(relativeDay(today.addDays(-1), today), RelativeDay.yesterday);
      expect(relativeDay(today.addDays(-4), today), RelativeDay.earlier);
      expect(relativeDay(today.addDays(1), today), RelativeDay.future);
    });
  });

  group('Kachel 4: Training', () {
    TrainingSince ts(LocalDay from, int days, {DateTime? appt}) =>
        TrainingSince(
          countedFrom: from,
          trainingDays: days,
          lastAppointmentAt: appt,
        );

    test('5 von 6 Tagen; Termin vor 6 Tagen passt zu „von 6 Tagen“', () {
      final DateTime appt = DateTime.utc(2026, 12, 15, 9);
      final TrainingSince t = ts(const LocalDay(2026, 12, 16), 5, appt: appt);
      final TrainingRatio r = trainingRatio(t, today);
      expect(r.appointmentToday, isFalse);
      expect(r.dayCount, 6);
      expect(r.trainingDays, 5);
      expect(daysSinceAppointment(appt, today), 6);
    });

    test('Termin heute: eigener Zustand, kein „0 von 0“', () {
      final DateTime appt = DateTime.utc(2026, 12, 21, 8);
      final TrainingRatio r = trainingRatio(
        ts(const LocalDay(2026, 12, 22), 0, appt: appt),
        today,
      );
      expect(r.appointmentToday, isTrue);
      expect(r.dayCount, 0);
      expect(daysSinceAppointment(appt, today), 0);
    });

    test('Tag nach dem Termin: 0 von 1 ist ein Wert', () {
      final TrainingRatio r = trainingRatio(ts(today, 0), today);
      expect(r.appointmentToday, isFalse);
      expect(r.dayCount, 1);
      expect(r.trainingDays, 0);
    });

    test('mehr Trainingstage als Kalendertage werden gekappt', () {
      expect(trainingRatio(ts(today.addDays(-2), 9), today).trainingDays, 3);
      expect(trainingRatio(ts(today, -1), today).trainingDays, 0);
    });

    test('Termin in der Zukunft: kein „vor N Tagen“', () {
      expect(daysSinceAppointment(DateTime.utc(2026, 12, 25), today), isNull);
      expect(daysSinceAppointment(null, today), isNull);
    });

    test('Bezug kommt aus counted_from_reason, nie aus einer Schätzung', () {
      Map<String, Object?> row(String reason, String from) => <String, Object?>{
        'counted_from': from,
        'counted_from_reason': reason,
        'training_days': 1,
      };
      expect(
        TrainingSince.fromViewRow(row('appointment', '2026-12-16')).basis,
        TrainingBasis.appointment,
      );
      expect(
        TrainingSince.fromViewRow(row('binding', '2026-12-10')).basis,
        TrainingBasis.binding,
      );
      expect(
        TrainingSince.fromViewRow(row('injury_start', '2026-12-12')).basis,
        TrainingBasis.injuryStart,
      );
      expect(
        () => TrainingSince.fromViewRow(row('neu', '2026-12-12')),
        throwsA(isA<UnreadableDataException>()),
      );
      expect(
        () => TrainingSince.fromViewRow(<String, Object?>{
          'counted_from': '2026-12-12',
        }),
        throwsA(isA<UnreadableDataException>()),
      );
    });

    test('Trainingstage: ab Zählbeginn, neueste zuerst, Vertrag der Sicht', () {
      final TrainingDay a = TrainingDay.fromViewRow(<String, Object?>{
        'local_day': '2026-12-18',
        'done_count': 3,
        'planned_count': 4,
        'rating': 4,
      });
      expect(a.plannedCount, 4);
      expect(a.rating, 4);
      final TrainingDay none = TrainingDay.fromViewRow(<String, Object?>{
        'local_day': '2026-12-19',
        'done_count': 2,
        'planned_count': null,
        'rating': null,
      });
      expect(none.plannedCount, isNull);
      expect(none.rating, isNull);
      final TrainingDay old = TrainingDay.fromViewRow(<String, Object?>{
        'local_day': '2026-12-01',
        'done_count': 1,
      });
      final TrainingDay future = TrainingDay.fromViewRow(<String, Object?>{
        'local_day': '2026-12-30',
        'done_count': 1,
      });
      expect(
        trainingDaysSince(
          <TrainingDay>[a, old, none, future],
          const LocalDay(2026, 12, 16),
          today,
        ).map((TrainingDay d) => d.day.toString()),
        <String>['2026-12-19', '2026-12-18'],
      );
      // „3 von 2“ entsteht nie: eine solche Zeile ist unlesbar.
      expect(
        () => TrainingDay.fromViewRow(<String, Object?>{
          'local_day': '2026-12-18',
          'done_count': 3,
          'planned_count': 2,
        }),
        throwsA(isA<UnreadableDataException>()),
      );
      expect(
        () => TrainingDay.fromViewRow(<String, Object?>{
          'local_day': '2026-12-18',
          'done_count': 1,
          'rating': 6,
        }),
        throwsA(isA<UnreadableDataException>()),
      );
      expect(a.toString().contains('3'), isFalse);
    });

    test('Streak veraltet, wenn älter als gestern', () {
      expect(streakIsStale(today, today), isFalse);
      expect(streakIsStale(today.addDays(-1), today), isFalse);
      expect(streakIsStale(today.addDays(-2), today), isTrue);
      expect(streakIsStale(null, today), isFalse);
    });

    test('Zeile der Sicht mit übersprungenen Übungen', () {
      final TrainingSince t = TrainingSince.fromViewRow(<String, Object?>{
        'last_appointment_at': '2026-12-15T09:00:00Z',
        'counted_from': '2026-12-16',
        'counted_from_reason': 'appointment',
        'training_days': 5,
        'streak_after': 12,
        'streak_local_day': '2026-12-17',
        'skipped': <Object?>[
          <String, Object?>{
            'exercise_name': 'Kniebeuge',
            'skip_reason': 'material',
            'local_day': '2026-12-17',
          },
          <String, Object?>{
            'exercise_name': 'Brücke',
            'skip_reason': null,
            'local_day': '2026-12-19',
          },
          <String, Object?>{
            'exercise_name': 'Liegestütz',
            'skip_reason': 'neu',
            'local_day': '2026-12-18',
          },
        ],
      });
      expect(t.streakAfter, 12);
      expect(t.skipped[0].reason, SkipReason.material);
      expect(t.skipped[1].reason, isNull);
      expect(t.skipped[2].reason, isNull);
      expect(
        skippedNewestFirst(t.skipped)
            .map((SkippedExercise s) => s.exerciseName),
        <String>['Brücke', 'Liegestütz', 'Kniebeuge'],
      );
      expect(t.toString(), 'TrainingSince');
    });
  });

  group('Kachel 5: Übungen', () {
    test(
      'Reihenfolge: Schmerz, dann schwer, dann Name; ohne Bewertung weg',
      () {
        final List<ExerciseFeedback> out = orderExerciseFeedback(
          <ExerciseFeedback>[
            fb('z', right: 5, name: 'Zehenstand'),
            fb('a', pain: 1, name: 'Ausfallschritt'),
            fb('b', hard: 3, name: 'Brücke'),
            fb('c', pain: 2, hard: 1, name: 'Kniebeuge'),
            fb('d', pain: 1, hard: 2, name: 'Dehnung'),
            fb('e', name: 'Leer'),
            fb('f', hard: 3, name: 'anfang'),
          ],
        );
        expect(out.map((ExerciseFeedback f) => f.exerciseId), <String>[
          'c',
          'd',
          'a',
          'f',
          'b',
          'z',
        ]);
      },
    );

    test('Kachel: höchstens drei und „und N weitere“', () {
      final ExerciseFeedbackTile t = exerciseFeedbackTile(<ExerciseFeedback>[
        for (int i = 0; i < 7; i++) fb('e$i', pain: i + 1),
      ]);
      expect(t.shown.length, 3);
      expect(t.shown.first.exerciseId, 'e6');
      expect(t.moreCount, 4);
      final ExerciseFeedbackTile few = exerciseFeedbackTile(<ExerciseFeedback>[
        fb('a', right: 1),
      ]);
      expect(few.moreCount, 0);
      expect(exerciseFeedbackTile(const <ExerciseFeedback>[]).isEmpty, isTrue);
    });

    test('häufigste schlechteste Bewertung', () {
      expect(fb('a', pain: 1, hard: 5, right: 9).headline, ExerciseRating.pain);
      expect(fb('a', hard: 2, right: 9).headline, ExerciseRating.hard);
      expect(fb('a', right: 2, easy: 3).headline, ExerciseRating.easy);
      expect(fb('a', right: 3, easy: 3).headline, ExerciseRating.right);
      expect(fb('a', right: 1).headline, ExerciseRating.right);
      expect(fb('a').headline, isNull);
      expect(fb('a', pain: 2).countOf(ExerciseRating.pain), 2);
    });

    test('Fenster: ältere Übungen entfallen, ohne Tag bleibt sie', () {
      final List<ExerciseFeedback> out = feedbackInWindow(<ExerciseFeedback>[
        fb('in', pain: 1, last: today.addDays(-29)),
        fb('out', pain: 1, last: today.addDays(-30)),
        fb('none', pain: 1),
      ], today);
      expect(out.map((ExerciseFeedback f) => f.exerciseId), <String>[
        'in',
        'none',
      ]);
    });

    test(
      'Tageszeile der Sicht: Schlüssel, gelöschte Übung behält ihren Namen',
      () {
        final ExerciseFeedback f = ExerciseFeedback.fromViewRow(
          <String, Object?>{
            'exercise_key': 'x',
            'exercise_id': null,
            'exercise_name': 'Alte Übung',
            'easy_count': 1,
            'right_count': 2,
            'hard_count': 3,
            'pain_count': 4,
            'weight_increased_count': 2,
            'local_day': '2026-12-20',
          },
        );
        expect(f.exerciseId, 'x');
        expect(f.exerciseName, 'Alte Übung');
        expect(f.ratingCount, 10);
        expect(f.weightIncreasedCount, 2);
        expect(f.lastLocalDay, const LocalDay(2026, 12, 20));
        expect(
          () => ExerciseFeedback.fromViewRow(<String, Object?>{
            'exercise_key': 'x',
            'pain_count': -1,
          }),
          throwsA(isA<UnreadableDataException>()),
        );
      },
    );

    test('Tage derselben Übung werden im 30-Tage-Fenster zusammengefasst', () {
      final List<ExerciseFeedback> out = exerciseFeedbackOfDays(
        <ExerciseFeedback>[
          fb('k', pain: 1, last: today.addDays(-3)),
          fb('k', hard: 2, last: today.addDays(-1)),
          fb('k', pain: 5, last: today.addDays(-30)),
          fb('z', right: 1, last: today),
        ],
        today,
      );
      expect(out, hasLength(2));
      final ExerciseFeedback k = out.firstWhere(
        (ExerciseFeedback f) => f.exerciseId == 'k',
      );
      expect(k.painCount, 1);
      expect(k.hardCount, 2);
      expect(k.lastLocalDay, today.addDays(-1));
    });

    test('Zusammenfassen: Name der jüngsten Zeile mit Namen', () {
      ExerciseFeedback named(String name, LocalDay day) => ExerciseFeedback(
        exerciseId: 'k',
        exerciseName: name,
        rightCount: 1,
        lastLocalDay: day,
      );
      final List<ExerciseFeedback> out = mergeExerciseFeedback(
        <ExerciseFeedback>[
          named('Neu', today),
          named('Alt', today.addDays(-5)),
          named('', today.addDays(-6)),
        ],
      );
      expect(out.single.exerciseName, 'Neu');
      expect(out.single.rightCount, 3);
    });
  });

  group('Kachel 7: Fragen', () {
    test('zwei älteste offene, Zahl aller offenen, aus allen Verletzungen', () {
      final QuestionTile t = questionTile(<PracticeQuestion>[
        q('3', '2026-12-03T10:00:00Z'),
        q('1', '2026-10-09T10:00:00Z'),
        q('2', '2026-11-01T10:00:00Z'),
        q('d', '2026-09-01T10:00:00Z', s: QuestionStatus.discussed),
      ]);
      expect(t.openCount, 3);
      expect(t.oldestOpen.map((PracticeQuestion x) => x.id), <String>[
        '1',
        '2',
      ]);
      expect(t.isEmpty, isFalse);
      expect(questionTile(const <PracticeQuestion>[]).isEmpty, isTrue);
    });

    test('Detail: offen älteste zuerst, besprochen neueste zuerst', () {
      final List<PracticeQuestion> all = <PracticeQuestion>[
        q(
          'a',
          '2026-10-09T10:00:00Z',
          s: QuestionStatus.discussed,
          disc: '2026-10-13T10:00:00Z',
        ),
        q(
          'b',
          '2026-10-01T10:00:00Z',
          s: QuestionStatus.discussed,
          disc: '2026-11-13T10:00:00Z',
        ),
        q('c', '2026-10-05T10:00:00Z'),
        q('d', '2026-10-02T10:00:00Z'),
      ];
      expect(
        openQuestionsOldestFirst(all).map((PracticeQuestion x) => x.id),
        <String>['d', 'c'],
      );
      expect(
        discussedQuestionsNewestFirst(all).map((PracticeQuestion x) => x.id),
        <String>['b', 'a'],
      );
    });

    test('Umschalten setzt und löscht Zeit und Physio', () {
      final PracticeQuestion open = q('a', '2026-10-09T10:00:00Z');
      final PracticeQuestion done = open.withDiscussed(
        true,
        at: DateTime.utc(2026, 12, 21),
        byName: 'Anna',
      );
      expect(done.isOpen, isFalse);
      expect(done.discussedByName, 'Anna');
      final PracticeQuestion back = done.withDiscussed(false);
      expect(back.isOpen, isTrue);
      expect(back.discussedAt, isNull);
      expect(back.discussedByName, isNull);
      expect(back.toString(), isNot(contains('ta')));
    });
  });

  group('Kachel 8: Notizen', () {
    PracticeNote note(String id, String at, {String? inj, String? label}) =>
        PracticeNote(
          id: id,
          text: 't$id',
          createdAt: DateTime.parse(at),
          injuryId: inj,
          injuryLabel: label,
        );

    test('neueste zuerst, stabil; leer ergibt null', () {
      final List<PracticeNote> n = notesNewestFirst(<PracticeNote>[
        note('a', '2026-12-01T10:00:00Z'),
        note('b', '2026-12-16T10:00:00Z'),
        note('c', '2026-12-16T10:00:00Z'),
      ]);
      expect(n.map((PracticeNote x) => x.id), <String>['b', 'c', 'a']);
      expect(latestNote(n)!.id, 'b');
      expect(latestNote(const <PracticeNote>[]), isNull);
    });

    test('Verletzungsname nur bei früherer Verletzung', () {
      final PracticeNote old = note(
        'a',
        '2026-12-01T10:00:00Z',
        inj: 'i1',
        label: 'Kreuzband',
      );
      expect(noteShowsInjury(old, 'i2'), isTrue);
      expect(noteShowsInjury(old, 'i1'), isFalse);
      expect(noteShowsInjury(old, null), isTrue);
      expect(noteShowsInjury(note('b', '2026-12-01T10:00:00Z'), 'i2'), isFalse);
      expect(old.toString(), isNot(contains('Kreuzband')));
    });
  });

  test('UTC-Tag eines Zeitpunkts', () {
    expect(utcDayOf(DateTime.utc(2026, 12, 21, 23, 59)), today);
    expect(
      utcDayOf(DateTime.parse('2026-12-22T01:30:00+02:00')),
      const LocalDay(2026, 12, 21),
    );
  });

  group('Zeilen der Sichten (Migration 11)', () {
    test('Meldung: Schmerz und Vortag, Verletzung', () {
      final WarningNotice n = WarningNotice.fromViewRow(<String, Object?>{
        'patient_id': 'p',
        'reason_code': 'pain_rise',
        'injury_id': 'i1',
        'created_at': '2026-12-21T08:00:00+00:00',
        'local_days': <Object?>['2026-12-21'],
        'sign_ids': <Object?>['s1'],
        'checkup_ids': <Object?>['c1'],
        'unseen': true,
        'pain': 7,
        'previous_pain': 3,
      });
      expect(n.pain, 7);
      expect(n.previousPain, 3);
      expect(n.injuryId, 'i1');
      final WarningNotice mood = WarningNotice.fromViewRow(<String, Object?>{
        'reason_code': 'mood_low_streak',
        'created_at': '2026-12-21T08:00:00+00:00',
        'pain': null,
        'previous_pain': null,
      });
      expect(mood.pain, isNull);
      expect(mood.injuryId, isNull);
      expect(
        () => WarningNotice.fromViewRow(<String, Object?>{
          'reason_code': 'pain_high',
          'created_at': '2026-12-21T08:00:00+00:00',
          'pain': 11,
        }),
        throwsA(isA<UnreadableDataException>()),
      );
      expect(n.toString().contains('7'), isFalse);
    });

    test('Check-up-Tag aus v_pain_trend', () {
      final CheckupDay d = CheckupDay.fromViewRow(<String, Object?>{
        'patient_id': 'p',
        'injury_id': 'i',
        'local_day': '2026-12-20',
        'pain': 4,
        'wellbeing': 3,
        'motivation': 2,
        'swelling': 1,
        'limitations': 'mild',
        'mood': 5,
      });
      expect(d.day, const LocalDay(2026, 12, 20));
      expect(d.limitations, DailyLimitation.mild);
      expect(d.painPoint.pain, 4);
      expect(d.toString(), 'CheckupDay');
      expect(
        () => CheckupDay.fromViewRow(<String, Object?>{
          'local_day': '2026-12-20',
          'pain': 4,
          'wellbeing': 3,
          'motivation': 2,
          'swelling': 1,
          'limitations': 'x',
          'mood': 5,
        }),
        throwsA(isA<UnreadableDataException>()),
      );
      final CheckupDay e = CheckupDay.fromViewRow(<String, Object?>{
        'local_day': '2026-12-19',
        'pain': 1,
        'wellbeing': 3,
        'motivation': 2,
        'swelling': 1,
        'limitations': 'none',
        'mood': 5,
      });
      expect(
        checkupsNewestFirst(<CheckupDay>[e, d]).map((CheckupDay c) => c.pain),
        <int>[4, 1],
      );
      expect(painPointsOf(<CheckupDay>[e, d]).map((p) => p.pain), <int>[1, 4]);
    });

    test('Frage aus v_patient_questions', () {
      final PracticeQuestion f = PracticeQuestion.fromViewRow(<String, Object?>{
        'id': 'q1',
        'patient_id': 'p',
        'injury_id': 'i1',
        'injury_label': 'Kreuzband',
        'text': 'Darf ich joggen?',
        'created_at': '2026-10-09T10:00:00+00:00',
        'status': 'discussed',
        'discussed_at': '2026-10-13T10:00:00+00:00',
        'discussed_by': 'u1',
        'discussed_by_name': 'Anna Meyer',
      });
      expect(f.status, QuestionStatus.discussed);
      expect(f.discussedByName, 'Anna Meyer');
      expect(f.injuryLabel, 'Kreuzband');
      expect(f.withDiscussed(false).injuryLabel, 'Kreuzband');
      expect(f.toString().contains('joggen'), isFalse);
      expect(
        () => PracticeQuestion.fromViewRow(<String, Object?>{
          'id': 'q',
          'text': 't',
          'created_at': '2026-10-09T10:00:00+00:00',
          'status': 'weg',
        }),
        throwsA(isA<UnreadableDataException>()),
      );
    });

    test('Notiz aus v_practice_notes, Autor gelöscht', () {
      final PracticeNote n = PracticeNote.fromViewRow(<String, Object?>{
        'id': 'n1',
        'patient_id': 'p',
        'injury_id': 'i1',
        'injury_label': 'Kreuzband',
        'author_id': null,
        'author_name': null,
        'created_at': '2026-12-16T09:00:00+00:00',
        'text': 'Treppe abwärts noch unsicher',
      });
      expect(n.authorName, isNull);
      expect(n.injuryLabel, 'Kreuzband');
      expect(n.toString().contains('Treppe'), isFalse);
      expect(noteShowsInjury(n, 'i2'), isTrue);
      expect(noteShowsInjury(n, 'i1'), isFalse);
    });
  });
}
