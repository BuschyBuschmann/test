// Gemeinsame Zustände der Szenarien (V3-2: aus `scenarios.dart` herausgelöst,
// ohne inhaltliche Änderung): Verletzungsdatum, Onboarding-, Abschluss- und
// Pfad-Zustand und die beiden Streaks. Die Bereichsdateien
// (`scenarios_components`, `scenarios_app`, `scenarios_path`,
// `scenarios_today`, `scenarios_iceberg`) importieren sie; die Namen sind
// dafür öffentlich geworden (vorher `_today`, `_completedState` …).

import '../logic/app_state.dart';
import '../logic/clock.dart';
import '../logic/day_program.dart';
import '../logic/manny_look.dart';
import '../logic/manny_state.dart';
import '../logic/streak.dart';
import '../logic/injury_type.dart';
import 'preview_texts.dart';
import 'scenario_core.dart';

LocalDay scenarioToday(ScenarioEnv env) => LocalDay.from(env.now);

/// Verletzungsdatum der Beispiel-Szenarien: 3. September 2026.
const LocalDay exampleInjuryDay = LocalDay(2026, 9, 3);

/// Zustand des Onboardings; [step] ist der Zustandsschritt 0 … 4 (0 = Look,
/// 1 Name, 2 Datenschutz, 3 Verletzungstyp, 4 Datum). Die Kennungen `ob1-*` bis
/// `ob4-*` der Szenarien stammen aus den vier Schritten von Ausschnitt 1 und
/// bleiben stabil: `ob1-*` = Name (jetzt Schritt 2), `ob2` = Datenschutz (3),
/// `ob3-*` = Verletzungstyp (4), `ob4-*` = Datum (5); `ob0-*` ist der neue
/// Look-Schritt.
AppState onboardingState(
  ScenarioEnv env, {
  int step = 1,
  String name = '',
  InjuryType? type,
  String other = '',
  LocalDay? date,
  bool consent = false,
  bool completed = false,
  MannyLook look = MannyLook.defaultLook,
}) {
  return AppState.initial(scenarioToday(env)).copyWith(
    mannyLook: look,
    onboarding: OnboardingState(
      completed: completed,
      step: step,
      name: name,
      injuryType: type,
      injuryOther: other,
      injuryDate: date,
    ),
    consent: consent
        ? ConsentState(
            acceptedAt: env.now.toUtc(),
            version: ConsentState.kVersion,
          )
        : null,
  );
}

AppState completedState(ScenarioEnv env) => onboardingState(
  env,
  step: kLastOnboardingStep,
  name: PreviewTexts.nameValue,
  type: InjuryType.acl,
  date: scenarioToday(env).addDays(-30),
  consent: true,
  completed: true,
);
AppState pathState(
  ScenarioEnv env, {
  int daysSinceInjury = 30,
  StreakState streak = const StreakState(),
  MannyState? manny,
  List<String> completed = const <String>[],
  String? pulse,
  CelebrationState? celebration,
  bool dayDone = false,
}) {
  final LocalDay today = scenarioToday(env);
  return completedState(env).copyWith(
    onboarding: OnboardingState(
      completed: true,
      step: kLastOnboardingStep,
      name: PreviewTexts.nameValue,
      injuryType: InjuryType.acl,
      injuryDate: today.addDays(-daysSinceInjury),
    ),
    streak: streak,
    manny:
        manny ??
        MannyState(
          lastShown: <MannyOccasion, LocalDay>{MannyOccasion.fact: today},
        ),
    path: PathState(completedUnitIds: completed, pulsePending: pulse),
    celebration: celebration,
    day: DayProgramState(dayKey: today, done: dayDone),
  );
}

/// Streak 12, gestern trainiert (aktiv).
StreakState streakActive(ScenarioEnv env) {
  final LocalDay today = scenarioToday(env);
  return StreakState(
    count: 12,
    lastTrainingDay: today.addDays(-1),
    evaluatedThrough: today.addDays(-1),
  );
}

/// Streak 12, vorgestern trainiert, gestern per Freeze gedeckt (eingefroren).
StreakState streakFrozen(ScenarioEnv env) {
  final LocalDay today = scenarioToday(env);
  return StreakState(
    count: 12,
    freezes: 1,
    lastTrainingDay: today.addDays(-2),
    evaluatedThrough: today.addDays(-1),
    coveredInGap: 1,
  );
}
