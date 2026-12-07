// Reine Sicht auf den Pfad für Design-Brief v3 (7.1a, E-V3-2, E-V3-3, E-V3-4;
// Plan Redesign v3, Abschnitt 1.3, Paket V3-L). Reine Dart-Logik (Konvention 3).
//
// Eine Schnittstelle für beide Pfadquellen: den Beispielpfad
// (`computePathProgress`) und den Phasenpfad (`buildPathFromPhases`). Was
// „erledigt“ heißt, entscheiden die Quellen (Beispielpfad auch kalendarisch,
// Phasenpfad nur über `completedUnitIds`); diese Sicht liest nur deren Status.
import '../l10n/strings_de.dart';
import 'path_from_phases.dart';
import 'path_generator.dart';
import 'path_model.dart';

/// Zustand einer Einheit (Brief 7.1a): offen, heute, erledigt, ausgelassen.
/// „Ausgelassen“ gibt es nur im Phasenpfad (Regel 6).
enum UnitState { open, today, done, skipped }

/// Zustand eines Reiters im Eisberg (E-V3-4, Erratum E-V3-7, Plan 8.3, B-38):
/// geschafft, aktuell, gesperrt oder ausgelassen.
///
/// `skipped` steht für „ausgelassen“ **und** „teilweise erledigt“: eine Phase
/// vor der aktiven, deren Einheiten nicht alle erledigt sind. Das Aussehen ist
/// gleich, nur das Wort unterscheidet sich; [PhaseView.partlyDone] trennt die
/// beiden. „Geschafft“ (`done`) gibt es nur bei vollständiger Erledigung.
/// Der Reiter „Ziel“ ist nie `skipped`.
enum PathTabState { done, current, locked, skipped }

/// Ergebnis einer Phase (E-V3-7, Abschnitt 1): geschafft (alles erledigt),
/// teilweise erledigt, ausgelassen oder offen (noch nichts zu sagen: gesperrte
/// Phase, aktuelle Phase ohne erledigte Einheit).
///
/// „Geschafft“ gilt nur für eine Phase, die nicht gesperrt ist; eine
/// vollständig erledigte Phase nach der aktiven bleibt `open` (Reiter
/// `locked`). Grundlage für jedes Wort „Phase N geschafft/ausgelassen/
/// teilweise erledigt“ in der Oberfläche.
enum PhaseOutcome { done, partial, skipped, open }

/// Markierung einer Woche vor der aktuellen (E-V3-7, 3.6, UI-V3-95): keine,
/// ausgelassen (keine Einheit erledigt) oder teilweise (mindestens eine
/// erledigt, Wochenziel nicht erreicht). Den Vorrang von erledigt, heute und
/// gesperrt regelt die Wochenzeile; hier steht nur, was die Daten über
/// Ausgelassenes sagen.
enum WeekMark { none, skipped, partial }

/// Zustand des Reiters „Ziel“ (Return to Sport): gesperrt, heute, geschafft.
enum GoalTabState { locked, today, done }

/// Belohnung nach einem Training (Brief 7.8): keine, Stern (Ziel-Training),
/// Pokal (Phasen-Abschluss, Return to Sport).
enum RewardKind { none, star, trophy }

/// Ein Wochenziel besteht aus vier Trainings: drei Trainingstage und dem
/// Ziel-Training (E-V3-2). Phasen-Abschluss und Return to Sport zählen nicht.
const int kWeekGoalTotal = kTrainingDaysPerWeek + 1;

/// Mehr Wochen je Phase als hier zeigt der Eisberg-Reiter als Spielplan
/// (E-V3-4, „zu lang“).
const int kIcebergMaxWeeks = 12;

/// Eine Einheit mit Zustand.
class UnitView {
  const UnitView({
    required this.unit,
    required this.state,
    required this.index,
  });

  final PathUnit unit;
  final UnitState state;

  /// Position in der Pfadreihenfolge.
  final int index;

  String get id => unit.id;
  UnitKind get kind => unit.kind;

  /// Wochennummer der Einheit (absolut). Beim Phasen-Abschluss die letzte Woche
  /// der Phase („nach Woche N“), bei einer Phase ohne Wochen die Woche davor
  /// (0 am Anfang des Pfads).
  int get week => unit.week;

  /// Name der Einheit (überall gleich): „Trainingstag N“, „Ziel-Training“,
  /// „Phasen-Abschluss“, „Return to Sport“.
  String get name {
    switch (unit.kind) {
      case UnitKind.trainingDay:
        return S.unitTrainingDay(unit.dayNumber);
      case UnitKind.weekGoal:
        return S.unitGoalTraining;
      case UnitKind.phaseEnd:
        return S.unitPhaseEnd;
      case UnitKind.boss:
        return S.unitBoss;
    }
  }

  /// Zählt die Einheit fürs Wochenziel?
  bool get countsForWeekGoal =>
      unit.kind == UnitKind.trainingDay || unit.kind == UnitKind.weekGoal;
}

/// Eine Woche mit Tag 1 bis 3 und Ziel-Training.
class WeekView {
  const WeekView({
    required this.week,
    required this.phase,
    required this.days,
    required this.goal,
  });

  /// Absolute Wochennummer (1-basiert).
  final int week;

  /// Phase (1-basiert).
  final int phase;

  /// Trainingstage 1 bis 3 in dieser Reihenfolge.
  final List<UnitView> days;

  /// Ziel-Training.
  final UnitView goal;

  Iterable<UnitView> get trainings => <UnitView>[...days, goal];

  /// Erledigte Trainings dieser Woche (0 bis 4).
  int get doneCount =>
      trainings.where((UnitView u) => u.state == UnitState.done).length;

  /// Wochenziel geschafft: alle vier Trainings erledigt.
  bool get goalReached => doneCount == kWeekGoalTotal;

  /// Ist eine Einheit dieser Woche (Tag 1–3, Ziel) die heutige?
  bool get hasToday =>
      trainings.any((UnitView u) => u.state == UnitState.today);

  /// Ausgelassenes in dieser Woche: `skipped`, wenn keine Einheit erledigt und
  /// mindestens eine ausgelassen ist; `partial`, wenn mindestens eine erledigt
  /// und mindestens eine ausgelassen ist; sonst `none`. Eine Woche mit
  /// erreichtem Wochenziel oder mit heutiger Einheit hat nie eine Markierung
  /// (Vorrang erledigt, heute).
  WeekMark get mark {
    if (goalReached || hasToday) return WeekMark.none;
    if (!trainings.any((UnitView u) => u.state == UnitState.skipped)) {
      return WeekMark.none;
    }
    return doneCount > 0 ? WeekMark.partial : WeekMark.skipped;
  }

  /// Zustand des Wochenknotens (Saisonstreifen, Eisberg): erledigt nur mit
  /// erledigtem Ziel-Training; ausgelassen, wenn das Ziel-Training es ist;
  /// heute, wenn eine Einheit der Woche dran ist; sonst offen.
  UnitState get nodeState {
    if (goal.state == UnitState.done) return UnitState.done;
    if (goal.state == UnitState.skipped) return UnitState.skipped;
    if (hasToday) return UnitState.today;
    return UnitState.open;
  }
}

/// Eine Phase mit ihren Wochen und dem Phasen-Abschluss.
class PhaseView {
  const PhaseView({
    required this.number,
    required this.firstWeek,
    required this.weeks,
    required this.end,
    required this.tabState,
  });

  /// Phase 1 bis n.
  final int number;

  /// Erste Woche der Phase (absolut), auch bei einer Phase ohne Wochen: Summe
  /// der Wochen der Vorphasen plus 1 („kommt in Woche W“).
  final int firstWeek;

  final List<WeekView> weeks;

  /// Phasen-Abschluss dieser Phase (Gipfel im Eisberg).
  final UnitView end;

  final PathTabState tabState;

  /// Dieselbe Phase mit anderem Reiterzustand.
  PhaseView withTabState(PathTabState state) => PhaseView(
    number: number,
    firstWeek: firstWeek,
    weeks: weeks,
    end: end,
    tabState: state,
  );

  /// Wochenzahl W der Phase (kann 0 sein).
  int get weekCount => weeks.length;

  /// Absolute Wochennummern der Phase.
  List<int> get weekNumbers =>
      List<int>.unmodifiable(weeks.map((WeekView w) => w.week));

  /// Mehr als 12 Wochen: der Reiter zeigt den Spielplan statt des Eisbergs.
  bool get tooLong => weekCount > kIcebergMaxWeeks;

  /// „Phasen-Abschluss · nach Woche N“: Woche der Einheit.
  int get endAfterWeek => end.week;

  /// Phase geschafft im Sinn der Gipfelfahne: Phasen-Abschluss erledigt.
  bool get endDone => end.state == UnitState.done;

  /// Alle Einheiten der Phase (Trainingstage, Ziel-Trainings, Abschluss).
  Iterable<UnitView> get units => <UnitView>[
    for (final WeekView w in weeks) ...w.trainings,
    end,
  ];

  /// Vollständig erledigt (B-38): jede Einheit erledigt, auch der Abschluss.
  /// Nur dann gilt die Phase als „geschafft“ („Phase N geschafft“, Fahne,
  /// `S.phaseDoneWeeks`).
  bool get isComplete => units.every((UnitView u) => u.state == UnitState.done);

  /// Zählt als „geschafft“: vollständig erledigt und nicht gesperrt. Eine
  /// gesperrte Phase (nach der aktiven) zählt nie, auch wenn alle ihre
  /// Einheiten erledigt sind (RTS erledigt, Physio schaltet zurück).
  bool get countsAsDone => isComplete && tabState != PathTabState.locked;

  /// Ergebnis der Phase (E-V3-7): `done` nur bei vollständiger Erledigung und
  /// nicht gesperrt; im Reiter `skipped` `partial` oder `skipped`; im aktuellen
  /// Reiter `partial`, sobald eine Einheit erledigt ist; sonst `open`.
  PhaseOutcome get outcome {
    if (tabState == PathTabState.locked) return PhaseOutcome.open;
    if (isComplete) return PhaseOutcome.done;
    final bool any = units.any((UnitView u) => u.state == UnitState.done);
    if (tabState == PathTabState.skipped) {
      return any ? PhaseOutcome.partial : PhaseOutcome.skipped;
    }
    return any ? PhaseOutcome.partial : PhaseOutcome.open;
  }

  /// „Teilweise erledigt“ statt „ausgelassen“ (E-V3-7): nur bei
  /// `tabState == skipped`; mindestens eine, aber nicht alle Einheiten sind
  /// erledigt. Bei „ausgelassen“ ist keine Einheit erledigt.
  bool get partlyDone =>
      tabState == PathTabState.skipped &&
      units.any((UnitView u) => u.state == UnitState.done);
}

/// Ein Reiter der Eisberg-Ansicht: Phase 1…n, dann „Ziel“.
class PathTab {
  const PathTab({
    required this.phase,
    required this.state,
    this.partial = false,
  });

  /// Phasennummer; `null` beim Reiter „Ziel“.
  final int? phase;
  final PathTabState state;

  /// „Teilweise erledigt“ statt „ausgelassen“ (nur bei `state == skipped`,
  /// gleich [PhaseView.partlyDone]); der Reiter „Ziel“ ist nie `partial`.
  final bool partial;

  bool get isGoal => phase == null;
}

/// Belohnung und Folgeinformation zu einem erledigten Training (Brief 7.8).
class RewardView {
  const RewardView({
    required this.unit,
    required this.kind,
    required this.weekDone,
    required this.weekGoalReached,
    required this.phase,
    required this.next,
  });

  /// Das Training, auf das sich die Belohnung bezieht.
  final UnitView unit;
  final RewardKind kind;

  /// Wochenziel-Zähler der Woche dieses Trainings (0 bis 4) nach dem
  /// Zustand des Modells. Bei Phasen-Abschluss und Return to Sport bleibt es
  /// der Zähler der letzten Woche („unverändert“).
  final int weekDone;

  /// Wochenziel dieser Woche geschafft (4 von 4).
  final bool weekGoalReached;

  /// Phase des Trainings (für „Phase N geschafft“).
  final int phase;

  /// „Als Nächstes“: die Einheit danach in Pfadreihenfolge; `null` nach
  /// Return to Sport.
  final UnitView? next;
}

/// Die Sicht auf den Pfad.
class PathViewModel {
  PathViewModel._({
    required this.units,
    required this.phases,
    required this.tabs,
    required this.startTabIndex,
    required this.goalState,
    required this.today,
    required this.next,
    required this.boss,
    required this.calendarWeek,
    required this.weekGoalWeek,
    required this.weekGoalDone,
    required this.lastReward,
  });

  /// Leerzustand (Phasenpfad ohne Phasen, Regel 10).
  static final PathViewModel empty = PathViewModel._(
    units: const <UnitView>[],
    phases: const <PhaseView>[],
    tabs: const <PathTab>[],
    startTabIndex: 0,
    goalState: GoalTabState.locked,
    today: null,
    next: null,
    boss: null,
    calendarWeek: 0,
    weekGoalWeek: 0,
    weekGoalDone: 0,
    lastReward: null,
  );

  /// Aus dem Beispielpfad (Demo-Modus).
  factory PathViewModel.fromProgress(PathProgress progress) {
    final List<UnitState> states = <UnitState>[
      for (final UnitStatus s in progress.statuses)
        switch (s) {
          UnitStatus.done => UnitState.done,
          UnitStatus.current => UnitState.today,
          UnitStatus.locked => UnitState.open,
        },
    ];
    return _build(
      units: progress.units,
      states: states,
      currentIndex: progress.currentIndex,
      calendarWeek: progress.week,
      fallbackPhase: null,
    );
  }

  /// Aus dem Phasenpfad des Physios.
  factory PathViewModel.fromPhasePath(PhasePath path) {
    if (path.isEmpty) return empty;
    final List<UnitState> states = <UnitState>[
      for (final PhaseUnitStatus s in path.statuses)
        switch (s) {
          PhaseUnitStatus.done => UnitState.done,
          PhaseUnitStatus.current => UnitState.today,
          PhaseUnitStatus.locked => UnitState.open,
          PhaseUnitStatus.skipped => UnitState.skipped,
        },
    ];
    return _build(
      units: path.units,
      states: states,
      currentIndex: path.currentIndex,
      calendarWeek: path.week,
      fallbackPhase: path.phasePosition,
    );
  }

  /// Alle Einheiten in Pfadreihenfolge.
  final List<UnitView> units;

  /// Phasen 1 bis n. Die Anzahl ergibt sich aus den Phasen-Abschlüssen: im
  /// Beispielpfad 3, im Phasenpfad die Zahl der Physio-Phasen.
  final List<PhaseView> phases;

  /// Reiter: Phase 1 bis n, dann „Ziel“ (n + 1 Einträge).
  final List<PathTab> tabs;

  /// Startreiter (0-basiert): aktuelle Phase; „Ziel“ (Index = Phasenzahl), wenn
  /// Return to Sport heute dran oder erledigt ist.
  final int startTabIndex;

  /// Zustand des Reiters „Ziel“: gesperrt, heute, geschafft.
  final GoalTabState goalState;

  /// Heutige Einheit; `null` im Endfall und im Leerzustand.
  final UnitView? today;

  /// „Als Nächstes“: die Einheit nach der heutigen in Pfadreihenfolge (im
  /// Phasenpfad am Ende einer Phase die erste der nächsten Phase); `null`
  /// ohne heutige oder folgende Einheit.
  final UnitView? next;

  /// Return to Sport; `null` im Leerzustand.
  final UnitView? boss;

  /// Kalenderwoche der Kopfzeile (Quelle: Beispielpfad bzw. Phasenpfad).
  final int calendarWeek;

  /// Woche, auf die sich das Wochenziel bezieht: Woche der heutigen Einheit,
  /// im Endfall die letzte Woche; 0, wenn der Pfad keine Wochen hat.
  final int weekGoalWeek;

  /// Wochenziel: erledigte Trainings (Trainingstage und Ziel-Training) der
  /// Woche [weekGoalWeek], 0 bis 4. Phasen-Abschluss und Return to Sport
  /// zählen nicht, auch wenn sie dieselbe Wochennummer tragen.
  final int weekGoalDone;

  /// Belohnung des zuletzt erledigten Trainings (die letzte erledigte Einheit
  /// vor der heutigen bzw. im Endfall die letzte); `null`, wenn noch nichts
  /// erledigt ist.
  final RewardView? lastReward;

  bool get isEmpty => units.isEmpty;

  /// Alle Phasen vollständig erledigt (B-38). Eine übersprungene Phase zählt
  /// nicht; gilt auch, wenn Return to Sport schon dran ist (die letzte Phase
  /// ist dann vollständig, frühere können ausgelassen sein). Grundlage für
  /// „Alle N Phasen geschafft“.
  bool get allPhasesDone =>
      phases.isNotEmpty && phases.every((PhaseView p) => p.countsAsDone);

  /// Zahl der vollständig erledigten Phasen („N von M Phasen geschafft“,
  /// E-V3-7, RF-N4); ausgelassene und teilweise erledigte zählen nicht.
  int get phasesDoneCount =>
      phases.where((PhaseView p) => p.countsAsDone).length;

  /// Gesamtzahl der Trainings des Wochenziels (immer 4).
  int get weekGoalTotal => kWeekGoalTotal;

  /// Wochenziel dieser Woche geschafft (4 von 4).
  bool get weekGoalReached => weekGoalDone >= kWeekGoalTotal;

  /// Alle Wochen über alle Phasen in Reihenfolge.
  Iterable<WeekView> get weeks => phases.expand((PhaseView p) => p.weeks);

  /// Einheit mit [id]; `null`, wenn unbekannt.
  UnitView? unitById(String id) {
    for (final UnitView u in units) {
      if (u.id == id) return u;
    }
    return null;
  }

  /// Hinweistext beim Tippen auf eine ausgelassene Einheit (E-V3-7, Abschnitt
  /// 5): Tag, Woche (Ziel-Training des Knotens) oder Phase (Abschluss;
  /// „teilweise“ bei teilweise erledigter Phase). `null`, wenn [u] nicht
  /// ausgelassen ist.
  String? skippedHintFor(UnitView u) {
    if (u.state != UnitState.skipped) return null;
    switch (u.kind) {
      case UnitKind.trainingDay:
        return S.hintSkippedDay;
      case UnitKind.weekGoal:
        return S.hintSkippedWeek;
      case UnitKind.phaseEnd:
        final bool partial = phases.any(
          (PhaseView p) =>
              p.number == u.unit.phase && p.outcome == PhaseOutcome.partial,
        );
        return partial ? S.hintPartialPhase : S.hintSkippedPhase;
      case UnitKind.boss:
        return null;
    }
  }

  /// Belohnung für das Training [id] (Brief 7.8); `null`, wenn unbekannt.
  RewardView? rewardFor(String id) {
    final UnitView? u = unitById(id);
    return u == null ? null : _reward(u);
  }

  RewardView _reward(UnitView u) {
    final RewardKind kind;
    switch (u.kind) {
      case UnitKind.trainingDay:
        kind = RewardKind.none;
      case UnitKind.weekGoal:
        kind = RewardKind.star;
      case UnitKind.phaseEnd:
      case UnitKind.boss:
        kind = RewardKind.trophy;
    }
    int weekDone = 0;
    for (final WeekView w in weeks) {
      if (w.week == u.week) weekDone = w.doneCount;
    }
    return RewardView(
      unit: u,
      kind: kind,
      weekDone: weekDone,
      weekGoalReached: weekDone >= kWeekGoalTotal,
      phase: u.unit.phase,
      next: u.index + 1 < units.length ? units[u.index + 1] : null,
    );
  }

  static PathViewModel _build({
    required List<PathUnit> units,
    required List<UnitState> states,
    required int? currentIndex,
    required int calendarWeek,
    required int? fallbackPhase,
  }) {
    final List<UnitView> views = <UnitView>[
      for (int i = 0; i < units.length; i++)
        UnitView(unit: units[i], state: states[i], index: i),
    ];
    if (views.isEmpty) return empty;

    // Gruppieren nach Phase und Woche.
    final Map<int, Map<int, List<UnitView>>> daysByPhaseWeek =
        <int, Map<int, List<UnitView>>>{};
    final Map<int, Map<int, UnitView>> goalByPhaseWeek =
        <int, Map<int, UnitView>>{};
    final Map<int, UnitView> endByPhase = <int, UnitView>{};
    UnitView? boss;
    for (final UnitView v in views) {
      switch (v.kind) {
        case UnitKind.trainingDay:
          daysByPhaseWeek
              .putIfAbsent(v.unit.phase, () => <int, List<UnitView>>{})
              .putIfAbsent(v.week, () => <UnitView>[])
              .add(v);
        case UnitKind.weekGoal:
          goalByPhaseWeek.putIfAbsent(
            v.unit.phase,
            () => <int, UnitView>{},
          )[v.week] = v;
        case UnitKind.phaseEnd:
          endByPhase[v.unit.phase] = v;
        case UnitKind.boss:
          boss = v;
      }
    }
    final List<int> phaseNumbers = endByPhase.keys.toList()..sort();
    final int phaseCount = phaseNumbers.length;

    final UnitView? current = currentIndex == null ? null : views[currentIndex];
    final GoalTabState goalState = boss == null
        ? GoalTabState.locked
        : switch (boss.state) {
            UnitState.done => GoalTabState.done,
            UnitState.today => GoalTabState.today,
            _ => GoalTabState.locked,
          };

    // Aktiver Reiter (0-basiert, phaseCount = „Ziel“). Die Phase der heutigen
    // Einheit bleibt aktiv, auch wenn RTS schon erledigt ist (Physio schaltet
    // zurück, Kalenderwoche fällt im Beispielpfad zurück): „ausgelassen“ gibt
    // es nur vor der aktiven Phase (E-V3-7). „Ziel“ ist aktiv, wenn RTS heute
    // ist oder nichts mehr offen ist und RTS erledigt ist.
    final int active;
    if (current != null) {
      active = current.kind == UnitKind.boss
          ? phaseCount
          : (current.unit.phase - 1).clamp(0, phaseCount - 1);
    } else if (goalState != GoalTabState.locked) {
      active = phaseCount;
    } else {
      active = ((fallbackPhase ?? 1) - 1).clamp(0, phaseCount - 1);
    }

    final List<PhaseView> phases = <PhaseView>[];
    int weeksBefore = 0;
    for (int i = 0; i < phaseNumbers.length; i++) {
      final int number = phaseNumbers[i];
      final Map<int, UnitView> goals =
          goalByPhaseWeek[number] ?? <int, UnitView>{};
      final List<int> weekNumbers = goals.keys.toList()..sort();
      final List<WeekView> weeks = <WeekView>[
        for (final int w in weekNumbers)
          WeekView(
            week: w,
            phase: number,
            days: List<UnitView>.unmodifiable(
              daysByPhaseWeek[number]?[w] ?? const <UnitView>[],
            ),
            goal: goals[w]!,
          ),
      ];
      final UnitView end = endByPhase[number]!;
      // Vor der aktiven Phase: nur bei vollständiger Erledigung „geschafft“,
      // sonst „ausgelassen“ bzw. „teilweise“ (Plan 8.3, B-38). Der Beispielpfad
      // (Demo) hat vor der aktuellen Einheit nur erledigte Einheiten und bleibt
      // damit unverändert (B-40).
      final PhaseView phase = PhaseView(
        number: number,
        firstWeek: weeksBefore + 1,
        weeks: List<WeekView>.unmodifiable(weeks),
        end: end,
        tabState: PathTabState.locked,
      );
      phases.add(
        phase.withTabState(
          i < active
              ? (phase.isComplete ? PathTabState.done : PathTabState.skipped)
              : i == active
              ? PathTabState.current
              : PathTabState.locked,
        ),
      );
      weeksBefore += weeks.length;
    }

    final List<PathTab> tabs = <PathTab>[
      for (final PhaseView p in phases)
        PathTab(phase: p.number, state: p.tabState, partial: p.partlyDone),
      PathTab(
        phase: null,
        state: switch (goalState) {
          GoalTabState.done => PathTabState.done,
          GoalTabState.today => PathTabState.current,
          GoalTabState.locked => PathTabState.locked,
        },
      ),
    ];

    // Wochenziel: Woche der heutigen Einheit; sonst letzte Woche (Endfall:
    // des ganzen Pfads, zwischen zwei Phasen: der aktiven Phase).
    final List<WeekView> allWeeks = <WeekView>[
      for (final PhaseView p in phases) ...p.weeks,
    ];
    int refWeek = 0;
    if (current != null) {
      refWeek = current.week;
    } else if (active >= phaseCount) {
      if (allWeeks.isNotEmpty) refWeek = allWeeks.last.week;
    } else if (phases[active].weeks.isNotEmpty) {
      refWeek = phases[active].weeks.last.week;
    }
    int weekGoalDone = 0;
    for (final WeekView w in allWeeks) {
      if (w.week == refWeek) weekGoalDone = w.doneCount;
    }

    final UnitView? next = current != null && current.index + 1 < views.length
        ? views[current.index + 1]
        : null;

    final PathViewModel base = PathViewModel._(
      units: List<UnitView>.unmodifiable(views),
      phases: List<PhaseView>.unmodifiable(phases),
      tabs: List<PathTab>.unmodifiable(tabs),
      startTabIndex: active,
      goalState: goalState,
      today: current,
      next: next,
      boss: boss,
      calendarWeek: calendarWeek,
      weekGoalWeek: refWeek,
      weekGoalDone: weekGoalDone,
      lastReward: null,
    );

    // Belohnung des letzten erledigten Trainings vor der heutigen Einheit.
    final int end = currentIndex ?? views.length;
    UnitView? last;
    for (int i = end - 1; i >= 0; i--) {
      if (views[i].state == UnitState.done) {
        last = views[i];
        break;
      }
    }
    if (last == null) return base;
    return PathViewModel._(
      units: base.units,
      phases: base.phases,
      tabs: base.tabs,
      startTabIndex: base.startTabIndex,
      goalState: base.goalState,
      today: base.today,
      next: base.next,
      boss: base.boss,
      calendarWeek: base.calendarWeek,
      weekGoalWeek: base.weekGoalWeek,
      weekGoalDone: base.weekGoalDone,
      lastReward: base._reward(last),
    );
  }
}
