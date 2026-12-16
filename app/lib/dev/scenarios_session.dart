// Szenarien „Geführte Session“ (F2-5b3; Plan f2-5, Brief E-V3-8). Präfix `se-`.
//
// Alle Szenarien sind App-Szenarien im **Backend-Modus** (`AppSeed.bound`) wie
// die `sh-*`: die echte App mit gebundenem Patienten, Sitzung über einem
// Fake-Backend im Arbeitsspeicher, Start auf Heute. Die Session entsteht über
// die echten Wege (Tipps auf „Training starten“, „Los geht’s“, den Zähler,
// „Start“, „Pause“ usw.); nur die Zeit wird vorgespult
// (`previewAdvance`: die Uhr des Szenarios steht sonst still, damit jedes Bild
// deterministisch bleibt) und „Training fortsetzen“ stammt aus einer
// gespeicherten Session (`BoundSeed.storedSession`, wie nach einem Neustart).
//
// Plan (Heute ist Mittwoch, 7. Oktober 2026, Zeitwahl 20 Minuten): drei
// gelistete Übungen (5 + 4 + 2 Minuten), eine vierte (Brücke, 12 Minuten)
// passt nicht mehr hinein und ist Tausch-Kandidat; eine leichtere Variante der
// Kniebeuge ist hinterlegt.
//
// - **Kniebeuge am Stuhl** (Z): 3 Sätze zu 12 Wiederholungen (Zähler), Variante,
//   Material Stuhl.
// - **Wandsitzen** (T): 3 Sätze zu 30 Sekunden (Zeitübung), Material Handtuch
//   und Stuhl, keine Variante.
// - **Wadendehnung** (S): Sätze ohne Zahl, kein Material.
//
// Die Reihenfolge der Übungen in der Session folgt der Plan-Position; die
// Szenarien, die mit der Zeit- oder der Satz-Übung beginnen, tauschen die
// Positionen (kein Überspringen vorab: kein Hinweis „Übung übersprungen“ im
// Bild).
import '../l10n/strings_de.dart';
import '../logic/app_state.dart';
import '../logic/clock.dart';
import '../logic/framework.dart';
import '../logic/session_machine.dart';
import '../logic/streak.dart' show StreakState;
import '../theme/cura_component_metrics.dart' show CuraTodayDim;
import 'preview_backend.dart';
import 'preview_script.dart';
import 'preview_texts.dart';
import 'scenario_core.dart';
import 'scenario_support.dart';

// ---------------------------------------------------------------------------
// Plan
// ---------------------------------------------------------------------------

/// Reihenfolge der Übungen in der Session.
enum _Order {
  /// Zählen, Zeit, Sätze ohne Zahl.
  standard,

  /// Zeit zuerst (Zeit bereit, läuft, letzte 10 s, Pausiert mit Zeit).
  timedFirst,

  /// Sätze ohne Zahl zuerst (Übung ohne Zahl, Übung geschafft).
  setsFirst,
}

/// Übungen des Katalogs: Name und Material.
const Map<String, (String, List<String>)> _catalog =
    <String, (String, List<String>)>{
      'i1': ('Kniebeuge am Stuhl', <String>['Stuhl']),
      'i2': ('Wandsitzen', <String>['Handtuch', 'Stuhl']),
      'i3': ('Wadendehnung', <String>[]),
      'i4': ('Brücke', <String>[]),
      'i5': ('Kniebeuge am Stuhl leicht', <String>['Stuhl']),
    };

/// Plan-Positionen der aktuellen Phase `p2`.
List<PlanItem> _items(
  _Order order, {
  required int stretchSets,
  bool quick = false,
  bool weight = false,
  String phase = 'p2',
}) {
  final List<String> sequence = switch (order) {
    _Order.standard => <String>['i1', 'i2', 'i3'],
    _Order.timedFirst => <String>['i2', 'i1', 'i3'],
    _Order.setsFirst => <String>['i3', 'i1', 'i2'],
  };
  PlanItem item(String id, int position) => switch (id) {
    'i1' => PlanItem(
      id: 'i1',
      phaseId: phase,
      exerciseId: 'ex-i1',
      position: position,
      sets: quick ? 2 : 3,
      reps: quick ? 4 : 12,
      weightKg: weight ? 5 : null,
    ),
    'i2' => PlanItem(
      id: 'i2',
      phaseId: phase,
      exerciseId: 'ex-i2',
      position: position,
      sets: quick ? 2 : 3,
      durationSec: quick ? 10 : 30,
    ),
    _ => PlanItem(
      id: 'i3',
      phaseId: phase,
      exerciseId: 'ex-i3',
      position: position,
      sets: stretchSets,
    ),
  };
  return <PlanItem>[
    for (int i = 0; i < sequence.length; i++) item(sequence[i], i),
    // Passt nicht mehr in die Zeitwahl (12 Minuten): Tausch-Kandidat. In den
    // kurzen Plänen (Abschluss, Check-up) fehlt er.
    if (!quick)
      PlanItem(
        id: 'i4',
        phaseId: phase,
        exerciseId: 'ex-i4',
        position: 3,
        sets: 3,
        reps: 48,
      ),
    // Leichtere Variante der Kniebeuge (nicht gelistet).
    PlanItem(
      id: 'i5',
      phaseId: phase,
      exerciseId: 'ex-i5',
      position: 4,
      sets: quick ? 2 : 3,
      reps: quick ? 3 : 10,
      easierVariantOf: 'i1',
    ),
  ];
}

/// Die Daten eines Szenarios: Plan und erledigte Einheiten.
class _Plan {
  _Plan(
    ScenarioEnv env, {
    _Order order = _Order.standard,
    int stretchSets = 2,
    bool onlyStuhl = false,
    bool quick = false,
    bool weight = false,
    List<String>? completed,
    String phase = 'p2',
  }) : framework = _framework(
         env,
         _items(
           order,
           stretchSets: stretchSets,
           quick: quick,
           weight: weight,
           phase: phase,
         ),
         onlyStuhl: onlyStuhl,
         phase: phase,
       ),
       done = completed ?? _standardDone;

  final Framework framework;

  /// Erledigte Einheiten: Phase 1 erledigt, Phase 2: Woche 1 erledigt, Woche 2
  /// begonnen (wie `sh-*`), wenn nichts anderes verlangt ist.
  final List<String> done;

  static final List<String> _standardDone = <String>[
    for (int w = 1; w <= 4; w++) ...<String>[
      for (int d = 1; d <= 3; d++) 'p1-w$w-d$d',
      'p1-w$w-goal',
    ],
    'p1-end',
    for (int d = 1; d <= 3; d++) 'p2-w1-d$d',
    'p2-w1-goal',
    'p2-w2-d1',
  ];
}

Framework _framework(
  ScenarioEnv env,
  List<PlanItem> items, {
  bool onlyStuhl = false,
  String phase = 'p2',
}) {
  final LocalDay today = scenarioToday(env);
  final LocalDay reference = today.addDays(-7 * 5);
  return Framework(
    patient: PatientInfo(
      id: kPreviewPatientId,
      firstName: PreviewTexts.nameValue,
      boundAt: env.now.toUtc().subtract(const Duration(days: 60)),
    ),
    injury: Injury(
      id: 'injury-1',
      label: PreviewTexts.boundInjury,
      referenceDate: reference,
      startedOn: reference,
    ),
    plan: Plan(
      id: 'plan-1',
      injuryId: 'injury-1',
      version: 1,
      currentPhaseId: phase,
      closed: false,
      phases: <Phase>[
        for (int i = 0; i < 3; i++)
          Phase(
            id: 'p${i + 1}',
            position: i,
            title: S.icebergPhaseTab(i + 1),
            plannedWeeks: 4,
          ),
      ],
      items: items,
    ),
    exercises: <Exercise>[
      for (final MapEntry<String, (String, List<String>)> e in _catalog.entries)
        Exercise(
          id: 'ex-${e.key}',
          name: e.value.$1,
          description:
              'Aufrecht stehen, Füße hüftbreit. Langsam beugen und wieder '
              'strecken, das Knie bleibt über dem Fuß.',
          materials: onlyStuhl && e.key == 'i2' ? const <String>[] : e.value.$2,
          locations: const <String>['home'],
        ),
    ],
    treaters: const <Treater>[],
    appointments: const <Appointment>[],
    history: const <HistoryEntry>[],
  );
}

// ---------------------------------------------------------------------------
// Gespeicherte Session („Training fortsetzen“)
// ---------------------------------------------------------------------------

/// Eine Session, die vor 12 Minuten begann: die Kniebeuge ist erledigt (drei
/// Sätze zu 12), die Wandsitz-Übung ist die aktuelle (Zeit bereit). Die
/// Sitzung stellt sie beim Start pausiert wieder her.
SessionState _stored(ScenarioEnv env, _Plan plan) {
  final DateTime t0 = env.now.subtract(const Duration(minutes: 12));
  final List<PlanItem> listed = <PlanItem>[
    for (final PlanItem i in plan.framework.plan!.items)
      if (i.id == 'i1' || i.id == 'i2' || i.id == 'i3') i,
  ]..sort((PlanItem a, PlanItem b) => a.position.compareTo(b.position));
  SessionItem of(PlanItem p, String itemId) => SessionItem.fromPlan(
    itemId: itemId,
    exerciseId: p.exerciseId,
    exerciseName: _catalog[p.exerciseId.substring(3)]!.$1,
    sets: p.sets,
    reps: p.reps,
    durationSec: p.durationSec,
    pauseSec: p.pauseSec,
  );
  final PlanItem easier = plan.framework.plan!.items.firstWhere(
    (PlanItem i) => i.id == 'i5',
  );
  final List<SessionItem> items = <SessionItem>[
    for (final PlanItem i in listed)
      i.id == 'i1'
          ? SessionItem.fromPlan(
              itemId: i.id,
              exerciseId: i.exerciseId,
              exerciseName: _catalog['i1']!.$1,
              sets: i.sets,
              reps: i.reps,
              variant: of(easier, 'i1'),
            )
          : of(i, i.id),
  ];
  SessionState s = SessionState.create(
    sessionId: '22222222-2222-4222-8222-222222222222',
    patientId: kPreviewPatientId,
    startDay: scenarioToday(env),
    now: t0,
    streakAtStart: streakActive(env),
    planId: 'plan-1',
    planVersion: 1,
    phaseId: 'p2',
    items: items,
    withPacking: false,
  );
  DateTime at = t0;
  for (int set = 0; set < 3; set++) {
    for (int rep = 0; rep < 12; rep++) {
      at = at.add(const Duration(seconds: 3));
      s = reduceSession(s, SessionEvent.tapCount, at);
    }
    at = at.add(const Duration(seconds: 5));
    s = reduceSession(s, SessionEvent.setDone, at);
    if (set < 2) {
      at = at.add(const Duration(seconds: 5));
      s = reduceSession(s, SessionEvent.skipRest, at);
    }
  }
  return s;
}

// ---------------------------------------------------------------------------
// Seeds und Wege
// ---------------------------------------------------------------------------

/// Profil -> Darstellung -> Kartenstapel, Sheet schließen, zurück zu Heute
/// (Heute D über den echten Weg, wie `scenarios_today_plan.dart`).
final List<String> _toCards = <String>[
  S.navProfile,
  S.profileRowLabel(S.profileRowDisplay, null),
  S.todayViewCards,
  S.close,
  S.navToday,
];

AppSeed _seed(
  ScenarioEnv env,
  _Plan plan, {
  List<String> taps = const <String>[],
  bool cards = false,
  bool stored = false,
  bool freshStreak = false,
  CheckupSendSeed checkupSend = CheckupSendSeed.normal,
}) {
  final AppState state = boundState(
    pathState(
      env,
      streak: freshStreak ? const StreakState() : streakActive(env),
      completed: plan.done,
    ),
    env.now,
  );
  return AppSeed(
    state: state,
    bound: BoundSeed(
      framework: plan.framework,
      storedSession: stored ? _stored(env, plan) : null,
      checkupSend: checkupSend,
    ),
    taps: <String>[if (cards) ..._toCards, ...taps],
  );
}

/// Beschriftung des Startknopfs auf Heute: „Training starten, 3 Übungen
/// offen“ (Knopf mit Meta, drei Übungen sind gelistet).
final String _startLabel = S.labelWithValue(
  S.trainingStart,
  S.openExercises(3),
);

/// „Training starten“ (Heute) bis zur Packliste.
final List<String> _start = <String>[_startLabel];

/// Bis zur ersten Übung (mit Material über die Packliste).
final List<String> _go = <String>[_startLabel, S.packGo];

/// Zählt [n] Wiederholungen auf dem Zähler mit dem Ziel 12.
List<String> _count(int n) => <String>[
  for (int x = 0; x < n; x++) S.counterValue(x, 12),
];

/// Zeile der Packliste „Stuhl“ (für Kniebeuge und Wandsitzen).
String _packStuhl() => S.packSwapLabel('Stuhl');

/// Zählt [n] Wiederholungen auf dem Zähler mit dem Ziel [goal].
List<String> _countTo(int n, int goal) => <String>[
  for (int x = 0; x < n; x++) S.counterValue(x, goal),
];

/// Kurzer Plan (`quick`): Kniebeuge 2 × 4 Wdh. (mit Gewicht 5 kg, wenn
/// `weight`), Wandsitzen 2 × 10 s, Wadendehnung 1 Satz.
final List<String> _squatQuick = <String>[
  ..._countTo(4, 4),
  S.setDone,
  S.restSkip,
  ..._countTo(4, 4),
  S.setDone,
  S.continueNext,
];
final List<String> _wallQuick = <String>[
  S.timerStart,
  previewAdvance(11),
  S.restSkip,
  S.timerStart,
  previewAdvance(11),
  S.continueNext,
];
final List<String> _stretchQuick = <String>[S.setDone, S.continueNext];

/// Label des Kästchens der Übung [name] auf Heute, noch offen.
String _tick(String name) => S.exerciseCheckLabel(name, false);

Scenario _se(
  String id,
  AppSeedBuilder seed, {
  bool nav = false,
  bool primary = false,
}) => Scenario(
  id: id,
  app: seed,
  expectsNav: nav,
  expectsPrimary: primary,
  primaryBarBelowScale: primary ? CuraTodayDim.buttonAlongFromScale : null,
);

/// Szenarien dieses Bereichs, in der Reihenfolge der Kontaktbögen.
final List<Scenario> kSessionScenarios = <Scenario>[
  // --- Heute: Training starten und fortsetzen (A und D) ---------------------
  _se(
    'se-today-start',
    (ScenarioEnv env) => _seed(env, _Plan(env)),
    nav: true,
    primary: true,
  ),
  _se(
    'se-today-start-d',
    (ScenarioEnv env) => _seed(env, _Plan(env), cards: true),
    nav: true,
  ),
  _se(
    'se-today-resume',
    (ScenarioEnv env) {
      final _Plan p = _Plan(env);
      return _seed(env, p, stored: true);
    },
    nav: true,
    primary: true,
  ),
  _se('se-today-resume-d', (ScenarioEnv env) {
    final _Plan p = _Plan(env);
    return _seed(env, p, stored: true, cards: true);
  }, nav: true),

  // --- Packliste -------------------------------------------------------------
  _se('se-pack', (ScenarioEnv env) => _seed(env, _Plan(env), taps: _start)),
  _se(
    'se-pack-checked',
    (ScenarioEnv env) => _seed(
      env,
      _Plan(env),
      taps: <String>[
        ..._start,
        S.packRowLabel(
          'Stuhl',
          S.packFor('Kniebeuge am Stuhl, Wandsitzen'),
          false,
        ),
      ],
    ),
  ),
  // Tausch einer einzelnen Übung (Handtuch fehlt): Snackbar „Getauscht“.
  _se(
    'se-pack-swapped',
    (ScenarioEnv env) => _seed(
      env,
      _Plan(env),
      taps: <String>[..._start, S.packSwapLabel('Handtuch')],
    ),
  ),
  // Das einzige Material fehlt und die Übung wird getauscht: die Liste ist
  // leer („Kein Material nötig“).
  _se(
    'se-pack-empty',
    (ScenarioEnv env) => _seed(
      env,
      _Plan(env, onlyStuhl: true),
      taps: <String>[..._start, _packStuhl()],
    ),
  ),
  // Sheet „Welche Übung tauschen?“ (zwei Übungen brauchen den Stuhl).
  _se(
    'se-swap-sheet',
    (ScenarioEnv env) =>
        _seed(env, _Plan(env), taps: <String>[..._start, _packStuhl()]),
  ),

  // --- Übung: Zählen ----------------------------------------------------------
  _se('se-count-0', (ScenarioEnv env) => _seed(env, _Plan(env), taps: _go)),
  _se(
    'se-count-run',
    (ScenarioEnv env) =>
        _seed(env, _Plan(env), taps: <String>[..._go, ..._count(5)]),
  ),
  _se(
    'se-count-goal',
    (ScenarioEnv env) =>
        _seed(env, _Plan(env), taps: <String>[..._go, ..._count(12)]),
  ),
  // Satzpause nach dem ersten Satz, zwölf Sekunden später.
  _se(
    'se-rest',
    (ScenarioEnv env) => _seed(
      env,
      _Plan(env),
      taps: <String>[..._go, ..._count(12), S.setDone, previewAdvance(12)],
    ),
  ),

  // --- Übung: Zeit -----------------------------------------------------------
  _se(
    'se-time-ready',
    (ScenarioEnv env) =>
        _seed(env, _Plan(env, order: _Order.timedFirst), taps: _go),
  ),
  _se(
    'se-time-run',
    (ScenarioEnv env) => _seed(
      env,
      _Plan(env, order: _Order.timedFirst),
      taps: <String>[..._go, S.timerStart, previewAdvance(12)],
    ),
  ),
  // Letzte zehn Sekunden: 22 von 30 Sekunden sind vorbei.
  _se(
    'se-time-ten',
    (ScenarioEnv env) => _seed(
      env,
      _Plan(env, order: _Order.timedFirst),
      taps: <String>[..._go, S.timerStart, previewAdvance(22)],
    ),
  ),

  // --- Übung ohne Zahl, geschafft --------------------------------------------
  _se(
    'se-sets-only',
    (ScenarioEnv env) =>
        _seed(env, _Plan(env, order: _Order.setsFirst), taps: _go),
  ),
  // „Übung geschafft“ (1,2 s lang, danach die nächste Übung).
  _se(
    'se-done',
    (ScenarioEnv env) => _seed(
      env,
      _Plan(env, order: _Order.setsFirst, stretchSets: 1),
      taps: <String>[..._go, S.setDone],
    ),
  ),

  // --- Pausiert ---------------------------------------------------------------
  _se(
    'se-paused',
    (ScenarioEnv env) =>
        _seed(env, _Plan(env), taps: <String>[..._go, ..._count(3), S.pause]),
  ),
  _se(
    'se-paused-time',
    (ScenarioEnv env) => _seed(
      env,
      _Plan(env, order: _Order.timedFirst),
      taps: <String>[..._go, S.timerStart, previewAdvance(12), S.pause],
    ),
  ),

  // --- Training beenden? ------------------------------------------------------
  _se(
    'se-end-none',
    (ScenarioEnv env) =>
        _seed(env, _Plan(env), taps: <String>[..._go, S.close]),
  ),
  // Mit Erledigtem: die erste Übung (ein Satz ohne Zahl) ist geschafft.
  _se(
    'se-end-done',
    (ScenarioEnv env) => _seed(
      env,
      _Plan(env, order: _Order.setsFirst, stretchSets: 1),
      taps: <String>[..._go, S.setDone, S.continueNext, S.close],
    ),
  ),

  // --- Schmerz melden ---------------------------------------------------------
  _se(
    'se-pain-variant',
    (ScenarioEnv env) =>
        _seed(env, _Plan(env), taps: <String>[..._go, S.reportPain]),
  ),
  _se(
    'se-pain-none',
    (ScenarioEnv env) => _seed(
      env,
      _Plan(env, order: _Order.timedFirst),
      taps: <String>[..._go, S.reportPain],
    ),
  ),
  // Nach „Leichtere Variante“: Chip „Leichtere Variante“, Satz 1 von 3.
  _se(
    'se-variant',
    (ScenarioEnv env) => _seed(
      env,
      _Plan(env),
      taps: <String>[..._go, S.reportPain, S.painVariant],
    ),
  ),
];

// ---------------------------------------------------------------------------
// Abschluss (`ab-*`) und Check-up nach der Einheit (`cn-*`), F2-5c3
// ---------------------------------------------------------------------------

AppSeed _quickSeed(
  ScenarioEnv env, {
  List<String> taps = const <String>[],
  bool weight = false,
  bool cards = false,
  bool freshStreak = false,
  List<String>? completed,
  String phase = 'p2',
  CheckupSendSeed checkupSend = CheckupSendSeed.normal,
}) => _seed(
  env,
  _Plan(
    env,
    quick: true,
    stretchSets: 1,
    weight: weight,
    completed: completed,
    phase: phase,
  ),
  taps: taps,
  cards: cards,
  freshStreak: freshStreak,
  checkupSend: checkupSend,
);

/// Die ganze Session über die echten Wege: Packliste, 19 Minuten, alle drei
/// Übungen. Danach öffnet sich der Abschluss von selbst (nach „Übung
/// geschafft“).
final List<String> _fullRun = _fullRunFrom(_go);

/// Wie [_fullRun], Start über den Knopf von Heute D (ohne Meta).
final List<String> _fullRunD = _fullRunFrom(<String>[
  S.trainingStart,
  S.packGo,
]);

List<String> _fullRunFrom(List<String> start) => <String>[
  ...start,
  previewAdvance(18 * 60),
  ..._squatQuick,
  ..._wallQuick,
  ..._stretchQuick,
];

/// Der Abschluss mit einer übersprungenen Übung: Kniebeuge erledigt, die
/// beiden anderen übersprungen („1 von 3“).
final List<String> _partialRun = <String>[
  ..._go,
  previewAdvance(18 * 60),
  ..._squatQuick,
  S.skipExerciseLabel,
  S.skipExerciseLabel,
];

/// Einheiten bis zum Ziel-Training einer Woche (Phase 2, Woche 2).
final List<String> _untilWeekGoal = <String>[
  ..._Plan._standardDone,
  'p2-w2-d2',
  'p2-w2-d3',
];

/// … bis zum Phasen-Abschluss von Phase 2.
final List<String> _untilPhaseEnd = <String>[
  ..._Plan._standardDone,
  'p2-w2-d2',
  'p2-w2-d3',
  'p2-w2-goal',
  for (int w = 3; w <= 4; w++) ...<String>[
    for (int d = 1; d <= 3; d++) 'p2-w$w-d$d',
    'p2-w$w-goal',
  ],
];

/// … bis zum Return to Sport (alle drei Phasen).
final List<String> _untilBoss = <String>[
  ..._untilPhaseEnd,
  'p2-end',
  for (int w = 1; w <= 4; w++) ...<String>[
    for (int d = 1; d <= 3; d++) 'p3-w$w-d$d',
    'p3-w$w-goal',
  ],
  'p3-end',
];

/// Weiter zum Check-up (Sheet).
final List<String> _toSheet = <String>[..._fullRun, S.toCheckup];
final List<String> _partialToSheet = <String>[..._partialRun, S.toCheckup];

/// Die Zeile „Details je Übung?“ (zugeklappt).
final String _detailsRow = S.cuDetailsLabel(false);

/// Gesicht [i] (1 bis 5) der Pflichtfrage.
String _rate(int i) => S.ratingLabel(
  <String>[S.rating1, S.rating2, S.rating3, S.rating4, S.rating5][i - 1],
  i,
  false,
);

/// Wahl [i] (1 bis 4) der Vierfachwahl.
String _diff(String word, int i) => S.stepLabel(word, i, 4, false);

/// Session mit „Schmerz melden“ -> „Leichtere Variante“ bei der Kniebeuge,
/// danach die übrigen Übungen bis zum Check-up.
final List<String> _painRun = <String>[
  ..._go,
  S.reportPain,
  S.painVariant,
  previewAdvance(18 * 60),
  ..._countTo(3, 3),
  S.setDone,
  S.restSkip,
  ..._countTo(3, 3),
  S.setDone,
  S.continueNext,
  ..._wallQuick,
  ..._stretchQuick,
  S.toCheckup,
];

/// Szenarien des Abschlusses und des Check-ups.
final List<Scenario> kAbschlussScenarios = <Scenario>[
  // --- Abschluss -------------------------------------------------------------
  _se('ab-guided', (ScenarioEnv env) => _quickSeed(env, taps: _fullRun)),
  _se(
    'ab-guided-partial',
    (ScenarioEnv env) => _quickSeed(env, taps: _partialRun),
  ),
  _se(
    'ab-today-all',
    (ScenarioEnv env) => _quickSeed(
      env,
      taps: <String>[
        _tick('Kniebeuge am Stuhl'),
        _tick('Wandsitzen'),
        _tick('Wadendehnung'),
        S.finishedToday,
      ],
    ),
  ),
  _se(
    'ab-today-early',
    (ScenarioEnv env) => _quickSeed(
      env,
      taps: <String>[_tick('Kniebeuge am Stuhl'), S.finishedTodayEarlyLabel(2)],
    ),
  ),
  _se(
    'ab-streak-one',
    (ScenarioEnv env) => _quickSeed(env, taps: _fullRun, freshStreak: true),
  ),
  _se(
    'ab-week-goal',
    (ScenarioEnv env) =>
        _quickSeed(env, taps: _fullRun, completed: _untilWeekGoal),
  ),
  _se(
    'ab-phase-done',
    (ScenarioEnv env) =>
        _quickSeed(env, taps: _fullRun, completed: _untilPhaseEnd),
  ),
  _se(
    'ab-rts',
    (ScenarioEnv env) =>
        _quickSeed(env, taps: _fullRun, completed: _untilBoss, phase: 'p3'),
  ),

  // --- Check-up nach der Einheit (Sheet über dem Abschluss) -------------------
  _se('cn-empty', (ScenarioEnv env) => _quickSeed(env, taps: _toSheet)),
  _se(
    'cn-rating',
    (ScenarioEnv env) => _quickSeed(env, taps: <String>[..._toSheet, _rate(4)]),
  ),
  // Details aufgeklappt, nichts gewählt (zwei erledigte Übungen mit Gewicht
  // bei der Kniebeuge).
  _se(
    'cn-details',
    (ScenarioEnv env) => _quickSeed(
      env,
      weight: true,
      taps: <String>[..._toSheet, _rate(4), _detailsRow],
    ),
  ),
  // Antworten in den Details: „passend“, „Gewicht erhöht“ an.
  _se(
    'cn-details-set',
    (ScenarioEnv env) => _quickSeed(
      env,
      weight: true,
      taps: <String>[
        ..._toSheet,
        _rate(4),
        _detailsRow,
        _diff(S.diffRight, 2),
        S.displaySwitchLabel(S.weightIncreased, false),
      ],
    ),
  ),
  // Übersprungene Übungen: Gründe als Zeilen, einer gewählt.
  _se(
    'cn-skipped',
    (ScenarioEnv env) => _quickSeed(
      env,
      taps: <String>[
        ..._partialToSheet,
        _rate(3),
        _detailsRow,
        S.stepLabel(S.skipTime, 1, 4, false),
      ],
    ),
  ),
  // „Schmerz melden“ -> „Leichtere Variante“: die Details klappen von selbst
  // auf, „Schmerz“ ist vorgewählt.
  _se('cn-pain-prefill', (ScenarioEnv env) => _quickSeed(env, taps: _painRun)),
  // Speichern ausgelöst: Abschluss und Sheet schließen, Heute zeigt den
  // Eintrag (hier ohne Hänger: gesendet).
  _se(
    'cn-saved',
    (ScenarioEnv env) =>
        _quickSeed(env, taps: <String>[..._toSheet, _rate(4), S.cuSave]),
    nav: true,
  ),
  _se(
    'cn-saved-d',
    (ScenarioEnv env) => _quickSeed(
      env,
      cards: true,
      taps: <String>[..._fullRunD, S.toCheckup, _rate(4), S.cuSave],
    ),
    nav: true,
  ),
  _se(
    'cn-entry-sending',
    (ScenarioEnv env) => _quickSeed(
      env,
      checkupSend: CheckupSendSeed.sending,
      taps: <String>[..._toSheet, _rate(4), S.cuSave],
    ),
    nav: true,
  ),
  _se(
    'cn-entry-waiting',
    (ScenarioEnv env) => _quickSeed(
      env,
      checkupSend: CheckupSendSeed.waiting,
      taps: <String>[..._toSheet, _rate(4), S.cuSave],
    ),
    nav: true,
  ),
  // „Später“ im Abschluss: Heute zeigt den Eintrag mit „Los“.
  _se(
    'cn-entry-offered',
    (ScenarioEnv env) => _quickSeed(env, taps: <String>[..._fullRun, S.later]),
    nav: true,
  ),
  _se(
    'cn-entry-offered-d',
    (ScenarioEnv env) =>
        _quickSeed(env, cards: true, taps: <String>[..._fullRunD, S.later]),
    nav: true,
  ),
  // Weg „Fertig für heute“ mit einer erledigten Übung: nur sie steht in den
  // Details (keine übersprungenen Übungen ohne geführte Session).
  _se(
    'cn-today-details',
    (ScenarioEnv env) => _quickSeed(
      env,
      weight: true,
      taps: <String>[
        _tick('Kniebeuge am Stuhl'),
        S.finishedTodayEarlyLabel(2),
        S.toCheckup,
        _rate(5),
        _detailsRow,
      ],
    ),
  ),
];
