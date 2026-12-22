// Kachel „Phase und nächstes Ziel“ und Phasenliste des Details (F2-8, Brief 7,
// 3 und 4.5): aktuelle Phase, Woche, „geplant bis Woche N“, nächstes Ziel =
// Titel der nächsten Phase nach Position. Letzte Phase, keine aktuelle Phase
// und leerer Plan sind eigene Zustände (O-42). Keine Texte, die Uhr kommt nur
// als Parameter. Reine Dart-Logik.
import 'clock.dart';
import 'framework.dart' show Phase;

/// Kalenderwoche seit [reference] (`Tage ~/ 7 + 1`, Woche 1 ab dem
/// Bezugsdatum); `null` bei fehlendem Bezugsdatum oder wenn [today] davor liegt.
/// Die eine Rechnung für Wochenanzeigen (Pfad, Kachel, Kopf-Karte).
int? weekNumberSince(LocalDay? reference, LocalDay today) {
  if (reference == null) return null;
  final int days = reference.daysUntil(today);
  return days < 0 ? null : days ~/ 7 + 1;
}

enum PhaseSummaryKind {
  /// Der Plan hat keine Phase.
  emptyPlan,

  /// Phasen vorhanden, aber keine als aktuell gesetzt (oder unbekannte ID).
  noCurrentPhase,

  /// Aktuelle Phase vorhanden; bei [PhaseSummary.isLastPhase] ohne Nachfolger.
  current,
}

/// Eine Zeile der Phasenliste (Detail Kachel 6).
class PhaseRow {
  const PhaseRow({
    required this.phase,
    required this.number,
    required this.isCurrent,
    this.itemCount,
  });

  final Phase phase;

  /// Nummer ab 1 in der Reihenfolge der Position.
  final int number;
  final bool isCurrent;

  /// Zahl der Übungen der Phase, wenn bekannt.
  final int? itemCount;
}

class PhaseSummary {
  const PhaseSummary({
    required this.kind,
    this.rows = const <PhaseRow>[],
    this.current,
    this.next,
    this.week,
    this.plannedUntilWeek,
  });

  final PhaseSummaryKind kind;

  /// Alle Phasen nach Position.
  final List<PhaseRow> rows;
  final PhaseRow? current;

  /// Nächste Phase nach Position; `null` bei der letzten Phase.
  final Phase? next;

  /// Kalenderwoche seit Bezugsdatum, `null` ohne Bezugsdatum oder davor.
  final int? week;

  /// Summe der geplanten Wochen bis einschließlich der aktuellen Phase.
  final int? plannedUntilWeek;

  int get phaseCount => rows.length;
  bool get hasCurrent => kind == PhaseSummaryKind.current;
  bool get isLastPhase => hasCurrent && next == null;

  /// Titel des nächsten Ziels; `null` bei letzter Phase und ohne aktuelle.
  String? get nextGoalTitle => next?.title;

  /// Die Woche liegt über der geplanten Dauer (nur Information, keine Warnung).
  bool get isBeyondPlan =>
      week != null && plannedUntilWeek != null && week! > plannedUntilWeek!;
}

/// Fasst die Phasen eines Plans zusammen. [itemCounts] (Phase-ID → Übungen)
/// ist optional. Phasen mit gleicher Position behalten die Eingabereihenfolge.
PhaseSummary summarizePhases({
  required Iterable<Phase> phases,
  required String? currentPhaseId,
  required LocalDay? referenceDate,
  required LocalDay today,
  Map<String, int> itemCounts = const <String, int>{},
}) {
  final List<Phase> sorted = List<Phase>.of(phases);
  // Dart-`sort` ist nicht stabil: Index als zweiter Schlüssel.
  final Map<Phase, int> order = <Phase, int>{
    for (int i = 0; i < sorted.length; i++) sorted[i]: i,
  };
  sorted.sort((Phase a, Phase b) {
    final int c = a.position.compareTo(b.position);
    return c != 0 ? c : order[a]!.compareTo(order[b]!);
  });
  if (sorted.isEmpty) {
    return const PhaseSummary(kind: PhaseSummaryKind.emptyPlan);
  }
  final int currentIndex = sorted.indexWhere(
    (Phase p) => p.id == currentPhaseId,
  );
  final List<PhaseRow> rows = <PhaseRow>[
    for (int i = 0; i < sorted.length; i++)
      PhaseRow(
        phase: sorted[i],
        number: i + 1,
        isCurrent: i == currentIndex,
        itemCount: itemCounts[sorted[i].id],
      ),
  ];
  if (currentIndex < 0) {
    return PhaseSummary(kind: PhaseSummaryKind.noCurrentPhase, rows: rows);
  }
  int planned = 0;
  for (int i = 0; i <= currentIndex; i++) {
    planned += sorted[i].plannedWeeks;
  }
  return PhaseSummary(
    kind: PhaseSummaryKind.current,
    rows: rows,
    current: rows[currentIndex],
    next: currentIndex + 1 < sorted.length ? sorted[currentIndex + 1] : null,
    week: weekNumberSince(referenceDate, today),
    plannedUntilWeek: planned,
  );
}
