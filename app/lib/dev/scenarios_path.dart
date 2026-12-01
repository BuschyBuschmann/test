// Pfad-Szenarien `path-*`, `rts-current` (V3-2: aus `scenarios.dart` herausgelöst; V3-5 schreibt diese Datei).

import '../l10n/strings_de.dart';
import '../logic/app_state.dart';
import '../logic/clock.dart';
import '../logic/manny_state.dart';
import '../logic/path_generator.dart';
import '../logic/path_model.dart';
import '../logic/plural.dart';
import '../logic/streak.dart';
import '../logic/injury_type.dart';
import '../theme/tokens.dart' show BlurTokens;
import 'preview_script.dart' show kPreviewScrollStart;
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
    AppSeed(state: pathState(env), pathMode: PathSeedMode.loading);
AppSeed _pathError(ScenarioEnv env) =>
    AppSeed(state: pathState(env), pathMode: PathSeedMode.error);
AppSeed _pathActive(ScenarioEnv env) =>
    AppSeed(state: pathState(env, streak: streakActive(env)));

/// Woche 4, Wochenziel ist die aktuelle Unit: der Label-Chip „Wochenziel“
/// steht sichtbar an der Kugel, der Phasen-Abschluss darüber (V2-34).
AppSeed _pathLabels(ScenarioEnv env) => AppSeed(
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
    AppSeed(state: pathState(env, streak: streakFrozen(env)));
AppSeed _pathReset(ScenarioEnv env) => AppSeed(
  state: pathState(
    env,
    streak: const StreakState(freezes: 0, uncoveredInGap: 2),
  ),
);
AppSeed _pathBubbleGreeting(ScenarioEnv env) => AppSeed(
  state: pathState(
    env,
    daysSinceInjury: 0,
    manny: const MannyState(greetingPending: true),
  ),
);

/// Abends (19:00): Streak-Gefahr.
AppSeed _pathBubbleDanger(ScenarioEnv env) => AppSeed(
  now: _at(env, 19),
  state: pathState(env, streak: streakActive(env), manny: const MannyState()),
);
AppSeed _pathBubbleRestart(ScenarioEnv env) => AppSeed(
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
  return AppSeed(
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

String _unitLabel(String id, UnitStatus status) {
  final PathUnit unit = kSamplePath.firstWhere((PathUnit u) => u.id == id);
  return unitSemanticsLabel(unit, status);
}

/// Tipp auf eine gesperrte Unit der laufenden Woche: „Kommt noch diese Woche“.
AppSeed _pathHintLocked(ScenarioEnv env) => AppSeed(
  state: pathState(env, streak: streakActive(env)),
  taps: <String>[_unitLabel('w5-d2', UnitStatus.locked)],
);

/// Tipp auf eine erledigte Unit: „Erledigt. Das hast du geschafft.“
AppSeed _pathHintDone(ScenarioEnv env) => AppSeed(
  state: pathState(env, streak: streakActive(env)),
  taps: <String>[_unitLabel('w4-d3', UnitStatus.done)],
);

/// Tipp auf den Chip „Freeze“: „Ein Freeze rettet deinen Streak an einem
/// verpassten Tag.“ (SK-1). Ab Skalierung 1,5 steht der Chip in der mitlaufenden
/// Kopfzeile ganz oben im Pfad: der Pfad scrollt zuerst ganz nach oben (bei
/// kleiner Schrift ändert das am Chip nichts).
AppSeed _pathStatHintFreeze(ScenarioEnv env) => AppSeed(
  state: pathState(env, streak: streakActive(env)),
  taps: <String>[
    kPreviewScrollStart,
    S.freezesLabel(const StreakState().freezes),
  ],
);

/// Tipp auf den Chip „Streak“: „Dein Streak zählt die Tage in Folge mit
/// Training.“ (SK-1).
AppSeed _pathStatHintStreak(ScenarioEnv env) => AppSeed(
  state: pathState(env, streak: streakActive(env)),
  taps: <String>[
    kPreviewScrollStart,
    S.streakLabel(tage(streakActive(env).count)),
  ],
);
AppSeed _pathWeek1(ScenarioEnv env) =>
    AppSeed(state: pathState(env, daysSinceInjury: 0));

/// Return to Sport ist aktuell (alles davor erledigt).
AppSeed _rtsCurrent(ScenarioEnv env) => AppSeed(
  state: pathState(
    env,
    daysSinceInjury: 200,
    streak: streakActive(env),
    completed: _beforeBossCompleted(),
  ),
);
AppSeed _pathEnd(ScenarioEnv env) => AppSeed(
  state: pathState(
    env,
    daysSinceInjury: 200,
    streak: streakActive(env),
    completed: _endCompleted(),
  ),
);

/// Endfall (alles bis vor Boss erledigt), Pfad ganz nach oben gescrollt: der
/// gesperrte Ausblick „Prävention & Gesundheitssport“ über dem Boss
/// (Ergänzung 3, UI-90 bis UI-98).
AppSeed _pathOutlook(ScenarioEnv env) => AppSeed(
  state: pathState(
    env,
    daysSinceInjury: 200,
    streak: streakActive(env),
    completed: _endCompleted(),
  ),
  taps: const <String>[kPreviewScrollStart],
);

/// Wie `path-outlook`, dazu Tipp auf die Marke: `NodeHint` über ihr (UI-92).
AppSeed _pathOutlookHint(ScenarioEnv env) => AppSeed(
  state: pathState(
    env,
    daysSinceInjury: 200,
    streak: streakActive(env),
    completed: _endCompleted(),
  ),
  taps: const <String>[kPreviewScrollStart, S.outlookLabel],
);

/// Pfad ganz nach unten gescrollt, Manny auf der untersten Unit nahe der
/// Button-Gruppe, Begrüßungsblase: sie wechselt über Manny.
AppSeed _pathClusterBubble(ScenarioEnv env) => AppSeed(
  state: pathState(
    env,
    daysSinceInjury: 0,
    manny: const MannyState(greetingPending: true),
  ),
  scrollPathToEnd: true,
);

/// Pfad ganz nach unten gescrollt, Hinweis an einer erledigten Unit nahe der
/// Gruppe (Woche 5: die unteren Units sind erledigt).
AppSeed _pathClusterHint(ScenarioEnv env) => AppSeed(
  state: pathState(env, streak: streakActive(env)),
  scrollPathToEnd: true,
  taps: <String>[_unitLabel('w1-d2', UnitStatus.done)],
);

/// Unterste Unit über die Button-Gruppe geschoben (Woche 5, Pfad ganz unten).
AppSeed _pathScrolledBottom(ScenarioEnv env) => AppSeed(
  state: pathState(env, streak: streakActive(env)),
  scrollPathToEnd: true,
);

// ---------------------------------------------------------------------------
// App-Szenarien (U3b): Heute (Plan 12.4)
// ---------------------------------------------------------------------------
// Alle laufen durch die echte App (StartGate, HomeShell, TodayScreen): sie
// starten auf dem Pfad und wechseln über die Nav auf Heute. Aktionen (Entfernen,
// Training eintragen, Sheet, Dialog) laufen über die echten Bausteine.
/// Pfad bei Muskelfaserriss ohne Sheet: Kopfzeile mit vollem Kurznamen.
AppSeed _pathMuscle(ScenarioEnv env) {
  final AppState base = pathState(env, streak: streakActive(env));
  return AppSeed(
    state: base.copyWith(
      onboarding: base.onboarding.copyWith(injuryType: InjuryType.muscle),
    ),
  );
}

/// Pfad im Standard-Zustand: Nav, Button-Gruppe und Kopf sind Pflicht (die
/// Matrix meldet einen fehlenden Marker als harten Befund); höchstens zwei
/// `BackdropFilter` (Nav plus Blase).
Scenario _pathScenario(
  String id,
  AppSeedBuilder seed, {
  bool tablet = false,
  double? fixedTextScale,
}) => Scenario(
  id: id,
  app: seed,
  expectsNav: true,
  expectsMannyButton: true,
  expectsHeader: true,
  tablet: tablet,
  fixedTextScale: fixedTextScale,
);

/// Szenarien dieses Bereichs, in der Reihenfolge der Kontaktbögen.
final List<Scenario> kPathScenarios = <Scenario>[
  // Pfad (U3a): in Laden und Fehler steht keine Button-Gruppe (A-43).
  Scenario(
    id: 'path-loading',
    app: _pathLoading,
    maxBackdrops: BlurTokens.maxPerScreen,
    expectsNav: true,
  ),
  Scenario(
    id: 'path-error',
    app: _pathError,
    maxBackdrops: BlurTokens.maxPerScreen,
    expectsNav: true,
    expectsPrimary: true,
  ),
  _pathScenario('path-active', _pathActive, tablet: true),
  _pathScenario('path-labels', _pathLabels),
  _pathScenario('path-frozen', _pathFrozen),
  _pathScenario('path-reset', _pathReset),
  _pathScenario('path-bubble-greeting', _pathBubbleGreeting),
  _pathScenario('path-bubble-danger', _pathBubbleDanger),
  _pathScenario('path-bubble-restart', _pathBubbleRestart),
  _pathScenario('path-celebration', _pathCelebration),
  _pathScenario('path-hint-locked', _pathHintLocked),
  _pathScenario('path-hint-done', _pathHintDone),
  _pathScenario('path-week1', _pathWeek1),
  _pathScenario('path-end', _pathEnd),
  _pathScenario('rts-current', _rtsCurrent),
  _pathScenario('path-stat-hint-freeze', _pathStatHintFreeze),
  _pathScenario('path-stat-hint-streak', _pathStatHintStreak),
  _pathScenario('path-muscle', _pathMuscle),
  _pathScenario('path-outlook', _pathOutlook),
  _pathScenario('path-outlook-hint', _pathOutlookHint),
  _pathScenario('path-header-wrap', _pathActive, fixedTextScale: 1.2),
  _pathScenario('path-cluster-bubble', _pathClusterBubble),
  _pathScenario('path-cluster-hint', _pathClusterHint),
  _pathScenario('path-scrolled-bottom', _pathScrolledBottom),
];
