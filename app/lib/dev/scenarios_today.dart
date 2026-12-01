// Heute-Szenarien `today-*` (V3-2: aus `scenarios.dart` herausgelöst; V3-7 schreibt diese Datei).

import '../l10n/strings_de.dart';
import '../logic/app_state.dart';
import '../logic/clock.dart';
import '../logic/day_program.dart';
import '../logic/manny_state.dart';
import '../logic/placeholder_pools.dart';
import '../logic/injury_type.dart';
import '../theme/tokens.dart' show BlurTokens;
import 'preview_script.dart' show kPreviewScrollEnd;
import 'preview_texts.dart';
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
}) {
  final LocalDay d = day ?? scenarioToday(env);
  return completedState(env).copyWith(
    onboarding: OnboardingState(
      completed: true,
      step: kLastOnboardingStep,
      name: PreviewTexts.nameValue,
      injuryType: InjuryType.acl,
      injuryDate: d.addDays(-30),
    ),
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

/// Alle Basis-IDs der Zeitwahl 20 (leere Übungsliste).
List<String> _allBaseIds() => <String>[
  for (final ExerciseFamily f in kBaseExercises[kDefaultTimeChoice]!) f.base.id,
];
const List<String> _toToday = <String>[S.navToday];

/// Erste und letzte Basisübung der Zeitwahl 20 (Entfernen-Labels).
String _firstRemoveLabel() =>
    S.exerciseRemoveLabel(kBaseExercises[kDefaultTimeChoice]!.first.base.name);
String _lastRemoveLabel() =>
    S.exerciseRemoveLabel(kBaseExercises[kDefaultTimeChoice]!.last.base.name);
AppSeed _todayLoading(ScenarioEnv env) => AppSeed(
  state: _todayState(env),
  todayMode: TodaySeedMode.loading,
  taps: _toToday,
);
AppSeed _todayError(ScenarioEnv env) => AppSeed(
  state: _todayState(env),
  todayMode: TodaySeedMode.error,
  taps: _toToday,
);
AppSeed _todayStandard(ScenarioEnv env) =>
    AppSeed(state: _todayState(env), taps: _toToday);

/// Freitag: Arzttermin 09:30 und Physio 17:00.
AppSeed _todayFriday(ScenarioEnv env) {
  final DateTime now = DateTime(2026, 10, 9, 12);
  return AppSeed(
    now: now,
    state: _todayState(env, day: LocalDay.from(now)),
    taps: _toToday,
  );
}

/// Samstag: keine Termine („Heute keine Termine.“).
AppSeed _todayWeekend(ScenarioEnv env) {
  final DateTime now = DateTime(2026, 10, 10, 12);
  return AppSeed(
    now: now,
    state: _todayState(env, day: LocalDay.from(now)),
    taps: _toToday,
  );
}

AppSeed _today10(ScenarioEnv env) =>
    AppSeed(state: _todayState(env, timeChoice: 10), taps: _toToday);
AppSeed _today30(ScenarioEnv env) =>
    AppSeed(state: _todayState(env, timeChoice: 30), taps: _toToday);

/// Eine eigene Übung am Ende der Liste (Karte ohne „Tauschen“).
AppSeed _todayCustom(ScenarioEnv env) => AppSeed(
  state: _todayState(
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
  taps: _toToday,
);
AppSeed _todayEmpty(ScenarioEnv env) => AppSeed(
  state: _todayState(env, removed: _allBaseIds()),
  taps: _toToday,
);
AppSeed _todayDone(ScenarioEnv env) =>
    AppSeed(state: _todayState(env, done: true), taps: _toToday);

/// Leer und erledigt: „Heute erledigt“ gewinnt beim Button (B-6).
AppSeed _todayEmptyDone(ScenarioEnv env) => AppSeed(
  state: _todayState(env, removed: _allBaseIds(), done: true),
  taps: _toToday,
);

/// Standard bis zum Listenende gescrollt (Reserve, Gruppe).
AppSeed _todayCluster(ScenarioEnv env) => AppSeed(
  state: _todayState(env),
  taps: const <String>[S.navToday, kPreviewScrollEnd],
);
AppSeed _todayDoneCluster(ScenarioEnv env) => AppSeed(
  state: _todayState(env, done: true),
  taps: const <String>[S.navToday, kPreviewScrollEnd],
);

/// „Entfernt. Rückgängig“ (echter Weg: Tipp auf „Entfernen“).
AppSeed _todaySnackbarRemoved(ScenarioEnv env) => AppSeed(
  state: _todayState(env),
  taps: <String>[S.navToday, _firstRemoveLabel()],
);

/// „Eingetragen. Rückgängig“ (echter Weg: Sheet, „Training eintragen“).
AppSeed _todaySnackbarLogged(ScenarioEnv env) => AppSeed(
  state: _todayState(env),
  taps: const <String>[S.navToday, S.trainingLog, S.trainingSheetConfirm],
);

/// Snackbar über der Gruppe bei bis ans Ende gescrollter Liste.
AppSeed _todaySnackbarCluster(ScenarioEnv env) => AppSeed(
  state: _todayState(env),
  taps: <String>[S.navToday, kPreviewScrollEnd, _lastRemoveLabel()],
);
AppSeed _todayModeSheet(ScenarioEnv env) => AppSeed(
  state: _todayState(env),
  taps: const <String>[S.navToday, S.trainingLog],
);
AppSeed _todayCustomDialog(ScenarioEnv env) => AppSeed(
  state: _todayState(env),
  taps: const <String>[S.navToday, S.customAddLabel],
);
AppSeed _todayCustomDialogKeyboard(ScenarioEnv env) => AppSeed(
  state: _todayState(env),
  taps: const <String>[S.navToday, S.customAddLabel],
  focusField: true,
);

/// Tageswechsel auf Heute: Zeitsprung um einen Tag nach dem Wechsel auf Heute;
/// Heute zeigt das neue Datum, das frische Programm und die Snackbar „Neuer
/// Tag, neues Programm.“.
AppSeed _todayNewDaySnackbar(ScenarioEnv env) => AppSeed(
  state: _todayState(env, removed: <String>[_allBaseIds().first]),
  taps: _toToday,
  daysAfterTaps: 1,
);

// ---------------------------------------------------------------------------
// App-Szenarien (U4): Deine Daten, Verwerfen, Löschen
// ---------------------------------------------------------------------------
// Sie öffnen das Sheet über den echten Weg (Icon „Deine Daten“ in der
// Pfad-Kopfzeile) und weiter über Tipps auf die echten Bausteine.
/// Heute im Standard-Zustand: Nav und Button-Gruppe sind Pflicht (die Matrix
/// meldet einen fehlenden Marker als harten Befund), der Primärbutton ist
/// sichtbar und antippbar; höchstens zwei `BackdropFilter` (Nav plus Sheet).
/// Ein festes Kopfelement gibt es nicht: Datum und Titel laufen mit der Liste.
Scenario _todayScenario(
  String id,
  AppSeedBuilder seed, {
  bool tablet = false,
  double? fixedTextScale,
}) => Scenario(
  id: id,
  app: seed,
  expectsNav: true,
  expectsPrimary: true,
  tablet: tablet,
  fixedTextScale: fixedTextScale,
);

/// Szenarien dieses Bereichs, in der Reihenfolge der Kontaktbögen.
final List<Scenario> kTodayScenarios = <Scenario>[
  // Heute (U3b): in Laden und Fehler steht keine Button-Gruppe (A-43).
  Scenario(
    id: 'today-loading',
    app: _todayLoading,
    maxBackdrops: BlurTokens.maxPerScreen,
    expectsNav: true,
  ),
  Scenario(
    id: 'today-error',
    app: _todayError,
    maxBackdrops: BlurTokens.maxPerScreen,
    expectsNav: true,
    expectsPrimary: true,
  ),
  _todayScenario('today-standard', _todayStandard, tablet: true),
  _todayScenario('today-friday', _todayFriday),
  _todayScenario('today-weekend', _todayWeekend),
  _todayScenario('today-10', _today10),
  _todayScenario('today-30', _today30),
  _todayScenario('today-custom', _todayCustom),
  _todayScenario('today-empty', _todayEmpty),
  _todayScenario('today-done', _todayDone),
  _todayScenario('today-empty-done', _todayEmptyDone),
  _todayScenario('today-cluster', _todayCluster),
  _todayScenario('today-done-cluster', _todayDoneCluster),
  // Umbruchszustand: „Training eintragen“ bricht um (UI-71, UI-73).
  _todayScenario('today-wrap', _todayStandard, fixedTextScale: 1.5),
  _todayScenario('today-snackbar-removed', _todaySnackbarRemoved),
  _todayScenario('today-snackbar-logged', _todaySnackbarLogged),
  _todayScenario('today-snackbar-cluster', _todaySnackbarCluster),
  _todayScenario('today-newday-snackbar', _todayNewDaySnackbar),
  // Sheet und Dialog: Nav und Button-Gruppe von Home liegen unter dem Scrim
  // (abgedunkelt, nicht bedienbar) und zählen nicht als Overlay der oberen
  // Route. Höchstens zwei BackdropFilter (Nav und Sheet). Der Primärbutton des
  // Sheets ist „Training eintragen“; der Dialog hat keinen markierten.
  Scenario(id: 'today-mode-sheet', app: _todayModeSheet, expectsPrimary: true),
  Scenario(id: 'today-custom-dialog', app: _todayCustomDialog),
  Scenario(
    id: 'today-custom-dialog-keyboard',
    app: _todayCustomDialogKeyboard,
    keyboard: true,
  ),
];
