// Szenarien „Pfad aus dem Plan“ (F2-4b1-7; Erratum E-V3-7, UI-V3-85 bis
// UI-V3-100; Plan f2-4b1). Präfix `sk-`.
//
// Alle Szenarien sind App-Szenarien im **Backend-Modus** (`AppSeed.bound`):
// die echte App mit gebundenem Patienten, Sitzung über einem Fake-Backend im
// Arbeitsspeicher (`preview_backend.dart`), `BoundStartGate` und `HomeShell`.
// Der Pfad entsteht aus den Phasen des Plans über dieselbe Ableitung wie auf
// dem Gerät (`derivePath`); Pläne mit ausgelassenen oder teilweise erledigten
// Phasen entstehen aus der Liste der erledigten Einheiten.
//
// Pläne (Heute ist Mittwoch, 7. Oktober 2026):
// - **A** vier Phasen zu 2 Wochen, aktuell Phase 3 (Woche 5): Phase 1
//   ausgelassen, Phase 2 teilweise erledigt, Phase 4 gesperrt.
// - **B** Phasen zu 2, 2, 2 und 4 Wochen, aktuell Phase 4 (Woche 8): Phase 1
//   erledigt, Phase 2 und 3 ausgelassen.
// - **C** drei Phasen zu 2 Wochen, aktuell Phase 3, vollständig erledigt:
//   Phase 1 erledigt, Phase 2 ausgelassen, Return to Sport ist dran.
import '../l10n/strings_de.dart';
import '../logic/clock.dart';
import '../logic/framework.dart';
import '../logic/path_derivation.dart';
import '../logic/path_view_model.dart';
import '../ui/path/iceberg/iceberg_scene.dart' show flagSemantics, flagLookOf;
import '../ui/path/iceberg/phase_tabs.dart' show phaseTabSemantics;
import 'preview_backend.dart';
import 'preview_texts.dart';
import 'scenario_core.dart';
import 'scenario_support.dart';

// ---------------------------------------------------------------------------
// Pläne
// ---------------------------------------------------------------------------

/// IDs der Einheiten einer Woche: drei Trainingstage und das Ziel-Training.
List<String> _week(String phase, int week, {int days = 3, bool goal = true}) =>
    <String>[
      for (int d = 1; d <= days; d++) '$phase-w$week-d$d',
      if (goal) '$phase-w$week-goal',
    ];

/// Alle Einheiten einer Phase samt Abschluss.
List<String> _phase(String phase, int weeks) => <String>[
  for (int w = 1; w <= weeks; w++) ..._week(phase, w),
  '$phase-end',
];

/// Ein Plan: Phasen mit [weeks] Wochen, aktuell Phase [current] (1-basiert),
/// Kopfzeile „Woche [week]“ (das Bezugsdatum liegt entsprechend zurück).
Framework _framework(
  ScenarioEnv env, {
  required List<int> weeks,
  required int current,
  required int week,
  bool empty = false,
}) {
  final LocalDay today = scenarioToday(env);
  final List<Phase> phases = <Phase>[
    if (!empty)
      for (int i = 0; i < weeks.length; i++)
        Phase(
          id: 'p${i + 1}',
          position: i,
          title: S.icebergPhaseTab(i + 1),
          plannedWeeks: weeks[i],
        ),
  ];
  final LocalDay reference = today.addDays(-7 * (week - 1));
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
      currentPhaseId: empty ? null : 'p$current',
      closed: false,
      phases: phases,
      items: const <PlanItem>[],
    ),
    exercises: const <Exercise>[],
    treaters: const <Treater>[],
    appointments: const <Appointment>[],
    history: const <HistoryEntry>[],
  );
}

/// Die Daten eines Szenarios: Plan, erledigte Einheiten und der daraus
/// abgeleitete Pfad (für die Labels der Tipps).
class _Plan {
  _Plan(
    ScenarioEnv env, {
    required List<int> weeks,
    required int current,
    required int week,
    this.done = const <String>[],
    bool empty = false,
  }) : framework = _framework(
         env,
         weeks: weeks,
         current: current,
         week: week,
         empty: empty,
       ),
       path = derivePath(
         demo: false,
         framework: _framework(
           env,
           weeks: weeks,
           current: current,
           week: week,
           empty: empty,
         ),
         injuryDate: null,
         completedUnitIds: done,
         today: scenarioToday(env),
       );

  final Framework framework;
  final List<String> done;
  final DerivedPath path;

  PathViewModel get model => path.model;

  /// Screenreader-Label des Reiters [index] (0-basiert; der letzte ist „Ziel“).
  String tab(int index) =>
      phaseTabSemantics(model.tabs[index], index, model.tabs.length);

  /// Screenreader-Label der Gipfelfahne der Phase [index] (0-basiert).
  String flag(int index) {
    final PhaseView p = model.phases[index];
    return flagSemantics(flagLookOf(p.tabState, p), p);
  }
}

_Plan _planA(ScenarioEnv env, {List<String>? done}) => _Plan(
  env,
  weeks: const <int>[2, 2, 2, 2],
  current: 3,
  week: 5,
  // Phase 2: Woche 1 erledigt, Woche 2 nicht (teilweise erledigt).
  done: done ?? _week('p2', 1),
);

_Plan _planB(ScenarioEnv env) => _Plan(
  env,
  weeks: const <int>[2, 2, 2, 4],
  current: 4,
  week: 8,
  // Phase 1 erledigt; Phase 4: Woche 1 erledigt, Woche 2 begonnen.
  done: <String>[..._phase('p1', 2), ..._week('p4', 1), 'p4-w2-d1'],
);

_Plan _planC(ScenarioEnv env) => _Plan(
  env,
  weeks: const <int>[2, 2, 2],
  current: 3,
  week: 6,
  done: <String>[..._phase('p1', 2), ..._phase('p3', 2)],
);

/// Phase 1 von 3 ist aktuell, ein Training erledigt (kein Ausgelassenes).
_Plan _planPlain(ScenarioEnv env) => _Plan(
  env,
  weeks: const <int>[4, 4, 4],
  current: 1,
  week: 2,
  done: <String>[..._week('p1', 1), 'p1-w2-d1'],
);

// ---------------------------------------------------------------------------
// Seeds
// ---------------------------------------------------------------------------

/// Profil -> Darstellung -> Spielplan, Sheet schließen, zurück zum Pfad (der
/// echte Weg, wie in `scenarios_path.dart`).
final List<String> _toSchedule = <String>[
  S.navProfile,
  S.profileRowLabel(S.profileRowDisplay, null),
  S.pathViewSchedule,
  S.close,
  S.navPath,
];

AppSeed _seed(
  ScenarioEnv env,
  _Plan plan, {
  List<String> taps = const <String>[],
  bool stale = false,
  bool schedule = false,
}) => AppSeed(
  state: boundState(
    pathState(env, streak: streakActive(env), completed: plan.done),
    env.now,
  ),
  bound: BoundSeed(framework: plan.framework, stale: stale),
  taps: <String>[S.navPath, if (schedule) ..._toSchedule, ...taps],
);

Scenario _sk(String id, AppSeedBuilder seed) =>
    Scenario(id: id, app: seed, expectsNav: true, expectsHeader: true);

/// Szenarien dieses Bereichs, in der Reihenfolge der Kontaktbögen.
final List<Scenario> kPathPlanScenarios = <Scenario>[
  // Reiterreihe: erledigt, ausgelassen, ausgelassen, aktuell; Ziel gesperrt
  // (Plan B, aktueller Reiter: erledigte, aktuelle und offene Wochen).
  _sk('sk-tabs-skipped', (ScenarioEnv env) => _seed(env, _planB(env))),
  // Phase 1 ausgelassen: Knoten, Fahne, Label, Karte (Plan A, Reiter 1).
  _sk('sk-iceberg-skipped', (ScenarioEnv env) {
    final _Plan p = _planA(env);
    return _seed(env, p, taps: <String>[p.tab(0)]);
  }),
  // Phase 2 teilweise erledigt: eine Woche erledigt, eine ausgelassen.
  _sk('sk-iceberg-partial', (ScenarioEnv env) {
    final _Plan p = _planA(env);
    return _seed(env, p, taps: <String>[p.tab(1)]);
  }),
  // Gewählter Reiter einer ausgelassenen Phase (Plan B, Phase 2); die Goldens
  // zeigen ihn im dunklen Thema.
  _sk('sk-iceberg-skipped-selected-dark', (ScenarioEnv env) {
    final _Plan p = _planB(env);
    return _seed(env, p, taps: <String>[p.tab(1)]);
  }),
  // Return to Sport nach einer ausgelassenen Phase: „2 von 3 Phasen
  // geschafft“ (Plan C, Reiter Ziel).
  _sk('sk-iceberg-goal-partial', (ScenarioEnv env) {
    final _Plan p = _planC(env);
    return _seed(env, p, taps: <String>[p.tab(3)]);
  }),
  // Tipp auf die Fahne einer ausgelassenen Phase: Hinweisblase mit X.
  _sk('sk-iceberg-hint-skipped-flag', (ScenarioEnv env) {
    final _Plan p = _planA(env);
    return _seed(env, p, taps: <String>[p.tab(0), p.flag(0)]);
  }),
  // Spielplan: Woche vor heute ausgelassen bzw. teilweise (Plan A).
  _sk(
    'sk-schedule-skipped',
    (ScenarioEnv env) =>
        _seed(env, _planA(env, done: const <String>[]), schedule: true),
  ),
  _sk(
    'sk-schedule-partial',
    (ScenarioEnv env) => _seed(
      env,
      _planA(env, done: <String>['p2-w2-d1', 'p2-w2-d2']),
      schedule: true,
    ),
  ),
  // Plan ohne Phasen: Karte „Dein Physio stellt deinen Plan noch zusammen“.
  _sk(
    'sk-plan-empty',
    (ScenarioEnv env) => _seed(
      env,
      _Plan(env, weeks: const <int>[], current: 1, week: 1, empty: true),
    ),
  ),
  // Plan aus dem Zwischenspeicher: „Nicht aktuell“ unter dem Kopf.
  _sk(
    'sk-plan-stale',
    (ScenarioEnv env) => _seed(env, _planA(env), stale: true),
  ),
  _sk(
    'sk-plan-stale-schedule',
    (ScenarioEnv env) => _seed(env, _planA(env), stale: true, schedule: true),
  ),
  // Gebundenes Gerät: Start über den Plan, Ziel Pfad der Leiste.
  _sk('sk-bound-home-path', (ScenarioEnv env) => _seed(env, _planPlain(env))),
];
