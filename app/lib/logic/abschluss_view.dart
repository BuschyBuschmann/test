// Abschluss nach der Einheit (Plan F2-5, Brief v3 7.8 mit E-V3-2, Ergänzung 4
// Abschnitt 8): die Zahlen und die Belohnungsvariante als reine Sicht, ohne
// Flutter und ohne Texte (die Oberfläche beschriftet, F2-5c2). Beide Wege —
// Ende der geführten Session und „Fertig für heute“ — liefern dieselbe Sicht;
// beim Weg „Fertig für heute“ entfällt die Zeit (kein „0“, kein Platzhalter).
//
// Zählregel (E-V3-2, 8.3): Die Zahl „N von 4“ steigt erst mit dem Abschluss
// (das Modell zählt die erledigte Einheit) und nie über 4. Phasen-Abschluss und
// Return to Sport zählen nicht fürs Wochenziel und haben eine eigene
// Belohnung. Der Titel bleibt auch bei einem vorzeitigen Abschluss
// („1 von 3“) „Geschafft“: die Zahl steht ehrlich daneben.
import 'path_model.dart' show UnitKind;
import 'path_view_model.dart';
import 'session_machine.dart';

/// Belohnungskarte des Abschlusses (Brief 7.8, E-V3-2).
enum AbschlussReward {
  /// „Wochenziel · N von 4 Trainings“ mit „Als Nächstes: …“, ohne Stern.
  weekProgress,

  /// „Wochenziel geschafft“ (nach dem Ziel-Training bei 4 von 4), Stern,
  /// `SegmentBar` 4/4; folgt in dieser Woche ein Phasen-Abschluss, steht
  /// darunter „Als Nächstes: Phasen-Abschluss“.
  weekGoal,

  /// „Phase N geschafft“ mit Pokal.
  phaseDone,

  /// „Return to Sport geschafft“ mit Pokal.
  returnToSport,
}

class AbschlussView {
  const AbschlussView({
    required this.way,
    this.unitName,
    required this.week,
    required this.reward,
    required this.weekDone,
    this.weekTotal = kWeekGoalTotal,
    this.phase,
    this.nextName,
    required this.doneCount,
    required this.totalCount,
    this.minutes,
    required this.streakDays,
  });

  /// Sicht auf die abgeschlossene Session [s].
  ///
  /// [model] ist die Pfadsicht **nach** dem Abschluss (die erledigte Einheit
  /// zählt mit), [fallbackWeek] die Woche der Kopfzeile, falls die Einheit
  /// unbekannt ist ([SessionState.unitId] `null`), [streakDays] der Streak
  /// nach dem Abschluss.
  factory AbschlussView.fromSession(
    SessionState s, {
    required PathViewModel model,
    required int fallbackWeek,
    required int streakDays,
  }) {
    final String? id = s.unitId;
    final UnitView? unit = id == null ? null : model.unitById(id);
    final RewardView? r = id == null ? null : model.rewardFor(id);
    final AbschlussReward reward;
    int? phase;
    String? next;
    int weekDone = r?.weekDone ?? model.weekGoalDone;
    switch (unit?.kind) {
      case UnitKind.phaseEnd:
        reward = AbschlussReward.phaseDone;
        phase = r?.phase;
      case UnitKind.boss:
        reward = AbschlussReward.returnToSport;
      case UnitKind.weekGoal when r != null && r.weekGoalReached:
        reward = AbschlussReward.weekGoal;
        // Nur ein folgender Phasen-Abschluss gehört darunter.
        final UnitView? n = r.next;
        next = n != null && n.kind == UnitKind.phaseEnd ? n.name : null;
      case UnitKind.weekGoal:
      case UnitKind.trainingDay:
      case null:
        reward = AbschlussReward.weekProgress;
        next = r?.next?.name;
    }
    if (weekDone < 0) weekDone = 0;
    if (weekDone > kWeekGoalTotal) weekDone = kWeekGoalTotal;
    final bool guided = s.way == SessionWay.guided;
    return AbschlussView(
      way: s.way,
      unitName: unit?.name,
      week: unit?.week ?? fallbackWeek,
      reward: reward,
      weekDone: weekDone,
      phase: phase,
      nextName: next,
      doneCount: s.doneCount,
      totalCount: s.items.length,
      minutes: guided ? minutesFromMs(s.activeMs) : null,
      streakDays: streakDays,
    );
  }

  final SessionWay way;

  /// „Trainingstag N“, „Ziel-Training“, „Phasen-Abschluss“, „Return to
  /// Sport“; `null`, wenn die Einheit unbekannt ist.
  final String? unitName;

  /// „Woche M“ der Einheit.
  final int week;
  final AbschlussReward reward;

  /// Wochenziel: erledigte Trainings dieser Woche (0 bis 4) und das Ziel.
  final int weekDone;
  final int weekTotal;

  /// Nummer der Phase bei [AbschlussReward.phaseDone].
  final int? phase;

  /// Name der Einheit hinter „Als Nächstes“; `null`: keine Zeile.
  final String? nextName;

  /// „Übungen N von M“.
  final int doneCount;
  final int totalCount;

  /// Zeit in vollen Minuten (gerundet, mindestens 1); `null` beim Weg „Fertig
  /// für heute“: die Zelle entfällt.
  final int? minutes;
  final int streakDays;

  bool get showsTime => minutes != null;

  /// Vorzeitig: nicht alle Übungen erledigt (der Titel bleibt trotzdem
  /// „Geschafft“).
  bool get isPartial => doneCount < totalCount;

  bool get weekGoalReached => weekDone >= weekTotal;
}

/// Auf volle Minuten gerundet, mindestens 1 (Brief 8).
int minutesFromMs(int ms) {
  final int m = (ms / 60000).round();
  return m < 1 ? 1 : m;
}
