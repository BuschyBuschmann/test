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
import '../../l10n/strings_de.dart';
import '../../logic/day_program.dart';
import '../../logic/exercise_duration.dart';
import '../../logic/framework.dart';
import '../../logic/path_derivation.dart';
import '../../logic/path_generator.dart';
import '../../logic/path_model.dart' show UnitKind;
import '../../logic/path_view_model.dart';
import '../../logic/plan_today.dart' show totalMinutesOf;
import '../../logic/plan_today_view.dart';
import '../../logic/plan_training.dart';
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

/// Was „Heute“ im Backend-Modus zeigt (F2-4b2, B2-A8, B2-A10). Der Demo-Modus
/// ist immer [items].
enum TodayContent {
  /// Übungsliste aus dem Plan (bzw. Beispielprogramm im Demo-Modus).
  items,

  /// Plan ohne Phasen (A5): Kopf „Heute“ und `PlanPendingCard`, kein
  /// Fertig-Knopf.
  noPhases,

  /// Plan mit Phasen, aber ohne freigegebene Position für heute: „Heute noch
  /// nichts geplant.“, ohne „Eigene Übung“.
  nothingPlanned,

  /// Gebundener Patient, Plan (noch) nicht da: Laden bzw. Fehler zeigt die
  /// Oberfläche über die Quelle, nie Demo-Daten.
  unavailable,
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
    this.content = TodayContent.items,
    this.checked = const <String>{},
    this.totalWeeks = kPathWeeks,
    this.bound = false,
    this.stale = false,
    this.staleSince,
    this.unsentCount = 0,
    this.allRemoved = false,
    this.shortened = false,
    this.unshortenedMinutes = 0,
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

  /// Backend-Modus (F2-4b2, Plan 8.3, 8.4, B-23, B-37): „Heute“ aus dem Plan.
  ///
  /// - [derived] ist die Pfadsicht der Sitzung (`BackendSession.derivedPath`),
  ///   [framework] ihr Framework (`null`: Plan fehlt, [TodayContent.unavailable]).
  /// - Die Liste ist `planItemsForDay` (dieselbe Quelle wie das Abhaken, ohne
  ///   leichtere Varianten); Name aus `Exercise`, Menge aus `formatItemAmount`,
  ///   Minuten aus `estimateItemMinutes`. Fehlt die Übung im Katalog, steht
  ///   „Übung“.
  /// - [checked] sind die abgehakten IDs, die noch auf der Liste stehen.
  /// - Heutige Einheit: ab dem ersten Haken ist sie schon erledigt (N1); sie
  ///   wird als die Einheit erkannt, die gegenüber der Rücknahmebasis neu
  ///   erledigt ist. Das Wochenziel zieht sie ab, solange sie fürs Wochenziel
  ///   zählt und der Tag nicht abgeschlossen ist (`!day.done`); Phasen-
  ///   Abschluss und Return to Sport zählen nie, nie über 4.
  /// - Rückkehr zum Sport: Gesamtwochen M des Plans (N7), Woche aus der
  ///   Kalenderrechnung seit dem Bezugsdatum wie im Demo.
  /// - [unsentCount] ist `deferredCount + blockedCount` (A10).
  /// - [pain] ist der Schmerz des heutigen Tages-Check-ups
  ///   (`BackendSession.todayPain`, F2-6): ab der Schwelle die gekürzte
  ///   Fassung, dieselbe wie beim Abhaken, in Detail, Packliste und Session.
  factory TodayData.fromPlan({
    required AppState state,
    required LocalDay today,
    required Framework? framework,
    required DerivedPath derived,
    bool stale = false,
    DateTime? staleSince,
    int unsentCount = 0,
    int? pain,
  }) {
    final StreakView streak = StreakEngine.view(state.streak);
    final PathViewModel model = derived.model;
    final Plan? plan = framework?.plan;
    final bool dayDone = state.day.done;

    final List<PlanItem> listed = (plan == null || model.isEmpty)
        ? const <PlanItem>[]
        : planItemsForDay(
            plan: plan,
            day: state.day,
            timeChoice: state.prefs.timeChoice,
            pain: pain,
          );
    // „Alles entfernt“: Die Liste ist leer, weil der Nutzer die offenen
    // Übungen entfernt hat (ohne Entfernen stünde etwas darauf).
    final bool allRemoved =
        listed.isEmpty &&
        plan != null &&
        !model.isEmpty &&
        state.day.removed.isNotEmpty &&
        planItemsForDay(
          plan: plan,
          day: state.day.copyWith(removed: const <String>[]),
          timeChoice: state.prefs.timeChoice,
          pain: pain,
        ).isNotEmpty;
    final Set<String> listedIds = <String>{
      for (final PlanItem i in listed) i.id,
    };
    // Kürzung bei Schmerz (F2-6, Ergänzung 5, 6): welche Positionen von den
    // Angaben des Physios abweichen und wie lang die Liste ungekürzt wäre.
    final Map<String, ShortenedItem> changed = (plan == null || model.isEmpty)
        ? const <String, ShortenedItem>{}
        : shortenedItemsForDay(
            plan: plan,
            day: state.day,
            timeChoice: state.prefs.timeChoice,
            pain: pain,
          );
    final bool shortened =
        plan != null &&
        !model.isEmpty &&
        isTodayShortened(
          plan: plan,
          day: state.day,
          timeChoice: state.prefs.timeChoice,
          pain: pain,
        );
    final int unshortenedMinutes = !shortened
        ? 0
        : totalMinutesOf(
            planItemsForDay(
              plan: plan,
              day: state.day,
              timeChoice: state.prefs.timeChoice,
            ),
          );
    String planName(PlanItem i) =>
        framework?.exerciseById(i.exerciseId)?.name ?? S.categoryExercise;
    ShortenedInfo? shortenedInfo(PlanItem shown) {
      final ShortenedItem? c = changed[shown.id];
      if (c == null) return null;
      if (c.lighter) return ShortenedInfo.lighter(planName(c.planned));
      return shortenedAmountOf(shown, c.planned);
    }

    final Set<String> checked = <String>{
      for (final String id in state.day.checked)
        if (listedIds.contains(id)) id,
    };

    // Einheit, die der erste Haken des Tages erledigt hat.
    UnitView? doneToday;
    final DayUndoBase? base = state.day.undoBase;
    if (state.day.checked.isNotEmpty && base != null) {
      for (final String id in state.path.completedUnitIds) {
        if (!base.completedUnitIds.contains(id)) {
          doneToday = model.unitById(id);
          break;
        }
      }
    }
    final UnitView? unit = doneToday ?? model.today;
    final UnitView? next = doneToday != null ? model.today : model.next;

    int done = model.weekGoalDone;
    if (unit != null) {
      done = 0;
      for (final WeekView w in model.weeks) {
        if (w.week == unit.week) done = w.doneCount;
      }
    }
    if (doneToday != null && !dayDone && doneToday.countsForWeekGoal) {
      done -= 1;
    }
    done = done.clamp(0, kWeekGoalTotal);

    final int totalWeeks = model.boss?.week ?? 0;
    final LocalDay reference = framework?.injury?.referenceDate ?? today;
    final int raw = reference.daysUntil(today) < 0
        ? 1
        : reference.daysUntil(today) ~/ 7 + 1;
    final RtsCell rts = raw > totalWeeks
        ? RtsCell.after
        : (raw == totalWeeks ? RtsCell.thisWeek : RtsCell.weeks);

    final TodayContent content = !derived.available
        ? TodayContent.unavailable
        : model.isEmpty
        ? TodayContent.noPhases
        : listed.isEmpty
        ? TodayContent.nothingPlanned
        : TodayContent.items;

    return TodayData._(
      model: model,
      unit: unit,
      next: next,
      week: derived.week,
      weekDone: done,
      rts: rts,
      rtsWeeks: totalWeeks - derived.week,
      streak: streak,
      exercises: <DisplayedExercise>[
        for (final PlanItem i in listed)
          DisplayedExercise(
            id: i.id,
            name:
                framework?.exerciseById(i.exerciseId)?.name ??
                S.categoryExercise,
            reps: formatItemAmount(i),
            minutes: estimateItemMinutes(i),
            isCustom: false,
            shortened: shortenedInfo(i),
            exerciseId: i.exerciseId,
          ),
      ],
      dayDone: dayDone,
      todayCountsForGoal: !dayDone && unit != null && unit.countsForWeekGoal,
      content: content,
      checked: checked,
      totalWeeks: totalWeeks,
      bound: true,
      stale: stale,
      staleSince: staleSince,
      unsentCount: unsentCount,
      allRemoved: allRemoved,
      shortened: shortened,
      unshortenedMinutes: unshortenedMinutes,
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

  /// Zustand der Seite (nur im Backend-Modus etwas anderes als [items]).
  final TodayContent content;

  /// Abgehakte Positionen, die noch auf der Liste stehen (Demo: leer).
  final Set<String> checked;

  /// Gesamtwochen für „Woche N von M“ (Demo 12, Backend: Summe der
  /// geplanten Wochen des Plans, N7).
  final int totalWeeks;

  /// Backend-Modus (gebundener Patient).
  final bool bound;

  /// Der Plan stammt aus dem Zwischenspeicher (A8).
  final bool stale;
  final DateTime? staleSince;

  /// Plan mit Inhalt für heute, aber alle offenen Übungen wurden entfernt
  /// (Rückgängig bleibt in der Snackbar erreichbar).
  final bool allRemoved;

  /// Nicht gesendete Einträge: `deferredCount + blockedCount` (A10).
  final int unsentCount;

  /// Die Liste ist heute gekürzt („Heute etwas kürzer“, Ergänzung 5, 6.1):
  /// Schmerz ab der Schwelle **und** die Liste ändert sich dadurch.
  final bool shortened;

  /// Dauer der ungekürzten Liste derselben Zeitwahl in Minuten (nur mit
  /// [shortened], sonst 0); die gekürzte Dauer ist `totalMinutes(exercises)`.
  final int unshortenedMinutes;

  /// Das heutige Training zählt fürs Wochenziel (Trainingstag, Ziel-Training)
  /// und ist noch nicht eingetragen: sein Segment ist ein Rahmen.
  final bool todayCountsForGoal;

  /// Anzahl der erledigten Übungen der Liste (für „N von M“).
  int get checkedCount => checked.length;

  /// Return to Sport ist heute dran (Flagge, startbar).
  bool get rtsToday => unit?.kind == UnitKind.boss;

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
