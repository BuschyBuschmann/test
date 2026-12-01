// `TodayData` (Design-Brief v3 7.1a, 7.2, 7.3; Plan V3-7): die Sicht, die
// Heute A und Heute D gemeinsam zeigen. Eine Quelle für beide Ansichten: der
// Beispielpfad über `PathViewModel` (Name der Einheit, Wochenziel „N von 4“,
// Return to Sport) plus Streak und Tagesprogramm aus dem `AppState`.
//
// Zählregel (E-V3-2): Das Wochenziel zählt nur Trainingstage und
// Ziel-Training; es steigt erst nach einem abgeschlossenen Training. Ist das
// heutige Training schon eingetragen (`day.done`), ist die „heutige Einheit“ der
// Anzeige die soeben erledigte, die nächste steht unter „danach“.
import '../../logic/app_state.dart';
import '../../logic/clock.dart';
import '../../logic/day_program.dart';
import '../../logic/path_generator.dart';
import '../../logic/path_model.dart' show UnitKind;
import '../../logic/path_view_model.dart';
import '../../logic/streak.dart';

/// Return to Sport in der Tafel (Brief 7.2).
enum RtsCell {
  /// Noch Wochen bis Woche 12: Zahl und „Wochen“.
  weeks,

  /// Woche 12: „diese Woche“.
  thisWeek,

  /// Nach Woche 12: Zelle entfällt, „Woche N von 12“.
  after,
}

class TodayData {
  TodayData._({
    required this.model,
    required this.unit,
    required this.next,
    required this.week,
    required this.weekDone,
    required this.rts,
    required this.rtsWeeks,
    required this.streak,
    required this.exercises,
    required this.dayDone,
    required this.todayCountsForGoal,
  });

  /// Aus dem Zustand. [today] ist der Kalendertag der Uhr.
  factory TodayData.from(AppState state, LocalDay today) {
    final PathProgress progress = computePathProgress(
      injuryDate: state.onboarding.injuryDate,
      today: today,
      completedUnitIds: state.path.completedUnitIds,
    );
    final PathViewModel model = PathViewModel.fromProgress(progress);
    final bool dayDone = state.day.done;
    final UnitView? unit = dayDone
        ? (model.lastReward?.unit ?? model.today)
        : model.today;
    final UnitView? next = dayDone ? model.today : model.next;
    final int weekRef = unit?.week ?? model.weekGoalWeek;
    int done = model.weekGoalDone;
    for (final WeekView w in model.weeks) {
      if (w.week == weekRef) done = w.doneCount;
    }
    // Woche der Kopfzeile ist auf 12 begrenzt; „nach Woche 12“ braucht die
    // ungekürzte Zählung.
    final LocalDay? injury = state.onboarding.injuryDate;
    final int raw = injury == null || injury.daysUntil(today) < 0
        ? 1
        : injury.daysUntil(today) ~/ 7 + 1;
    final RtsCell rts = raw > kPathWeeks
        ? RtsCell.after
        : (raw == kPathWeeks ? RtsCell.thisWeek : RtsCell.weeks);
    return TodayData._(
      model: model,
      unit: unit,
      next: next,
      week: progress.week,
      weekDone: done,
      rts: rts,
      rtsWeeks: kPathWeeks - progress.week,
      streak: StreakEngine.view(state.streak),
      exercises: deriveExercises(state.day, state.prefs.timeChoice),
      dayDone: dayDone,
      todayCountsForGoal: !dayDone && unit != null && unit.countsForWeekGoal,
    );
  }

  final PathViewModel model;

  /// Heutige Einheit (nach dem Eintragen die soeben erledigte); `null` im
  /// Endfall.
  final UnitView? unit;

  /// „Danach“.
  final UnitView? next;

  /// Woche der Kopfzeile (1 bis 12).
  final int week;

  /// Wochenziel: erledigte Trainings dieser Woche (0 bis 4).
  final int weekDone;
  final RtsCell rts;

  /// Wochen bis Woche 12 (nur bei [RtsCell.weeks]).
  final int rtsWeeks;
  final StreakView streak;
  final List<DisplayedExercise> exercises;
  final bool dayDone;

  /// Das heutige Training zählt fürs Wochenziel (Trainingstag, Ziel-Training)
  /// und ist noch nicht eingetragen: sein Segment ist ein Rahmen.
  final bool todayCountsForGoal;

  int get weekTotal => kWeekGoalTotal;
  bool get goalReached => weekDone >= kWeekGoalTotal;
  bool get frozen => streak.display == StreakDisplay.frozen;
  String? get unitName => unit?.name;
  String? get nextName => next?.name;

  /// Index des Rahmen-Segments („heute offen“) oder `null`.
  int? get todayIndex =>
      todayCountsForGoal && weekDone < kWeekGoalTotal ? weekDone : null;

  /// Symbol vor der Einheit auf der Übungskarte (Stern, Pokal, Fahne).
  UnitSymbol? get unitSymbol {
    final UnitView? u = unit;
    if (u == null) return null;
    switch (u.kind) {
      case UnitKind.trainingDay:
        return null;
      case UnitKind.weekGoal:
        return UnitSymbol.star;
      case UnitKind.phaseEnd:
        return UnitSymbol.trophy;
      case UnitKind.boss:
        return UnitSymbol.flag;
    }
  }
}

enum UnitSymbol { star, trophy, flag }
