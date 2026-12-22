// Physio-Szenarien: Patientenübersicht, Kachel-Details, Notiz, Historie und
// „Neue Verletzung“ (F2-8d, Brief E-V3-11, UI-L7-46). Die Übersicht selbst ist
// `ph-patient` (Jonas, verbunden, alle Kacheln gefüllt); hier stehen die
// übrigen Zustände. Nur Prüfumgebung.
import '../backend/physio_backend.dart';
import '../l10n/strings_physio_de.dart';
import '../logic/clock.dart';
import '../logic/framework.dart';
import '../logic/patient_board.dart';
import 'physio_fake_backend.dart';
import 'physio_preview.dart';
import 'scenarios_physio_support.dart';

const String _jonas = 'pat-jonas';
const String _mia = 'Mia Brandt';

/// Operationen, aus denen die Kacheln 2 bis 8 laden.
const List<String> _boardOps = <String>[
  'loadWellbeing',
  'loadWarningNotices',
  'loadPainTrend',
  'loadTrainingSince',
  'loadTrainingDays',
  'loadExerciseFeedback',
  'loadPlanPhases',
  'loadQuestions',
  'loadNotes',
];

/// Mehr Text als im Standard (Messfall UI-L7-2): vier Warngründe, zwei lange
/// Fragen, lange Notiz; dazu die vier bewerteten Übungen der Standarddaten
/// (drei und „und 1 weitere“).
void stressOverview(PhysioFakeBackend f) {
  final LocalDay today = LocalDay.from(kPhysioPreviewNow);
  for (final (String id, String code, int d) in <(String, String, int)>[
    ('w-s1', 'pain_rise', 2),
    ('w-s2', 'swelling_severe', 3),
    ('w-s3', 'mood_low_streak', 4),
  ]) {
    f.warnings.add(
      FakeWarningRow(
        id: id,
        patientId: _jonas,
        reasonCode: code,
        localDay: today.addDays(-d),
        dailyCheckupId: 'dc-pat-jonas-$d',
      ),
    );
  }
  f.questions['q-lang-1'] = FakeQuestionRow(
    id: 'q-lang-1',
    patientId: _jonas,
    injuryId: 'inj-pat-jonas',
    text:
        'Darf ich beim Treppensteigen schon das volle Gewicht auf das linke '
        'Bein legen oder soll ich noch eine Woche mit dem Geländer gehen?',
    createdAt: kPhysioPreviewNow.subtract(const Duration(days: 1)),
  );
  f.questions['q-lang-2'] = FakeQuestionRow(
    id: 'q-lang-2',
    patientId: _jonas,
    injuryId: 'inj-pat-jonas',
    text:
        'Ist es in Ordnung, wenn ich am Wochenende eine kurze Radtour mache, '
        'obwohl das Knie abends manchmal noch dick wird?',
    createdAt: kPhysioPreviewNow.subtract(const Duration(days: 2)),
  );
  f.notes['n-lang'] = FakeNoteRow(
    id: 'n-lang',
    patientId: _jonas,
    injuryId: 'inj-pat-jonas',
    text:
        'Belastung langsam steigern. Treppe abwärts noch unsicher, deshalb '
        'zuerst Standwaage und Ausfallschritt ohne Gewicht. Nächste Woche '
        'Krafttest und danach die Gewichte an der Kniebeuge neu festlegen.',
    createdAt: kPhysioPreviewNow.subtract(const Duration(hours: 3)),
    authorId: 'ph-anna',
  );
}

/// Ein Warnzeichen mit einem Grund, den diese App-Version nicht kennt.
void _unknownWarning(PhysioFakeBackend f) {
  f.warnings.add(
    FakeWarningRow(
      id: 'w-unknown',
      patientId: _jonas,
      reasonCode: 'neuer_grund',
      localDay: LocalDay.from(kPhysioPreviewNow).addDays(-1),
      dailyCheckupId: 'dc-pat-jonas-1',
    ),
  );
}

/// Jonas verbunden, aber ohne jede Meldung, ohne Plan-Phasen und ohne
/// Training: alle Kacheln zeigen ihren Leertext.
void _emptyOverview(PhysioFakeBackend f) {
  f.checkups.removeWhere((FakeCheckupRow c) => c.patientId == _jonas);
  f.trainingDays.removeWhere(
    (FakeScoped<TrainingDay> t) => t.patientId == _jonas,
  );
  f.skipped.removeWhere(
    (FakeScoped<SkippedExercise> t) => t.patientId == _jonas,
  );
  f.feedback.removeWhere(
    (FakeScoped<ExerciseFeedback> t) => t.patientId == _jonas,
  );
  f.streaks.removeWhere((FakeStreakRow s) => s.patientId == _jonas);
  f.questions.removeWhere(
    (String _, FakeQuestionRow q) => q.patientId == _jonas,
  );
  f.notes.removeWhere((String _, FakeNoteRow n) => n.patientId == _jonas);
  f.warnings.removeWhere((FakeWarningRow w) => w.patientId == _jonas);
  final FakePlanRow plan = f.plans['plan-pat-jonas']!;
  plan.phases = <Phase>[];
  plan.items = <PlanItem>[];
  plan.currentPhaseId = null;
}

/// Ein Physio-Termin heute früh (Kachel 4: „Letzter Termin war heute“).
void _appointmentToday(PhysioFakeBackend f) {
  f.appointments['ap-today'] = (
    _jonas,
    PhysioAppointment(
      id: 'ap-today',
      startsAt: kPhysioPreviewNow.subtract(const Duration(hours: 1)),
      title: 'Training',
      author: AppointmentAuthor.physio,
      createdBy: 'ph-anna',
    ),
  );
}

/// Kein Termin: Kachel 4 zählt ab der Verbindung.
void _noAppointment(PhysioFakeBackend f) {
  f.appointments.removeWhere(
    (String _, (String, PhysioAppointment) a) => a.$1 == _jonas,
  );
}

/// Ida ohne Verletzung (Historie leer).
void _noInjuries(PhysioFakeBackend f) {
  f.injuries.removeWhere(
    (String _, FakeInjuryRow i) => i.patientId == 'pat-ida',
  );
  f.plans.removeWhere((String _, FakePlanRow p) => p.patientId == 'pat-ida');
}

/// Ein anderer Physio hat die Verletzung inzwischen gewechselt.
Future<void> _switchedElsewhere(PhysioWorld w) async {
  final LocalDay today = LocalDay.from(kPhysioPreviewNow);
  final FakeInjuryRow old = w.fake.injuries['inj-pat-jonas']!;
  old.closedOn = today;
  w.fake.plans['plan-pat-jonas']!.closed = true;
  w.fake.injuries['inj-fremd'] = FakeInjuryRow(
    id: 'inj-fremd',
    patientId: _jonas,
    label: 'Meniskus',
    referenceDate: today,
    startedOn: today,
  );
}

/// Aufruf aller Lade-Operationen der Kacheln scheitert einmal.
void _failBoard(PhysioFakeBackend f, Object failure) {
  for (final String op in _boardOps) {
    f.failNext(op, failure);
  }
}

/// Eine Notiz von gut 2000 Zeichen (Grenze: 2000).
String _tooLongNote() => List<String>.filled(260, 'Belastung').join(' ');

const String _noteText =
    'Kniebeuge sauber, Treppe abwärts noch unsicher. Nächste Woche Krafttest.';

final List<PhysioScenario> kPhysioOverviewScenarios = <PhysioScenario>[
  // --- Übersicht: Zustände ---------------------------------------------------
  PhysioScenario(
    'ph-ov-stress',
    prepare: stressOverview,
    steps: openPatientSteps(kJonas),
  ),
  PhysioScenario(
    'ph-ov-warn-unknown',
    prepare: _unknownWarning,
    steps: openPatientSteps(kJonas),
  ),
  PhysioScenario('ph-ov-mood', steps: openPatientSteps(_mia, practice: true)),
  PhysioScenario(
    'ph-ov-empty',
    prepare: _emptyOverview,
    steps: openPatientSteps(kJonas),
  ),
  PhysioScenario(
    'ph-ov-appt-today',
    prepare: _appointmentToday,
    steps: openPatientSteps(kJonas),
  ),
  PhysioScenario(
    'ph-ov-no-appointment',
    prepare: _noAppointment,
    steps: openPatientSteps(kJonas),
  ),
  PhysioScenario(
    'ph-ov-error-one',
    prepare: (PhysioFakeBackend f) =>
        f.failNext('loadPainTrend', PhysioFakeBackend.offline),
    steps: openPatientSteps(kJonas),
  ),
  PhysioScenario(
    'ph-ov-error-all',
    prepare: (PhysioFakeBackend f) => _failBoard(f, PhysioFakeBackend.timeout),
    steps: openPatientSteps(kJonas),
  ),
  PhysioScenario(
    'ph-ov-error-all-offline',
    prepare: (PhysioFakeBackend f) => _failBoard(f, PhysioFakeBackend.offline),
    steps: openPatientSteps(kJonas),
  ),
  PhysioScenario(
    'ph-ov-stale',
    steps: <PhysioStep>[
      ...openPatientSteps(kJonas),
      // Erst wenn die Kacheln Werte haben, scheitert das Aktualisieren.
      const PhysioStep.waitFor('Darf ich wieder joggen?', contains: true),
      const PhysioStep.pause(15),
      PhysioStep.run((PhysioWorld w) async {
        _failBoard(w.fake, PhysioFakeBackend.offline);
      }),
      const PhysioStep.tap(SP.refreshOverview),
      const PhysioStep.waitFor('Nicht aktuell', contains: true),
    ],
  ),
  PhysioScenario(
    'ph-ov-loading',
    loops: true,
    prepare: (PhysioFakeBackend f) {
      for (final String op in _boardOps) {
        f.hold(op);
      }
    },
    steps: <PhysioStep>[const PhysioStep.tap(kJonas)],
  ),
  PhysioScenario(
    'ph-patient-main-physio-loading',
    loops: true,
    prepare: (PhysioFakeBackend f) => f.hold('loadPracticePhysios'),
    steps: <PhysioStep>[
      ...openPatientSteps(kJonas),
      const PhysioStep.tap(SP.rowMainPhysio),
    ],
  ),

  // --- Kachel-Details --------------------------------------------------------
  PhysioScenario(
    'ph-ov-detail-wellbeing',
    steps: <PhysioStep>[
      ...openTileSteps(kJonas, SP.tileWellbeing),
      const PhysioStep.waitFor(SP.groupNew),
    ],
  ),
  PhysioScenario(
    'ph-ov-detail-wellbeing-mood',
    steps: <PhysioStep>[
      ...openTileSteps(_mia, SP.tileWellbeing, practice: true),
      const PhysioStep.waitFor(SP.groupSeen),
    ],
  ),
  PhysioScenario(
    'ph-ov-detail-pain',
    steps: <PhysioStep>[
      ...openTileSteps(kJonas, SP.tilePain),
      const PhysioStep.waitFor(SP.allValues),
    ],
  ),
  PhysioScenario(
    'ph-ov-detail-training',
    steps: <PhysioStep>[
      ...openTileSteps(kJonas, SP.tileTrainingAppointment),
      const PhysioStep.waitFor(SP.skippedHeading),
    ],
  ),
  PhysioScenario(
    'ph-ov-detail-exercises',
    steps: <PhysioStep>[
      ...openTileSteps(kJonas, SP.tileExercises),
      const PhysioStep.waitFor(SP.last30Days),
    ],
  ),
  PhysioScenario(
    'ph-ov-detail-phase',
    steps: <PhysioStep>[
      ...openTileSteps(kJonas, SP.tilePhase),
      const PhysioStep.waitFor(SP.currentPhaseMark),
    ],
  ),
  PhysioScenario(
    'ph-ov-detail-questions',
    steps: <PhysioStep>[
      ...openTileSteps(kJonas, SP.tileQuestions),
      const PhysioStep.waitFor(SP.groupOpen),
    ],
  ),
  PhysioScenario(
    'ph-ov-detail-questions-marked',
    steps: <PhysioStep>[
      ...openTileSteps(kJonas, SP.tileQuestions),
      const PhysioStep.tap(SP.markDiscussed),
      const PhysioStep.pause(12),
    ],
  ),
  PhysioScenario(
    'ph-ov-detail-questions-saving',
    loops: true,
    prepare: (PhysioFakeBackend f) => f.hold('setQuestionDiscussed'),
    steps: <PhysioStep>[
      ...openTileSteps(kJonas, SP.tileQuestions),
      const PhysioStep.tap(SP.markDiscussed),
    ],
  ),
  PhysioScenario(
    'ph-ov-detail-questions-error',
    prepare: (PhysioFakeBackend f) =>
        f.failNext('setQuestionDiscussed', PhysioFakeBackend.offline),
    steps: <PhysioStep>[
      ...openTileSteps(kJonas, SP.tileQuestions),
      const PhysioStep.tap(SP.markDiscussed),
      const PhysioStep.waitFor(SP.questionSaveFailed),
    ],
  ),
  PhysioScenario(
    'ph-ov-detail-empty',
    prepare: _emptyOverview,
    steps: <PhysioStep>[
      ...openTileSteps(kJonas, SP.tileQuestions),
      const PhysioStep.waitFor(SP.noOpenQuestions),
    ],
  ),

  // --- Notiz -------------------------------------------------------------------
  PhysioScenario(
    'ph-ov-note',
    steps: <PhysioStep>[
      ...openTileSteps(kJonas, SP.tileNote),
      const PhysioStep.waitFor(SP.noteNew),
    ],
  ),
  PhysioScenario(
    'ph-ov-note-filled',
    steps: <PhysioStep>[
      ...openTileSteps(kJonas, SP.tileNote),
      const PhysioStep.waitFor(SP.noteNew),
      const PhysioStep.type(0, _noteText),
      const PhysioStep.pause(6),
    ],
  ),
  PhysioScenario(
    'ph-ov-note-too-long',
    steps: <PhysioStep>[
      ...openTileSteps(kJonas, SP.tileNote),
      const PhysioStep.waitFor(SP.noteNew),
      PhysioStep.type(0, _tooLongNote()),
      const PhysioStep.pause(6),
    ],
  ),
  PhysioScenario(
    'ph-ov-note-error',
    prepare: (PhysioFakeBackend f) =>
        f.failNext('addNote', PhysioFakeBackend.timeout),
    steps: <PhysioStep>[
      ...openTileSteps(kJonas, SP.tileNote),
      const PhysioStep.waitFor(SP.noteNew),
      const PhysioStep.type(0, _noteText),
      const PhysioStep.tap(SP.noteSave),
      const PhysioStep.waitFor(SP.noteSaveFailed),
    ],
  ),
  PhysioScenario(
    'ph-ov-note-saving',
    loops: true,
    prepare: (PhysioFakeBackend f) => f.hold('addNote'),
    steps: <PhysioStep>[
      ...openTileSteps(kJonas, SP.tileNote),
      const PhysioStep.waitFor(SP.noteNew),
      const PhysioStep.type(0, _noteText),
      const PhysioStep.tap(SP.noteSave),
    ],
  ),
  PhysioScenario(
    'ph-ov-note-saved',
    steps: <PhysioStep>[
      ...openTileSteps(kJonas, SP.tileNote),
      const PhysioStep.waitFor(SP.noteNew),
      const PhysioStep.type(0, _noteText),
      const PhysioStep.tap(SP.noteSave),
      const PhysioStep.waitFor(SP.noteSaved),
    ],
  ),
  PhysioScenario(
    'ph-ov-note-discard',
    steps: <PhysioStep>[
      ...openTileSteps(kJonas, SP.tileNote),
      const PhysioStep.waitFor(SP.noteNew),
      const PhysioStep.type(0, _noteText),
      const PhysioStep.tap(SP.close, nth: -1),
      const PhysioStep.waitFor(SP.discardTitle),
    ],
  ),

  // --- Historie ----------------------------------------------------------------
  PhysioScenario('ph-hist-one', steps: openHistorySteps(kJonas)),
  PhysioScenario('ph-hist-many', steps: openHistorySteps(_mia, practice: true)),
  PhysioScenario(
    'ph-hist-empty',
    prepare: _noInjuries,
    steps: openHistorySteps(kIda),
  ),
  PhysioScenario('ph-hist-data-deleted', steps: openHistorySteps(kEva)),
  PhysioScenario(
    'ph-hist-loading',
    loops: true,
    prepare: (PhysioFakeBackend f) => f.hold('loadInjuryHistory'),
    steps: <PhysioStep>[
      ...openPatientSteps(kJonas),
      const PhysioStep.tap(SP.historyTitle),
    ],
  ),
  PhysioScenario(
    'ph-hist-error',
    prepare: (PhysioFakeBackend f) =>
        f.failNext('loadInjuryHistory', PhysioFakeBackend.timeout),
    steps: openHistorySteps(kJonas),
  ),
  PhysioScenario(
    'ph-hist-detail',
    steps: <PhysioStep>[
      ...openHistorySteps(_mia, practice: true),
      const PhysioStep.tap('Schulter'),
      const PhysioStep.waitFor(SP.painCourse),
    ],
  ),
  PhysioScenario(
    'ph-hist-detail-active',
    steps: <PhysioStep>[
      ...openHistorySteps(kJonas),
      const PhysioStep.tap('Kreuzband'),
      const PhysioStep.waitFor(SP.painCourse),
    ],
  ),

  // --- Neue Verletzung ----------------------------------------------------------
  PhysioScenario('ph-ni', steps: openNewInjurySteps(kJonas)),
  PhysioScenario(
    'ph-ni-filled',
    steps: <PhysioStep>[
      ...openNewInjurySteps(kJonas),
      const PhysioStep.type(0, 'Meniskus'),
      const PhysioStep.pause(6),
    ],
  ),
  PhysioScenario(
    'ph-ni-dialog',
    steps: newInjuryConfirmSteps(kJonas, 'Kreuzband'),
  ),
  PhysioScenario(
    'ph-ni-saving',
    loops: true,
    prepare: (PhysioFakeBackend f) => f.hold('startNewInjury'),
    steps: <PhysioStep>[
      ...newInjuryConfirmSteps(kJonas, 'Kreuzband'),
      const PhysioStep.tap(SP.newInjuryCreate, nth: -1),
    ],
  ),
  PhysioScenario(
    'ph-ni-error',
    prepare: (PhysioFakeBackend f) =>
        f.failNext('startNewInjury', PhysioFakeBackend.timeout),
    steps: <PhysioStep>[
      ...newInjuryConfirmSteps(kJonas, 'Kreuzband'),
      const PhysioStep.tap(SP.newInjuryCreate, nth: -1),
      const PhysioStep.waitFor(SP.newInjuryFailed),
    ],
  ),
  PhysioScenario(
    'ph-ni-switched',
    steps: <PhysioStep>[
      ...newInjuryConfirmSteps(kJonas, 'Kreuzband'),
      PhysioStep.run(_switchedElsewhere),
      const PhysioStep.tap(SP.newInjuryCreate, nth: -1),
      const PhysioStep.waitFor(SP.injurySwitchedTitle),
    ],
  ),
  PhysioScenario(
    'ph-ni-created',
    steps: <PhysioStep>[
      ...newInjuryConfirmSteps(kJonas, 'Kreuzband'),
      const PhysioStep.tap(SP.newInjuryCreate, nth: -1),
      const PhysioStep.waitFor(SP.newInjuryCreated),
    ],
  ),
  PhysioScenario(
    'ph-ni-discard',
    steps: <PhysioStep>[
      ...openNewInjurySteps(kJonas),
      const PhysioStep.type(0, 'Meniskus'),
      const PhysioStep.tap(SP.close, nth: -1),
      const PhysioStep.waitFor(SP.discardTitle),
    ],
  ),
];
