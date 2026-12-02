// Pfad-Szenarien `path-*`, `rts-current` (V3-2: aus `scenarios.dart` herausgelöst; V3-5 schreibt diese Datei).

import '../l10n/strings_de.dart';
import '../logic/app_state.dart';
import '../logic/clock.dart';
import '../logic/manny_state.dart';
import '../logic/path_generator.dart';
import '../logic/path_model.dart';
import '../logic/streak.dart';
import '../logic/injury_type.dart';
import 'scenario_core.dart';
import 'scenario_support.dart';

DateTime _at(ScenarioEnv env, int hour) =>
    DateTime(env.now.year, env.now.month, env.now.day, hour);

/// Alle Unit-IDs bis vor den Boss (Return to Sport ist aktuell, V3-L0).
List<String> _beforeBossCompleted() => <String>[
  for (final PathUnit u in kSamplePath)
    if (u.kind != UnitKind.boss) u.id,
];

/// Alle Unit-IDs samt Boss (Endfall: keine aktuelle Unit).
List<String> _endCompleted() => <String>[
  for (final PathUnit u in kSamplePath) u.id,
];
AppSeed _pathLoading(ScenarioEnv env) =>
    AppSeed.viaPath(state: pathState(env), pathMode: PathSeedMode.loading);
AppSeed _pathError(ScenarioEnv env) =>
    AppSeed.viaPath(state: pathState(env), pathMode: PathSeedMode.error);
AppSeed _pathActive(ScenarioEnv env) =>
    AppSeed.viaPath(state: pathState(env, streak: streakActive(env)));

/// Woche 4, Wochenziel ist die aktuelle Unit: der Label-Chip „Wochenziel“
/// steht sichtbar an der Kugel, der Phasen-Abschluss darüber (V2-34).
AppSeed _pathLabels(ScenarioEnv env) => AppSeed.viaPath(
  state: pathState(
    env,
    daysSinceInjury: 24,
    streak: streakActive(env),
    completed: <String>[
      for (final PathUnit u in kSamplePath.takeWhile(
        (PathUnit u) => u.id != 'w4-goal',
      ))
        u.id,
    ],
  ),
);
AppSeed _pathFrozen(ScenarioEnv env) =>
    AppSeed.viaPath(state: pathState(env, streak: streakFrozen(env)));
AppSeed _pathReset(ScenarioEnv env) => AppSeed.viaPath(
  state: pathState(
    env,
    streak: const StreakState(freezes: 0, uncoveredInGap: 2),
  ),
);
AppSeed _pathBubbleGreeting(ScenarioEnv env) => AppSeed.viaPath(
  state: pathState(
    env,
    daysSinceInjury: 0,
    manny: const MannyState(greetingPending: true),
  ),
);

/// Abends (19:00): Streak-Gefahr.
AppSeed _pathBubbleDanger(ScenarioEnv env) => AppSeed.viaPath(
  now: _at(env, 19),
  state: pathState(env, streak: streakActive(env), manny: const MannyState()),
);
AppSeed _pathBubbleRestart(ScenarioEnv env) => AppSeed.viaPath(
  state: pathState(
    env,
    streak: const StreakState(
      freezes: 0,
      uncoveredInGap: 2,
      resetNoticePending: true,
    ),
    manny: const MannyState(),
  ),
);

/// Feier mit Ring-Puls: heute Unit `w5-d1` erledigt (Streak 13).
AppSeed _pathCelebration(ScenarioEnv env) {
  final LocalDay today = scenarioToday(env);
  return AppSeed.viaPath(
    state: pathState(
      env,
      streak: StreakState(
        count: 13,
        lastTrainingDay: today,
        evaluatedThrough: today.addDays(-1),
      ),
      manny: const MannyState(),
      completed: const <String>['w5-d1'],
      pulse: 'w5-d1',
      celebration: CelebrationState(day: today, unitId: 'w5-d1'),
      dayDone: true,
    ),
  );
}

// ---------------------------------------------------------------------------
// Ansicht: Die Szenarien zeigen den Spielplan. Weil die Vorschau die Einstellung
// nicht setzen kann, wählt das Skript ihn über Profil -> Darstellung (der echte
// Weg, UI-V3-14) und kehrt zum Pfad zurück. Bis V3-6 zeigt auch der Eisberg
// (Standard) den Spielplan.
// ---------------------------------------------------------------------------

/// Profil -> Darstellung -> Spielplan, Sheet schließen, zurück zum Pfad.
final List<String> _toSchedule = <String>[
  S.navProfile,
  S.profileRowLabel(S.profileRowDisplay, null),
  S.pathViewSchedule,
  S.close,
  S.navPath,
];

/// Label eines Kästchens: „Woche 5, Tag 2, gesperrt“.
String _box(int week, String name, String status) =>
    S.labelWithValue(S.labelWithValue(S.weekTitle(week), name), status);

AppSeed _withSchedule(AppSeed seed) => AppSeed(
  state: seed.state,
  now: seed.now,
  pathMode: seed.pathMode,
  // `seed.taps` beginnt mit dem Ziel Pfad (`AppSeed.viaPath`).
  taps: <String>[S.navPath, ..._toSchedule, ...seed.taps.skip(1)],
);

AppSeed _pathMuscle(ScenarioEnv env) {
  final AppState base = pathState(env, streak: streakActive(env));
  return AppSeed.viaPath(
    state: base.copyWith(
      onboarding: base.onboarding.copyWith(injuryType: InjuryType.muscle),
    ),
  );
}

/// Tipp auf ein gesperrtes Kästchen der laufenden Woche: „Kommt noch diese
/// Woche“.
AppSeed _pathHintLocked(ScenarioEnv env) => AppSeed.viaPath(
  state: pathState(env, streak: streakActive(env)),
  taps: <String>[_box(5, S.tableDay(2), S.statusLocked)],
);

/// Tipp auf ein erledigtes Kästchen: „Erledigt. Das hast du geschafft.“
AppSeed _pathHintDone(ScenarioEnv env) => AppSeed.viaPath(
  state: pathState(env, streak: streakActive(env)),
  taps: <String>[_box(4, S.tableDay(3), S.statusDone)],
);

/// Tipp auf „Ziel“: „Das Ziel-Training ist das vierte Training der Woche.“
AppSeed _pathGoalHint(ScenarioEnv env) => AppSeed.viaPath(
  state: pathState(env, streak: streakActive(env)),
  taps: <String>[_box(5, S.unitGoalTraining, S.statusLocked)],
);

AppSeed _pathWeek1(ScenarioEnv env) =>
    AppSeed.viaPath(state: pathState(env, daysSinceInjury: 0));

/// Woche 12: Ziel-Training, Phasen-Abschluss und Return to Sport folgen.
AppSeed _pathWeek12(ScenarioEnv env) => AppSeed.viaPath(
  state: pathState(env, daysSinceInjury: 77, streak: streakActive(env)),
);

/// Heutige Einheit = Ziel-Training (Woche 5).
AppSeed _pathGoalToday(ScenarioEnv env) => AppSeed.viaPath(
  state: pathState(
    env,
    daysSinceInjury: 28,
    streak: streakActive(env),
    completed: <String>[
      for (final PathUnit u in kSamplePath.takeWhile(
        (PathUnit u) => u.id != 'w5-goal',
      ))
        u.id,
    ],
  ),
);

/// Heutige Einheit = Phasen-Abschluss (nach Woche 4).
AppSeed _pathPhaseEndToday(ScenarioEnv env) => AppSeed.viaPath(
  state: pathState(
    env,
    daysSinceInjury: 21,
    streak: streakActive(env),
    completed: <String>[
      for (final PathUnit u in kSamplePath.takeWhile(
        (PathUnit u) => u.id != 'p1-end',
      ))
        u.id,
    ],
  ),
);

/// Return to Sport ist heute dran (alles davor erledigt).
AppSeed _rtsCurrent(ScenarioEnv env) => AppSeed.viaPath(
  state: pathState(
    env,
    daysSinceInjury: 200,
    streak: streakActive(env),
    completed: _beforeBossCompleted(),
  ),
);

/// Endfall: alles erledigt, Return to Sport geschafft.
AppSeed _pathEnd(ScenarioEnv env) => AppSeed.viaPath(
  state: pathState(
    env,
    daysSinceInjury: 200,
    streak: streakActive(env),
    completed: _endCompleted(),
  ),
);

/// Endfall, Tipp auf den Ausblick „Prävention & Gesundheitssport“.
AppSeed _pathOutlookHint(ScenarioEnv env) => AppSeed.viaPath(
  state: pathState(
    env,
    daysSinceInjury: 200,
    streak: streakActive(env),
    completed: _endCompleted(),
  ),
  taps: const <String>[S.outlookLabel],
);

/// Pfad im Standard-Zustand: Nav und Kopf sind Pflicht (die Matrix meldet einen
/// fehlenden Marker als harten Befund).
Scenario _pathScenario(
  String id,
  AppSeedBuilder seed, {
  bool tablet = false,
  double? fixedTextScale,
  bool viaSettings = true,
}) => Scenario(
  id: id,
  // Ohne Umweg über die Einstellung, wenn der Besuch des Pfads selbst das
  // Thema ist (Blasen erscheinen beim ersten Besuch; ein Besuch davor
  // verbrauchte sie).
  app: (ScenarioEnv env) => viaSettings ? _withSchedule(seed(env)) : seed(env),
  expectsNav: true,
  expectsHeader: true,
  tablet: tablet,
  fixedTextScale: fixedTextScale,
);

/// Szenarien dieses Bereichs, in der Reihenfolge der Kontaktbögen.
final List<Scenario> kPathScenarios = <Scenario>[
  // Laden und Fehler (Brief 8): ohne Tafel, mit Leiste.
  Scenario(
    id: 'path-loading',
    app: _pathLoading,
    expectsNav: true,
    loops: true,
  ),
  Scenario(
    id: 'path-error',
    app: _pathError,
    expectsNav: true,
    expectsPrimary: true,
  ),
  _pathScenario('path-active', _pathActive, tablet: true),
  _pathScenario('path-labels', _pathLabels),
  _pathScenario('path-frozen', _pathFrozen),
  _pathScenario('path-reset', _pathReset),
  _pathScenario(
    'path-bubble-greeting',
    _pathBubbleGreeting,
    viaSettings: false,
  ),
  _pathScenario('path-bubble-danger', _pathBubbleDanger, viaSettings: false),
  _pathScenario('path-bubble-restart', _pathBubbleRestart, viaSettings: false),
  _pathScenario('path-celebration', _pathCelebration, viaSettings: false),
  _pathScenario('path-hint-locked', _pathHintLocked),
  _pathScenario('path-hint-done', _pathHintDone),
  _pathScenario('path-goal-hint', _pathGoalHint),
  _pathScenario('path-week1', _pathWeek1),
  _pathScenario('path-week12', _pathWeek12),
  _pathScenario('path-goal-today', _pathGoalToday),
  _pathScenario('path-phase-end-today', _pathPhaseEndToday),
  _pathScenario('path-end', _pathEnd),
  _pathScenario('rts-current', _rtsCurrent),
  _pathScenario('path-muscle', _pathMuscle),
  _pathScenario('path-outlook', _pathEnd),
  _pathScenario('path-outlook-hint', _pathOutlookHint),
  _pathScenario('path-header-wrap', _pathActive, fixedTextScale: 1.2),
];
