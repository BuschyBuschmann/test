// Abhaken auf dem Plan-Pfad (F2-4b2; Plan 8.3, 8.4, B-23, T-5, N1, S25,
// O-47). Reine Dart-Logik, ohne Flutter (KONVENTIONEN 3).
//
// - Erster Haken des Tages: Streak (+1), Einheit erledigt, Ring-Puls, Feier;
//   der Zustand davor wird als Rücknahmebasis (`day.undoBase`) abgelegt.
//   Zurückgestellte Uhr (S25): nur das Häkchen, Streak und Einheit bleiben.
// - Weitere Haken: nur `day.checked`.
// - Haken zurück: entfernt ihn und öffnet den Tag wieder (`done = false`,
//   Annahme N2). Der letzte Haken zurück spielt die Rücknahmebasis ein
//   (Einheit offen, Streak, Puls und Feier wie vorher).
// - „Fertig für heute“: `done = true` (zählt dann fürs Wochenziel, N1).
//
// Positionen, die nicht (mehr) auf der Liste des Tages stehen, sind
// wirkungslos: sie lassen sich weder abhaken noch zurücknehmen. Ein schon
// abgehakter, inzwischen nicht mehr gelisteter Eintrag bleibt in `checked`
// und hält den Tag gezählt (er wird in Streak und Einheit nicht
// zurückgenommen). Alle Funktionen sind idempotent (Doppeltipp).
import 'app_state.dart';
import 'clock.dart';
import 'day_program.dart';
import 'framework.dart';
import 'path_derivation.dart';
import 'plan_today.dart';
import 'streak.dart';

/// Ergebnis eines Schritts. Bei Wirkungslosigkeit ist [state] der alte Zustand
/// und [applied] `false`.
class PlanTrainingStep {
  const PlanTrainingStep({
    required this.state,
    required this.applied,
    this.countedForStreak = false,
  });

  final AppState state;
  final bool applied;

  /// Nur beim ersten Haken: `true`, wenn er für den Streak zählt (nicht bei
  /// zurückgestellter Uhr, S25).
  final bool countedForStreak;
}

/// Die Positionen, die am Tag [day] auf „Heute“ stehen: Füllregel aus dem Plan
/// ([buildTodayPlan]) für [day].dayKey; eine getauschte Position
/// (`day.swapped`, aus-ID → ein-ID) wird an gleicher Stelle ersetzt, entfernte
/// (`day.removed`) fallen weg. Unbekannte oder schon gelistete Tausch-Ziele
/// bleiben unbeachtet. Grundlage für Abhaken, Session-Momentaufnahme und
/// Anzeige (eine Stelle für alle, Plan F2-4b2 Risiko 5).
List<PlanItem> planItemsForDay({
  required Plan plan,
  required DayProgramState day,
  required int timeChoice,
}) {
  final List<PlanItem> base = buildTodayPlan(
    plan: plan,
    localDay: day.dayKey,
    timeChoice: timeChoice,
  ).items;
  final Set<String> baseIds = <String>{for (final PlanItem i in base) i.id};
  final List<PlanItem> out = <PlanItem>[];
  for (final PlanItem item in base) {
    PlanItem shown = item;
    final String? inId = day.swapped[item.id];
    if (inId != null && !baseIds.contains(inId)) {
      shown = plan.itemById(inId) ?? item;
    }
    if (day.removed.contains(shown.id)) continue;
    if (out.any((PlanItem i) => i.id == shown.id)) continue;
    out.add(shown);
  }
  return List<PlanItem>.unmodifiable(out);
}

/// Hakt [itemId] am Tag [forDay] ab. Wirkungslos, wenn [forDay] nicht der Tag
/// des Programms ist, die Position nicht in [listedItemIds] steht oder schon
/// abgehakt ist.
///
/// Erster Haken des Tages (`checked` leer): Rücknahmebasis ablegen; zählt der
/// Tag für den Streak, `StreakEngine.logTraining`, [unitToComplete] erledigt
/// (`withUnitCompleted`), Puls und Feier wie „Training eintragen“. Ohne offene
/// Einheit (Endfall) zählt der Haken nur für den Streak.
PlanTrainingStep applyCheck(
  AppState s, {
  required LocalDay forDay,
  required String itemId,
  required Iterable<String> listedItemIds,
  required String? unitToComplete,
}) {
  final DayProgramState d = s.day;
  if (forDay != d.dayKey ||
      d.checked.contains(itemId) ||
      !listedItemIds.contains(itemId)) {
    return PlanTrainingStep(state: s, applied: false);
  }
  final List<String> checked = <String>[...d.checked, itemId];
  if (d.checked.isNotEmpty) {
    return PlanTrainingStep(
      state: s.copyWith(day: d.copyWith(checked: checked)),
      applied: true,
    );
  }

  final DayUndoBase base = DayUndoBase(
    streak: s.streak,
    completedUnitIds: s.path.completedUnitIds,
    pulsePending: s.path.pulsePending,
    celebrationDay: s.celebration?.day,
    celebrationUnitId: s.celebration?.unitId,
  );
  final DayProgramState day = d.copyWith(checked: checked, undoBase: base);
  final StreakState evaluated = StreakEngine.evaluate(s.streak, forDay);
  if (!StreakEngine.canCount(evaluated, forDay)) {
    // S25: Uhr zurückgestellt. Nur das Häkchen zählt.
    return PlanTrainingStep(
      state: s.copyWith(streak: evaluated, day: day),
      applied: true,
    );
  }
  return PlanTrainingStep(
    state: s.copyWith(
      streak: StreakEngine.logTraining(evaluated, forDay),
      path: unitToComplete == null
          ? s.path
          : PathState(
              completedUnitIds: withUnitCompleted(
                s.path.completedUnitIds,
                unitToComplete,
              ),
              pulsePending: unitToComplete,
            ),
      day: day,
      celebration: CelebrationState(day: forDay, unitId: unitToComplete),
    ),
    applied: true,
    countedForStreak: true,
  );
}

/// Nimmt den Haken [itemId] am Tag [forDay] zurück und öffnet den Tag wieder
/// (`done = false`). Wirkungslos, wenn [forDay] nicht der Tag des Programms
/// ist, die Position nicht abgehakt oder nicht (mehr) gelistet ist.
///
/// Letzter Haken zurück (`checked` danach leer): Rücknahmebasis einspielen
/// (Streak, erledigte Einheiten, Puls, Feier) und leeren.
PlanTrainingStep applyUncheck(
  AppState s, {
  required LocalDay forDay,
  required String itemId,
  required Iterable<String> listedItemIds,
}) {
  final DayProgramState d = s.day;
  if (forDay != d.dayKey ||
      !d.checked.contains(itemId) ||
      !listedItemIds.contains(itemId)) {
    return PlanTrainingStep(state: s, applied: false);
  }
  final List<String> remaining = <String>[
    for (final String id in d.checked)
      if (id != itemId) id,
  ];
  if (remaining.isNotEmpty) {
    return PlanTrainingStep(
      state: s.copyWith(day: d.copyWith(checked: remaining, done: false)),
      applied: true,
    );
  }
  final DayProgramState day = d.copyWith(
    checked: const <String>[],
    done: false,
    clearUndoBase: true,
  );
  final DayUndoBase? base = d.undoBase;
  if (base == null) {
    return PlanTrainingStep(state: s.copyWith(day: day), applied: true);
  }
  final LocalDay? celebrationDay = base.celebrationDay;
  return PlanTrainingStep(
    state: s.copyWith(
      streak: base.streak,
      path: PathState(
        completedUnitIds: base.completedUnitIds,
        pulsePending: base.pulsePending,
      ),
      day: day,
      celebration: celebrationDay == null
          ? null
          : CelebrationState(
              day: celebrationDay,
              unitId: base.celebrationUnitId,
            ),
      clearCelebration: celebrationDay == null,
    ),
    applied: true,
  );
}

/// „Fertig für heute“ am Tag [forDay]: `done = true`. Wirkungslos, wenn
/// [forDay] nicht der Tag des Programms ist, der Tag schon abgeschlossen ist
/// oder keine gelistete Position abgehakt ist. Die Einheit ist schon mit dem
/// ersten Haken erledigt (N1); Streak und Pfad ändern sich hier nicht.
PlanTrainingStep applyFinish(
  AppState s, {
  required LocalDay forDay,
  required Iterable<String> listedItemIds,
}) {
  final DayProgramState d = s.day;
  if (forDay != d.dayKey ||
      d.done ||
      !d.checked.any((String id) => listedItemIds.contains(id))) {
    return PlanTrainingStep(state: s, applied: false);
  }
  return PlanTrainingStep(
    state: s.copyWith(day: d.copyWith(done: true)),
    applied: true,
  );
}
