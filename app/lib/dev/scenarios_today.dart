// Heute-Szenarien `today-*` (V3-2: aus `scenarios.dart` herausgelöst; V3-7
// schreibt diese Datei). Seit V3-7 starten sie auf dem Ziel Heute wie die echte
// App (der Standard); die Ansicht Kartenstapel (D) wählt das Skript über
// Profil -> Darstellung (der echte Weg, UI-V3-14).

import '../l10n/strings_de.dart';
import '../logic/app_state.dart';
import '../logic/clock.dart';
import '../logic/day_program.dart';
import '../logic/manny_state.dart';
import '../logic/placeholder_pools.dart';
import '../logic/injury_type.dart';
import '../logic/path_generator.dart';
import '../logic/path_model.dart';
import '../logic/streak.dart';
import 'preview_script.dart' show kPreviewScrollEnd;
import 'preview_texts.dart';
import '../theme/cura_component_metrics.dart' show CuraTodayDim;
import 'scenario_core.dart';
import 'scenario_support.dart';

/// Zustand für Heute: [day] (Standard: Tag der Umgebung), Zeitwahl, Tagesprogramm.
AppState _todayState(
  ScenarioEnv env, {
  LocalDay? day,
  int timeChoice = kDefaultTimeChoice,
  List<String> removed = const <String>[],
  List<CustomExercise> custom = const <CustomExercise>[],
  bool done = false,
  int daysSinceInjury = 30,
  StreakState? streak,
  List<String>? completed,
}) {
  final LocalDay d = day ?? scenarioToday(env);
  return completedState(env).copyWith(
    onboarding: OnboardingState(
      completed: true,
      step: kLastOnboardingStep,
      name: PreviewTexts.nameValue,
      injuryType: InjuryType.acl,
      injuryDate: d.addDays(-daysSinceInjury),
    ),
    streak: streak ?? streakActive(env),
    // Standard: Woche 5, Trainingstag 3 heute (Trainingstag 1 und 2 erledigt).
    path: PathState(completedUnitIds: completed ?? _unitsBefore('w5-d3')),
    manny: MannyState(
      lastShown: <MannyOccasion, LocalDay>{MannyOccasion.fact: d},
    ),
    prefs: PrefsState(timeChoice: timeChoice),
    day: DayProgramState(
      dayKey: d,
      removed: removed,
      custom: custom,
      done: done,
    ),
  );
}

/// Alle Units vor [id] in Pfadreihenfolge (für „heutige Einheit = [id]“).
List<String> _unitsBefore(String id) => <String>[
  for (final PathUnit u in kSamplePath.takeWhile((PathUnit u) => u.id != id))
    u.id,
];

/// Alle Basis-IDs der Zeitwahl 20 (leere Übungsliste).
List<String> _allBaseIds() => <String>[
  for (final ExerciseFamily f in kBaseExercises[kDefaultTimeChoice]!) f.base.id,
];

/// Erste und letzte Basisübung der Zeitwahl 20.
ExerciseDef _firstBase() => kBaseExercises[kDefaultTimeChoice]!.first.base;
ExerciseDef _lastBase() => kBaseExercises[kDefaultTimeChoice]!.last.base;

/// Label der Übungszeile (Heute A) bzw. der Karte: Tipp öffnet das Detail.
String _rowLabel(ExerciseDef e) =>
    S.exerciseRowLabel(S.exerciseLabel(e.name, e.reps, e.minutes));

/// Screenreader-Label des Startknopfs mit Meta (Standard: 4 Übungen).
final String _startLabel = S.labelWithValue(S.trainingLog, S.openExercises(4));

/// Seed auf dem Ziel Heute (wie die echte App).
AppSeed _seed(
  AppState state, {
  List<String> taps = const <String>[],
  DateTime? now,
  TodaySeedMode mode = TodaySeedMode.ready,
  int daysAfterTaps = 0,
  bool focusField = false,
  bool bubble = false,
}) => AppSeed(
  state: state,
  taps: taps,
  now: now,
  todayMode: mode,
  todayBubble: bubble,
  daysAfterTaps: daysAfterTaps,
  focusField: focusField,
);

/// Profil -> Darstellung -> Kartenstapel, Sheet schließen, zurück zu Heute
/// (Heute D über den echten Weg).
final List<String> _toCards = <String>[
  S.navProfile,
  S.profileRowLabel(S.profileRowDisplay, null),
  S.todayViewCards,
  S.close,
  S.navToday,
];

AppSeed _cards(AppSeed seed) => AppSeed(
  state: seed.state,
  now: seed.now,
  todayMode: seed.todayMode,
  todayBubble: seed.todayBubble,
  daysAfterTaps: seed.daysAfterTaps,
  taps: <String>[..._toCards, ...seed.taps],
);

AppSeed _todayLoading(ScenarioEnv env) =>
    _seed(_todayState(env), mode: TodaySeedMode.loading);
AppSeed _todayError(ScenarioEnv env) =>
    _seed(_todayState(env), mode: TodaySeedMode.error);
AppSeed _todayStandard(ScenarioEnv env) =>
    _seed(_todayState(env), bubble: true);

/// Freitag: Arzttermin 09:30 und Physio 17:00.
AppSeed _todayFriday(ScenarioEnv env) {
  final DateTime now = DateTime(2026, 10, 9, 12);
  return _seed(_todayState(env, day: LocalDay.from(now)), now: now);
}

/// Samstag: keine Termine („Heute keine Termine“).
AppSeed _todayWeekend(ScenarioEnv env) {
  final DateTime now = DateTime(2026, 10, 10, 12);
  return _seed(_todayState(env, day: LocalDay.from(now)), now: now);
}

AppSeed _today10(ScenarioEnv env) => _seed(_todayState(env, timeChoice: 10));
AppSeed _today30(ScenarioEnv env) => _seed(_todayState(env, timeChoice: 30));

/// Eine eigene Übung am Ende der Liste (ohne „Tauschen“ im Detail).
AppSeed _todayCustom(ScenarioEnv env) => _seed(
  _todayState(
    env,
    custom: const <CustomExercise>[
      CustomExercise(
        id: 'custom-1',
        name: 'Plank am Stuhl',
        reps: S.customDefaultReps,
        minutes: S.customDefaultMinutes,
      ),
    ],
  ),
);
AppSeed _todayEmpty(ScenarioEnv env) =>
    _seed(_todayState(env, removed: _allBaseIds()));
AppSeed _todayDone(ScenarioEnv env) => _seed(
  _todayState(
    env,
    done: true,
    completed: _unitsBefore('w5-d3') + <String>['w5-d3'],
  ),
);

/// Leer und erledigt: „Heute erledigt“ gewinnt beim Knopf (B-6).
AppSeed _todayEmptyDone(ScenarioEnv env) =>
    _seed(_todayState(env, removed: _allBaseIds(), done: true));

/// Standard bis zum Listenende gescrollt (Reserve, Leiste).
AppSeed _todayCluster(ScenarioEnv env) =>
    _seed(_todayState(env), taps: const <String>[kPreviewScrollEnd]);
AppSeed _todayDoneCluster(ScenarioEnv env) => _seed(
  _todayState(env, done: true),
  taps: const <String>[kPreviewScrollEnd],
);

/// „Entfernt“ mit „Rückgängig“ (echter Weg: Zeile, Detail, „Entfernen“).
AppSeed _todaySnackbarRemoved(ScenarioEnv env) => _seed(
  _todayState(env),
  taps: <String>[
    _rowLabel(_firstBase()),
    S.exerciseRemoveLabel(_firstBase().name),
  ],
);

/// „Eingetragen“ mit „Rückgängig“ (echter Weg: Sheet, „Training eintragen“).
AppSeed _todaySnackbarLogged(ScenarioEnv env) => _seed(
  _todayState(env),
  taps: <String>[_startLabel, S.trainingSheetConfirm],
);

/// Snackbar über der Leiste bei bis ans Ende gescrollter Liste.
AppSeed _todaySnackbarCluster(ScenarioEnv env) => _seed(
  _todayState(env),
  taps: <String>[
    kPreviewScrollEnd,
    _rowLabel(_lastBase()),
    S.exerciseRemoveLabel(_lastBase().name),
  ],
);
AppSeed _todayModeSheet(ScenarioEnv env) =>
    _seed(_todayState(env), taps: <String>[_startLabel]);
AppSeed _todayCustomDialog(ScenarioEnv env) =>
    _seed(_todayState(env), taps: const <String>[S.customAddLabel]);
AppSeed _todayCustomDialogKeyboard(ScenarioEnv env) => _seed(
  _todayState(env),
  taps: const <String>[S.customAddLabel],
  focusField: true,
);

/// Übungsdetail mit „Tauschen“ und „Entfernen“.
AppSeed _todayDetail(ScenarioEnv env) =>
    _seed(_todayState(env), taps: <String>[_rowLabel(_firstBase())]);

/// Tageswechsel auf Heute: Zeitsprung um einen Tag nach dem Wechsel auf Heute;
/// Heute zeigt das neue Datum, das frische Programm und die Snackbar „Neuer
/// Tag, neues Programm“.
AppSeed _todayNewDaySnackbar(ScenarioEnv env) => _seed(
  _todayState(env, removed: <String>[_allBaseIds().first]),
  taps: const <String>[S.navToday],
  daysAfterTaps: 1,
);

// ---------------------------------------------------------------------------
// Einheit-Varianten (Brief 7.1a) und Tafel-Zustände
// ---------------------------------------------------------------------------

/// Eingefroren: Streak 12, gestern per Freeze gedeckt.
AppSeed _todayFrozen(ScenarioEnv env) =>
    _seed(_todayState(env, streak: streakFrozen(env)));

/// Heutige Einheit = Ziel-Training (Woche 5, 3 von 4 erledigt).
AppSeed _todayGoal(ScenarioEnv env) =>
    _seed(_todayState(env, completed: _unitsBefore('w5-goal')));

/// Wochenziel geschafft (4 von 4): das Ziel-Training ist heute eingetragen.
AppSeed _todayGoalReached(ScenarioEnv env) => _seed(
  _todayState(
    env,
    done: true,
    completed: _unitsBefore('w5-goal') + <String>['w5-goal'],
  ),
);

/// Heutige Einheit = Phasen-Abschluss (nach Woche 4).
AppSeed _todayPhaseEnd(ScenarioEnv env) => _seed(
  _todayState(env, daysSinceInjury: 21, completed: _unitsBefore('p1-end')),
);

/// Heutige Einheit = Return to Sport (alles davor erledigt, nach Woche 12).
AppSeed _todayRts(ScenarioEnv env) => _seed(
  _todayState(env, daysSinceInjury: 200, completed: _unitsBefore('boss')),
);

/// Woche 12: Zelle Return to Sport zeigt „diese Woche“.
AppSeed _todayWeek12(ScenarioEnv env) =>
    _seed(_todayState(env, daysSinceInjury: 77, completed: const <String>[]));

/// Nach Woche 12 (Return to Sport noch offen): „Woche 12 von 12“ statt der
/// Zelle.
AppSeed _todayAfter12(ScenarioEnv env) =>
    _seed(_todayState(env, daysSinceInjury: 100, completed: const <String>[]));

// ---------------------------------------------------------------------------
// Heute D (Kartenstapel)
// ---------------------------------------------------------------------------

AppSeed _cardsStandard(ScenarioEnv env) => _cards(_todayStandard(env));
AppSeed _cardsDone(ScenarioEnv env) => _cards(_todayDone(env));
AppSeed _cardsGoal(ScenarioEnv env) => _cards(_todayGoal(env));
AppSeed _cardsPhaseEnd(ScenarioEnv env) => _cards(_todayPhaseEnd(env));
AppSeed _cardsRts(ScenarioEnv env) => _cards(_todayRts(env));
AppSeed _cardsEmpty(ScenarioEnv env) => _cards(_todayEmpty(env));

/// Die zweite Übung ist gewählt („Übung 2 von 3“, „als Nächstes“ in der Liste):
/// echter Weg über die Schaltfläche „Nächste“.
AppSeed _cardsNext(ScenarioEnv env) {
  final AppSeed base = _todayStandard(env);
  return _cards(
    AppSeed(state: base.state, taps: const <String>[S.nextExercise]),
  );
}

/// Szenario-Baustein: Heute mit Leiste (A) bzw. ohne.
Scenario _todayScenario(
  String id,
  AppSeedBuilder seed, {
  bool tablet = false,
  double? fixedTextScale,
  bool startButton = false,
}) => Scenario(
  id: id,
  app: seed,
  expectsNav: true,
  expectsPrimary: startButton,
  primaryBarBelowScale: startButton ? CuraTodayDim.buttonAlongFromScale : null,
  tablet: tablet,
  fixedTextScale: fixedTextScale,
);

/// Szenarien dieses Bereichs, in der Reihenfolge der Kontaktbögen.
///
/// `startButton`: Heute A mit Startknopf. Bis 130 % Schrift steht er fest in der
/// Startleiste und trägt den Marker (die Matrix prüft ihn auf Sichtbarkeit und
/// Treffbarkeit); ab 130 % wandert er in den Scrollinhalt (Brief 9) ohne Marker,
/// dort deckt ihn die Erreichbarkeitsprüfung ab (`primaryBarBelowScale`).
final List<Scenario> kTodayScenarios = <Scenario>[
  // Laden und Fehler (Brief 8): keine Leiste mit dem Startknopf.
  Scenario(
    id: 'today-loading',
    app: _todayLoading,
    expectsNav: true,
    loops: true,
  ),
  Scenario(
    id: 'today-error',
    app: _todayError,
    expectsNav: true,
    expectsPrimary: true,
  ),
  _todayScenario(
    'today-standard',
    _todayStandard,
    tablet: true,
    startButton: true,
  ),
  _todayScenario('today-friday', _todayFriday, startButton: true),
  _todayScenario('today-weekend', _todayWeekend, startButton: true),
  _todayScenario('today-10', _today10, startButton: true),
  _todayScenario('today-30', _today30, startButton: true),
  _todayScenario('today-custom', _todayCustom, startButton: true),
  _todayScenario('today-empty', _todayEmpty, startButton: true),
  _todayScenario('today-done', _todayDone),
  _todayScenario('today-empty-done', _todayEmptyDone),
  _todayScenario('today-cluster', _todayCluster),
  _todayScenario('today-done-cluster', _todayDoneCluster),
  // Umbruchszustand: großer Text (Tafel untereinander, Knopf im Inhalt).
  _todayScenario('today-wrap', _todayStandard, fixedTextScale: 1.5),
  _todayScenario(
    'today-snackbar-removed',
    _todaySnackbarRemoved,
    startButton: true,
  ),
  _todayScenario('today-snackbar-logged', _todaySnackbarLogged),
  _todayScenario(
    'today-snackbar-cluster',
    _todaySnackbarCluster,
    startButton: true,
  ),
  _todayScenario(
    'today-newday-snackbar',
    _todayNewDaySnackbar,
    startButton: true,
  ),
  // Sheet und Dialog: Leiste und Startknopf von Home liegen unter dem Scrim
  // (abgedunkelt, nicht bedienbar). Der Primärknopf des Sheets ist „Eintragen“;
  // der Dialog hat keinen markierten.
  Scenario(id: 'today-mode-sheet', app: _todayModeSheet, expectsPrimary: true),
  Scenario(id: 'today-detail', app: _todayDetail),
  Scenario(id: 'today-custom-dialog', app: _todayCustomDialog),
  Scenario(
    id: 'today-custom-dialog-keyboard',
    app: _todayCustomDialogKeyboard,
    keyboard: true,
  ),
  // V3-7: Einheiten und Tafel-Zustände.
  _todayScenario('today-frozen', _todayFrozen, startButton: true),
  _todayScenario('today-goal', _todayGoal, startButton: true),
  _todayScenario('today-goal-reached', _todayGoalReached),
  _todayScenario('today-phase-end', _todayPhaseEnd, startButton: true),
  _todayScenario('today-rts', _todayRts, startButton: true),
  _todayScenario('today-week12', _todayWeek12, startButton: true),
  _todayScenario('today-after12', _todayAfter12, startButton: true),
  // V3-7: Heute D (Kartenstapel).
  _todayScenario('today-cards', _cardsStandard, tablet: true),
  _todayScenario('today-cards-next', _cardsNext),
  _todayScenario('today-cards-done', _cardsDone),
  _todayScenario('today-cards-goal', _cardsGoal),
  _todayScenario('today-cards-phase-end', _cardsPhaseEnd),
  _todayScenario('today-cards-rts', _cardsRts),
  _todayScenario('today-cards-empty', _cardsEmpty),
];
