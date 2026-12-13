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
List<PlanItem> _items(_Order order, {required int stretchSets}) {
  final List<String> sequence = switch (order) {
    _Order.standard => <String>['i1', 'i2', 'i3'],
    _Order.timedFirst => <String>['i2', 'i1', 'i3'],
    _Order.setsFirst => <String>['i3', 'i1', 'i2'],
  };
  PlanItem item(String id, int position) => switch (id) {
    'i1' => PlanItem(
      id: 'i1',
      phaseId: 'p2',
      exerciseId: 'ex-i1',
      position: position,
      sets: 3,
      reps: 12,
    ),
    'i2' => PlanItem(
      id: 'i2',
      phaseId: 'p2',
      exerciseId: 'ex-i2',
      position: position,
      sets: 3,
      durationSec: 30,
    ),
    _ => PlanItem(
      id: 'i3',
      phaseId: 'p2',
      exerciseId: 'ex-i3',
      position: position,
      sets: stretchSets,
    ),
  };
  return <PlanItem>[
    for (int i = 0; i < sequence.length; i++) item(sequence[i], i),
    // Passt nicht mehr in die Zeitwahl (12 Minuten): Tausch-Kandidat.
    const PlanItem(
      id: 'i4',
      phaseId: 'p2',
      exerciseId: 'ex-i4',
      position: 3,
      sets: 3,
      reps: 48,
    ),
    // Leichtere Variante der Kniebeuge (nicht gelistet).
    const PlanItem(
      id: 'i5',
      phaseId: 'p2',
      exerciseId: 'ex-i5',
      position: 4,
      sets: 3,
      reps: 10,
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
  }) : framework = _framework(
         env,
         _items(order, stretchSets: stretchSets),
         onlyStuhl: onlyStuhl,
       );

  final Framework framework;

  /// Phase 1 erledigt, Phase 2: Woche 1 erledigt, Woche 2 begonnen (wie
  /// `sh-*`).
  final List<String> done = <String>[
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
      currentPhaseId: 'p2',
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
}) {
  final AppState state = boundState(
    pathState(env, streak: streakActive(env), completed: plan.done),
    env.now,
  );
  return AppSeed(
    state: state,
    bound: BoundSeed(
      framework: plan.framework,
      storedSession: stored ? _stored(env, plan) : null,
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
