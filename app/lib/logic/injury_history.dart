// Historie der Verletzungen (F2-8, PB-G, Brief 7, 5): je Verletzung Zeitraum,
// Dauer in Tagen, Trainingstreue, Phasenstand und Zahl der Notizen. Quelle ist
// `v_injury_history` (Plan 1.6). Beginn- und Abschlusstag zählen mit;
// Trainingstreue = Trainingstage / Kalendertage, ganze Prozent, bei der
// laufenden Verletzung bis heute, nie über 100 %. Keine Texte, Uhr nur als
// Parameter. Reine Dart-Logik.
import 'clock.dart';
import 'framework.dart' show Phase;
import 'json_support.dart';
import 'phase_summary.dart';

/// Eine Zeile von `v_injury_history`. [phases] kann leer sein („kein Plan“).
class InjuryRecord {
  const InjuryRecord({
    required this.injuryId,
    required this.label,
    required this.startedOn,
    this.closedOn,
    this.referenceDate,
    this.planId,
    this.currentPhaseId,
    this.phases = const <Phase>[],
    this.itemCounts = const <String, int>{},
    this.trainingDays = 0,
    this.noteCount = 0,
  });

  factory InjuryRecord.fromViewRow(Json j) => InjuryRecord(
    injuryId: reqString(j, 'injury_id'),
    label: optString(j, 'label', ''),
    startedOn: reqDay(j, 'started_on'),
    closedOn: optDay(j, 'closed_on'),
    referenceDate: optDay(j, 'reference_date'),
    planId: optStringOrNull(j, 'plan_id'),
    currentPhaseId: optStringOrNull(j, 'current_phase_id'),
    phases: <Phase>[
      for (final Json p in optJsonList(j, 'phases'))
        Phase(
          id: reqString(p, 'id'),
          position: reqInt(p, 'position'),
          title: reqString(p, 'title'),
          plannedWeeks: inRange(
            reqInt(p, 'planned_weeks'),
            1,
            52,
            'planned_weeks',
          ),
        ),
    ],
    itemCounts: <String, int>{
      for (final Json p in optJsonList(j, 'phases'))
        reqString(p, 'id'): optInt(p, 'item_count', 0),
    },
    trainingDays: optInt(j, 'training_days', 0),
    noteCount: optInt(j, 'note_count', 0),
  );

  final String injuryId;
  final String label;
  final LocalDay startedOn;
  final LocalDay? closedOn;

  /// Datum der Verletzung oder OP (Woche 1).
  final LocalDay? referenceDate;
  final String? planId;
  final String? currentPhaseId;
  final List<Phase> phases;

  /// Zahl der Übungen je Phase (Phase-ID → Zahl).
  final Map<String, int> itemCounts;
  final int trainingDays;
  final int noteCount;

  bool get isActive => closedOn == null;

  /// Phase, Woche und nächstes Ziel dieser Verletzung (Kachel 6, Detail).
  PhaseSummary phaseSummary(LocalDay today) => summarizePhases(
    phases: phases,
    currentPhaseId: currentPhaseId,
    referenceDate: referenceDate,
    today: today,
    itemCounts: itemCounts,
  );

  @override
  String toString() => 'InjuryRecord($injuryId)';
}

/// Berechnete Anzeigewerte einer Verletzung der Historie.
class InjurySummary {
  const InjurySummary({
    required this.record,
    required this.endDay,
    required this.durationDays,
    required this.trainingDays,
    required this.trainingPercent,
    required this.phaseNumber,
    required this.phaseCount,
    required this.spansYears,
  });

  final InjuryRecord record;

  /// Abschlusstag, bei der laufenden Verletzung heute.
  final LocalDay endDay;

  /// Kalendertage von Beginn bis [endDay], beide mitgezählt, mindestens 1.
  final int durationDays;

  /// Trainingstage, höchstens [durationDays].
  final int trainingDays;

  /// Ganze Prozent 0 bis 100 (kaufmännisch gerundet).
  final int trainingPercent;

  /// Nummer der aktuellen Phase ab 1; `null` ohne aktuelle Phase oder Plan.
  final int? phaseNumber;

  /// Zahl der Phasen; 0 = „kein Plan“.
  final int phaseCount;

  /// Beginn und Ende liegen in verschiedenen Jahren (beide Daten mit Jahr).
  final bool spansYears;

  bool get isActive => record.isActive;

  /// Es gibt keine Trainings (Anzeige „keine Trainings“).
  bool get hasNoTraining => record.trainingDays <= 0;
}

/// Ganze Prozent von [part] an [whole], kaufmännisch gerundet, 0 bis 100.
int percentOf(int part, int whole) {
  if (whole <= 0 || part <= 0) return 0;
  if (part >= whole) return 100;
  return (part * 200 + whole) ~/ (whole * 2);
}

InjurySummary summarizeInjury(InjuryRecord r, LocalDay today) {
  final LocalDay end = r.closedOn ?? today;
  final int raw = r.startedOn.daysUntil(end) + 1;
  final int duration = raw < 1 ? 1 : raw;
  final int training = r.trainingDays < 0
      ? 0
      : (r.trainingDays > duration ? duration : r.trainingDays);
  final PhaseSummary phases = summarizePhases(
    phases: r.phases,
    currentPhaseId: r.currentPhaseId,
    referenceDate: r.referenceDate,
    today: today,
    itemCounts: r.itemCounts,
  );
  return InjurySummary(
    record: r,
    endDay: end,
    durationDays: duration,
    trainingDays: training,
    trainingPercent: percentOf(training, duration),
    phaseNumber: phases.current?.number,
    phaseCount: phases.phaseCount,
    spansYears: r.startedOn.year != end.year,
  );
}

/// Sortierung der Historie: laufende Verletzung zuerst, dann neueste zuerst
/// (nach Beginn, bei Gleichstand nach Abschluss, dann nach ID).
List<InjuryRecord> sortInjuries(Iterable<InjuryRecord> records) {
  final List<InjuryRecord> out = List<InjuryRecord>.of(records)
    ..sort((InjuryRecord a, InjuryRecord b) {
      if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
      int c = b.startedOn.compareTo(a.startedOn);
      if (c != 0) return c;
      if (a.closedOn != null && b.closedOn != null) {
        c = b.closedOn!.compareTo(a.closedOn!);
        if (c != 0) return c;
      }
      return a.injuryId.compareTo(b.injuryId);
    });
  return List<InjuryRecord>.unmodifiable(out);
}

/// Alle Verletzungen sortiert und berechnet.
List<InjurySummary> summarizeHistory(
  Iterable<InjuryRecord> records,
  LocalDay today,
) => List<InjurySummary>.unmodifiable(<InjurySummary>[
  for (final InjuryRecord r in sortInjuries(records)) summarizeInjury(r, today),
]);
