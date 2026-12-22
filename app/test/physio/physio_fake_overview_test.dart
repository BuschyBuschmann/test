// Fake der Übersicht (Migration 11): die Sichten, `mark_warnings_seen`,
// `mark_question_discussed`, Notizen und `start_new_injury` verhalten sich wie
// im Vertrag (`supabase/tests/README.md`, „Hinweise für L7“). Das Fake ist
// kein zweites Sicherheitsmodell; hier steht, was die Controller voraussetzen.
import 'package:curaone/backend/physio_backend.dart';
import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart' show AppointmentAuthor;
import 'package:curaone/logic/injury_history.dart';
import 'package:curaone/logic/new_injury_form.dart';
import 'package:curaone/logic/note_form.dart';
import 'package:curaone/logic/patient_board.dart';
import 'package:curaone/logic/physio_error_kind.dart';
import 'package:curaone/physio/state/physio_errors.dart';
import 'package:flutter_test/flutter_test.dart';

import 'physio_test_support.dart';

const LocalDay kToday = LocalDay(2026, 12, 21);

NewInjuryRequest startRequest({
  String patient = 'pat-jonas',
  String id = 'inj-new',
  String? expected = 'inj-pat-jonas',
  String? label = 'Schulter',
  String? template,
  LocalDay day = kToday,
}) => NewInjuryRequest(
  patientId: patient,
  id: id,
  expectedInjuryId: expected,
  label: label,
  templateId: template,
  localDay: day,
);

Future<PhysioErrorKind> failureOf(Future<Object?> call) async {
  try {
    await call;
  } on BackendFailure catch (f) {
    return physioErrorOf(f);
  }
  throw StateError('kein Fehler');
}

void main() {
  late PhysioFakeBackend fake;

  setUp(() async {
    fake = standardFake();
    await fake.signIn(
      PhysioFakeBackend.annaEmail,
      PhysioFakeBackend.demoPassword,
    );
  });

  group('Kachel 2: Befinden und Meldungen', () {
    test(
      'jüngster Check-up der aktiven Verletzung, ungesehene Meldungen',
      () async {
        final WellbeingSnapshot w = await fake.loadWellbeing('pat-jonas');
        expect(w.lastLocalDay, kToday);
        expect(w.pain, 3);
        expect(w.unseenWarningCount, 1);
        expect((await fake.loadWellbeing('pat-lea')).hasCheckup, isFalse);
      },
    );

    test(
      'Stimmungszeichen eines Eingangs: eine Meldung mit drei Tagen',
      () async {
        final List<WarningNotice> notices = await fake.loadWarningNotices(
          'pat-mia',
        );
        final WarningNotice mood = notices.singleWhere(
          (WarningNotice n) => n.reasonCode == 'mood_low_streak',
        );
        expect(mood.signIds, hasLength(3));
        expect(mood.localDays, <LocalDay>[
          kToday.addDays(-2),
          kToday.addDays(-1),
          kToday,
        ]);
        expect(mood.pain, isNull);
        expect(mood.unseen, isTrue);
        expect(unseenNoticeCount(notices), 1);
        final WarningNotice swelling = notices.singleWhere(
          (WarningNotice n) => n.reasonCode == 'swelling_severe',
        );
        expect(swelling.unseen, isFalse);
      },
    );

    test('Schmerz und Vortag derselben Verletzung', () async {
      final WarningNotice n = (await fake.loadWarningNotices('pat-jonas'))
          .single;
      expect(n.pain, 8);
      expect(n.previousPain, 5);
      expect(n.injuryId, 'inj-pat-jonas');
    });

    test('Sichtbarkeit wie RLS: fremde Praxis liefert nichts', () async {
      expect(await fake.loadWarningNotices('pat-nord'), isEmpty);
      expect((await fake.loadWellbeing('pat-nord')).hasCheckup, isFalse);
      expect(await fake.loadQuestions('pat-nord'), isEmpty);
      expect(await fake.loadNotes('pat-nord'), isEmpty);
      expect(await fake.loadInjuryHistory('pat-nord'), isEmpty);
      expect(await fake.loadTrainingSince('pat-nord'), isNull);
    });
  });

  group('mark_warnings_seen', () {
    test('nur die übergebenen Zeichen dieses Patienten', () async {
      await fake.markWarningsSeen('pat-mia', <String>['w-mood-0', 'w-1']);
      final Map<String, bool> seen = <String, bool>{
        for (final FakeWarningRow w in fake.warnings) w.id: w.seen,
      };
      expect(seen['w-mood-0'], isTrue);
      expect(seen['w-mood-1'], isFalse, reason: 'nicht übergeben: bleibt neu');
      expect(seen['w-1'], isFalse, reason: 'anderer Patient: wirkungslos');
    });

    test('fremder Patient: not_allowed', () async {
      expect(
        await failureOf(fake.markWarningsSeen('pat-nord', <String>[])),
        PhysioErrorKind.notAllowed,
      );
    });
  });

  group('Kachel 3: Schmerz', () {
    test('ab dem Fensterbeginn, aufsteigend, nur diese Verletzung', () async {
      final List<CheckupDay> days = await fake.loadPainTrend(
        'pat-jonas',
        'inj-pat-jonas',
        kToday.addDays(-29),
      );
      expect(days.first.day.isBefore(days.last.day), isTrue);
      expect(days.last.day, kToday);
      expect(
        days.where((CheckupDay d) => d.day == kToday.addDays(-4)),
        isEmpty,
      );
      expect(
        await fake.loadPainTrend(
          'pat-jonas',
          'inj-pat-mia',
          kToday.addDays(-29),
        ),
        isEmpty,
      );
    });
  });

  group('Kachel 4: Training seit dem letzten Termin', () {
    test('Zählbeginn: Tag nach dem letzten Physio-Termin', () async {
      final TrainingSince t = (await fake.loadTrainingSince('pat-jonas'))!;
      expect(t.countedFrom, kToday.addDays(-2));
      expect(t.basis, TrainingBasis.appointment);
      expect(t.trainingDays, 2);
      expect(t.streakAfter, 12);
      expect(t.streakLocalDay, kToday.addDays(-1));
      expect(t.skipped.map((SkippedExercise s) => s.exerciseName), <String>[
        'Wadenheben',
        'Brücke',
      ]);
      expect(t.skipped.last.reason, isNull);
    });

    test(
      'ohne Termin zählt der Tag der ersten Bindung, nicht der letzten',
      () async {
        fake.appointments.removeWhere(
          (String _, (String, PhysioAppointment) a) => a.$1 == 'pat-jonas',
        );
        final FakePatientRow p = fake.patients['pat-jonas']!;
        p.firstBoundAt = DateTime.utc(2026, 12, 10, 12);
        p.boundAt = DateTime.utc(2026, 12, 18, 12); // Gerätewechsel
        TrainingSince t = (await fake.loadTrainingSince('pat-jonas'))!;
        expect(t.basis, TrainingBasis.binding);
        expect(t.countedFrom, const LocalDay(2026, 12, 10));
        // Bindung vor Beginn der Verletzung: der Beginn gilt.
        p.firstBoundAt = DateTime.utc(2026, 10, 1, 12);
        t = (await fake.loadTrainingSince('pat-jonas'))!;
        expect(t.basis, TrainingBasis.injuryStart);
        expect(t.countedFrom, fake.injuries['inj-pat-jonas']!.startedOn);
        // Nie gebunden: ebenfalls der Beginn der Verletzung.
        p
          ..firstBoundAt = null
          ..boundAt = null;
        t = (await fake.loadTrainingSince('pat-jonas'))!;
        expect(t.basis, TrainingBasis.injuryStart);
      },
    );

    test('Termin heute: Zählbeginn liegt nach heute', () async {
      fake.appointments['ap-own'] = (
        'pat-jonas',
        PhysioAppointment(
          id: 'ap-own',
          startsAt: kNow.subtract(const Duration(hours: 1)),
          title: 'Heute',
          author: AppointmentAuthor.physio,
          createdBy: 'ph-anna',
        ),
      );
      final TrainingSince t = (await fake.loadTrainingSince('pat-jonas'))!;
      expect(t.countedFrom, kToday.addDays(1));
      expect(trainingRatio(t, kToday).appointmentToday, isTrue);
    });

    test(
      'Trainingstage ab dem Zählbeginn mit „von geplant“ und Bewertung',
      () async {
        final List<TrainingDay> days = await fake.loadTrainingDays(
          'pat-jonas',
          'inj-pat-jonas',
          kToday.addDays(-2),
        );
        expect(days.map((TrainingDay d) => d.day), <LocalDay>[
          kToday.addDays(-2),
          kToday.addDays(-1),
        ]);
        expect(
          days.every((TrainingDay d) => d.plannedCount! >= d.doneCount),
          isTrue,
        );
      },
    );
  });

  group('Kachel 5 bis 8', () {
    test('Bewertungen je Tag und Übung, gelöschte Übung mit Namen', () async {
      final List<ExerciseFeedback> rows = await fake.loadExerciseFeedback(
        'pat-jonas',
        'inj-pat-jonas',
        kToday.addDays(-29),
      );
      final List<ExerciseFeedback> merged = exerciseFeedbackOfDays(
        rows,
        kToday,
      );
      final ExerciseFeedback knee = merged.singleWhere(
        (ExerciseFeedback f) => f.exerciseId == 'ex-kniebeuge',
      );
      expect(knee.painCount, 1);
      expect(knee.hardCount, 1);
      expect(knee.rightCount, 2);
      expect(knee.weightIncreasedCount, 1);
      expect(
        merged.map((ExerciseFeedback f) => f.exerciseName),
        contains('Gelöschte Übung'),
      );
      expect(
        merged
            .singleWhere((ExerciseFeedback f) => f.exerciseId == 'ex-bruecke')
            .painCount,
        0,
        reason: 'die Schmerzmeldung von vor 40 Tagen liegt außerhalb',
      );
    });

    test('Plan und Phasen samt Zahl der Übungen', () async {
      final InjuryRecord r = (await fake.loadPlanPhases(
        'pat-jonas',
        'inj-pat-jonas',
      ))!;
      expect(r.phases, hasLength(2));
      expect(r.itemCounts.values.fold<int>(0, (int a, int b) => a + b), 3);
      expect(r.phaseSummary(kToday).isLastPhase, isTrue);
      expect(await fake.loadPlanPhases('pat-jonas', 'inj-pat-mia'), isNull);
    });

    test(
      'Fragen aller Verletzungen mit Namen, Notizen neueste zuerst',
      () async {
        final List<PracticeQuestion> q = await fake.loadQuestions('pat-jonas');
        expect(q.map((PracticeQuestion x) => x.id), <String>[
          'q-3',
          'q-1',
          'q-2',
        ]);
        expect(q.first.discussedByName, 'Anna Meyer');
        expect(q.first.injuryLabel, 'Kreuzband');
        final List<PracticeNote> n = await fake.loadNotes('pat-jonas');
        expect(n.map((PracticeNote x) => x.id), <String>['n-2', 'n-1']);
        expect(n.first.authorName, 'Ben Ott');
      },
    );
  });

  group('mark_question_discussed', () {
    test(
      'setzen, Zeit und Physio; zurücknehmen; gleicher Zustand ohne Wirkung',
      () async {
        await fake.setQuestionDiscussed('q-1', true);
        FakeQuestionRow q = fake.questions['q-1']!;
        expect(q.discussed, isTrue);
        expect(q.discussedBy, 'ph-anna');
        expect(q.discussedAt, kNow);
        fake.signInAs('ph-ben');
        await fake.setQuestionDiscussed('q-1', true);
        expect(fake.questions['q-1']!.discussedBy, 'ph-anna');
        await fake.setQuestionDiscussed('q-1', false);
        q = fake.questions['q-1']!;
        expect(q.discussed, isFalse);
        expect(q.discussedBy, isNull);
      },
    );

    test('unbekannte und fremde ID gleich beantwortet', () async {
      expect(
        await failureOf(fake.setQuestionDiscussed('gibt-es-nicht', true)),
        PhysioErrorKind.notAllowed,
      );
      fake.questions['q-nord'] = FakeQuestionRow(
        id: 'q-nord',
        patientId: 'pat-nord',
        injuryId: 'inj-pat-nord',
        text: 'x',
        createdAt: kNow,
      );
      expect(
        await failureOf(fake.setQuestionDiscussed('q-nord', true)),
        PhysioErrorKind.notAllowed,
      );
    });
  });

  group('Notiz anlegen', () {
    test('Autor, Zeit und Verletzung kommen vom Server', () async {
      await fake.addNote(
        'pat-jonas',
        const NoteRequest(id: 'n-new', text: 'Hallo'),
      );
      final FakeNoteRow n = fake.notes['n-new']!;
      expect(n.authorId, 'ph-anna');
      expect(n.createdAt, kNow);
      expect(n.injuryId, 'inj-pat-jonas');
    });

    test(
      'doppelte ID ist die Wiederholung: Erfolg, keine zweite Notiz',
      () async {
        const NoteRequest r = NoteRequest(id: 'n-new', text: 'Hallo');
        await fake.addNote('pat-jonas', r);
        await fake.addNote('pat-jonas', r);
        expect(
          fake.notes.values.where((FakeNoteRow n) => n.text == 'Hallo'),
          hasLength(1),
        );
      },
    );

    test(
      'Text: leer (auch NBSP), zu lang, Grenze 2000; fremder Patient',
      () async {
        expect(
          await failureOf(
            fake.addNote(
              'pat-jonas',
              const NoteRequest(id: 'a', text: '\u00A0\u000B'),
            ),
          ),
          PhysioErrorKind.invalidText,
        );
        expect(
          await failureOf(
            fake.addNote('pat-jonas', NoteRequest(id: 'b', text: 'x' * 2001)),
          ),
          PhysioErrorKind.textTooLong,
        );
        await fake.addNote('pat-jonas', NoteRequest(id: 'c', text: 'x' * 2000));
        expect(
          await failureOf(
            fake.addNote('pat-nord', const NoteRequest(id: 'd', text: 'x')),
          ),
          PhysioErrorKind.notAllowed,
        );
      },
    );

    test(
      'Patient ohne aktive Verletzung: zuletzt gestartete (Lücke)',
      () async {
        await fake.addNote(
          'pat-ida',
          const NoteRequest(id: 'n-ida', text: 'x'),
        );
        expect(fake.notes['n-ida']!.injuryId, 'inj-pat-ida');
      },
    );
  });

  group('start_new_injury', () {
    test(
      'schließt die aktive Verletzung und ihren Plan, legt neue an',
      () async {
        await fake.startNewInjury(startRequest());
        final FakeInjuryRow old = fake.injuries['inj-pat-jonas']!;
        expect(old.closedOn, kToday);
        expect(fake.plans['plan-pat-jonas']!.closed, isTrue);
        final FakeInjuryRow created = fake.injuries['inj-new']!;
        expect(created.startedOn, kToday);
        expect(created.referenceDate, kToday);
        expect(created.closedOn, isNull);
        final FakePlanRow plan = fake.plans.values.singleWhere(
          (FakePlanRow p) => p.injuryId == 'inj-new',
        );
        expect(plan.phases, isEmpty);
        expect(plan.closed, isFalse);
      },
    );

    test('Name leer: aus der Vorlage; Vorlage kopiert Phasen', () async {
      await fake.startNewInjury(
        startRequest(label: '  ', template: 'tpl-kreuzband'),
      );
      expect(fake.injuries['inj-new']!.label, 'Kreuzband');
      final FakePlanRow plan = fake.plans.values.singleWhere(
        (FakePlanRow p) => p.injuryId == 'inj-new',
      );
      expect(plan.phases, hasLength(2));
    });

    test(
      'Wiederholung gleicher ID: Erfolg ohne Wirkung; anderer Patient: Fehler',
      () async {
        await fake.startNewInjury(startRequest());
        await fake.startNewInjury(startRequest(label: 'Anderes'));
        expect(
          fake.injuries.values.where(
            (FakeInjuryRow i) => i.patientId == 'pat-jonas',
          ),
          hasLength(2),
        );
        expect(
          await failureOf(
            fake.startNewInjury(
              startRequest(patient: 'pat-mia', expected: 'inj-pat-mia'),
            ),
          ),
          PhysioErrorKind.idempotencyMismatch,
        );
      },
    );

    test(
      'Konflikt: erwartete Verletzung ist nicht mehr aktiv, nichts geändert',
      () async {
        await fake.startNewInjury(startRequest());
        expect(
          await failureOf(fake.startNewInjury(startRequest(id: 'inj-zwei'))),
          PhysioErrorKind.conflict,
        );
        expect(fake.injuries.containsKey('inj-zwei'), isFalse);
        expect(fake.injuries['inj-new']!.closedOn, isNull);
      },
    );

    test(
      'Eingaben: Name oder Vorlage, Tag ±1, fremde Vorlage, fremder Patient',
      () async {
        expect(
          await failureOf(fake.startNewInjury(startRequest(label: ' '))),
          PhysioErrorKind.invalidPayload,
        );
        expect(
          await failureOf(
            fake.startNewInjury(startRequest(day: kToday.addDays(2))),
          ),
          PhysioErrorKind.invalidLocalDay,
        );
        expect(
          await failureOf(
            fake.startNewInjury(
              startRequest(label: null, template: 'tpl-nord'),
            ),
          ),
          PhysioErrorKind.foreignId,
        );
        expect(
          await failureOf(
            fake.startNewInjury(
              startRequest(patient: 'pat-nord', expected: 'inj-pat-nord'),
            ),
          ),
          PhysioErrorKind.notAllowed,
        );
      },
    );

    test('Check-up von heute folgt der neuen Verletzung, pain_rise über die Grenze entfällt', () async {
      fake.warnings.add(
        FakeWarningRow(
          id: 'w-rise',
          patientId: 'pat-jonas',
          reasonCode: 'pain_rise',
          localDay: kToday,
          dailyCheckupId: 'dc-pat-jonas-0',
        ),
      );
      await fake.startNewInjury(startRequest());
      final FakeCheckupRow today = fake.checkups.singleWhere(
        (FakeCheckupRow c) => c.id == 'dc-pat-jonas-0',
      );
      expect(today.injuryId, 'inj-new');
      final FakeCheckupRow yesterday = fake.checkups.singleWhere(
        (FakeCheckupRow c) => c.id == 'dc-pat-jonas-1',
      );
      expect(yesterday.injuryId, 'inj-pat-jonas');
      expect(
        fake.warnings.any((FakeWarningRow w) => w.id == 'w-rise'),
        isFalse,
      );
      expect(
        fake.warnings.any((FakeWarningRow w) => w.id == 'w-1'),
        isTrue,
        reason: 'pain_high bleibt',
      );
      // Kacheln 2 bis 6 zeigen die neue Verletzung.
      expect(
        (await fake.loadPlanPhases('pat-jonas', 'inj-new'))!.phases,
        isEmpty,
      );
      final TrainingSince t = (await fake.loadTrainingSince('pat-jonas'))!;
      expect(t.trainingDays, 0);
    });

    test(
      'jeder Patientenstatus; Fragen und Notizen bleiben bei ihrer Verletzung',
      () async {
        await fake.startNewInjury(
          startRequest(patient: 'pat-eva', expected: 'inj-pat-eva'),
        );
        expect(fake.injuries['inj-new']!.patientId, 'pat-eva');
        await fake.startNewInjury(startRequest(id: 'inj-j'));
        expect(fake.questions['q-1']!.injuryId, 'inj-pat-jonas');
        // Fragen aller Verletzungen bleiben in Kachel 7.
        expect(await fake.loadQuestions('pat-jonas'), hasLength(3));
      },
    );
  });

  group('Historie', () {
    test(
      'je Verletzung eine Zeile mit Phasen, Trainingstagen, Notizen',
      () async {
        final List<InjuryRecord> rows = await fake.loadInjuryHistory('pat-mia');
        expect(rows, hasLength(2));
        final InjuryRecord old = rows.singleWhere(
          (InjuryRecord r) => r.injuryId == 'inj-pat-mia-alt',
        );
        expect(old.isActive, isFalse);
        expect(old.phases, hasLength(2));
        expect(old.trainingDays, 4);
        expect(old.noteCount, 1);
        final List<InjurySummary> s = summarizeHistory(rows, kToday);
        expect(s.first.isActive, isTrue);
      },
    );

    test(
      'Detail: Schmerzverlauf aufsteigend, Notizen der Verletzung',
      () async {
        final InjuryDetail d = await fake.loadInjuryDetail(
          'pat-mia',
          'inj-pat-mia-alt',
        );
        expect(d.pain, hasLength(5));
        expect(d.pain.first.day.isBefore(d.pain.last.day), isTrue);
        expect(d.notes.single.id, 'n-mia-alt');
        expect(
          (await fake.loadInjuryDetail('pat-mia', 'inj-pat-jonas')).pain,
          isEmpty,
        );
      },
    );
  });

  test('Verzögerung je Operation und Zähler', () async {
    fake.setLatency('loadNotes', const Duration(milliseconds: 30));
    final Stopwatch sw = Stopwatch()..start();
    await fake.loadNotes('pat-jonas');
    expect(sw.elapsedMilliseconds, greaterThanOrEqualTo(25));
    expect(fake.calls['loadNotes'], 1);
    fake.setLatency('loadNotes', Duration.zero);
  });
}
