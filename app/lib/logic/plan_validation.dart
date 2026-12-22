// Prüfung eines Plan-Entwurfs vor dem Speichern (Plan F2-7, P-3 AK 2). Spiegel
// der Serverprüfung in `save_plan` (Migration 05) und der Tabellen-CHECKs
// (Migration 02), feldgenau und ohne Text: [PlanIssueCode] ist der Schlüssel
// für `strings_physio_de.dart`. Der Server prüft zusätzlich und bleibt
// maßgeblich; die App ist nur strenger beim Leerraum (Unicode, Plan F2-6).
// Reine Dart-Logik.
import 'framework.dart' show Release;
import 'plan_draft.dart';
import 'text_trim.dart';

/// Größtwert von `weight_kg` (`numeric(6,2)`).
const double kMaxWeightKg = 9999.99;

/// Größtwert der ganzzahligen Spalten (`integer`).
const int kMaxPlanInt = 2147483647;

const int kMinPhaseWeeks = 1;
const int kMaxPhaseWeeks = 52;

enum PlanIssueCode {
  /// Phase: Titel leer (auch nur Unicode-Leerraum).
  phaseTitleRequired('invalid_payload'),

  /// Phase: Wochen außerhalb 1 bis 52.
  phaseWeeksOutOfRange('invalid_payload'),

  /// Position: Zahl nicht null und nicht > 0 (oder zu groß).
  numberNotPositive('invalid_payload'),

  /// Position: Gewicht nicht null und nicht in (0; 9999,99].
  weightOutOfRange('invalid_payload'),

  /// Position ohne Übung.
  exerciseRequired('invalid_payload'),

  /// Freischaltung `active` mit Datum oder Phase.
  releaseActiveWithFields('invalid_release'),

  /// Freischaltung `prepared` ohne oder mit beiden Angaben.
  releasePreparedNeedsExactlyOne('invalid_release'),

  /// Freischaltung nach Phase: Phase gehört nicht zu diesem Plan.
  releasePhaseUnknown('foreign_id'),

  /// Leichtere Variante: Ziel fehlt, ist die Position selbst oder liegt in
  /// einer anderen Phase.
  easierVariantInvalid('invalid_easier_variant'),

  /// Leichtere Variante: Ziel ist selbst eine Variante (Kette oder Zyklus).
  easierVariantTargetIsVariant('invalid_easier_variant'),

  /// Position in einer Phase, die es im Plan nicht gibt.
  itemPhaseUnknown('foreign_id'),

  /// Doppelte Phasen- oder Positions-ID.
  duplicateId('invalid_payload'),

  /// Es gibt Phasen, aber keine gültige aktuelle Phase.
  currentPhaseRequired('current_phase_required');

  const PlanIssueCode(this.serverCode);

  /// Fehlermeldung, mit der `save_plan` diese Verletzung ablehnen würde.
  final String serverCode;
}

enum PlanIssueScope { plan, phase, item }

/// Eine Verletzung, einer Phase oder Position und einem Feld zugeordnet.
class PlanIssue {
  const PlanIssue(this.code, this.scope, {this.id, this.field});

  final PlanIssueCode code;
  final PlanIssueScope scope;

  /// ID der Phase bzw. Position (`null` bei Plan-Verletzungen).
  final String? id;

  /// Feld im Entwurf (`title`, `plannedWeeks`, `sets`, `reps`, `durationSec`,
  /// `weightKg`, `pauseSec`, `exerciseId`, `release`, `releaseOn`,
  /// `releaseWithPhaseId`, `easierVariantOf`, `currentPhaseId`).
  final String? field;

  @override
  bool operator ==(Object other) =>
      other is PlanIssue &&
      other.code == code &&
      other.scope == scope &&
      other.id == id &&
      other.field == field;

  @override
  int get hashCode => Object.hash(code, scope, id, field);

  @override
  String toString() => 'PlanIssue($code, $scope, id: $id, field: $field)';
}

class PlanValidation {
  const PlanValidation(this.issues);

  final List<PlanIssue> issues;

  bool get isValid => issues.isEmpty;

  List<PlanIssue> forId(String id) => <PlanIssue>[
    for (final PlanIssue i in issues)
      if (i.id == id) i,
  ];

  List<PlanIssue> forField(String id, String field) => <PlanIssue>[
    for (final PlanIssue i in issues)
      if (i.id == id && i.field == field) i,
  ];

  bool has(PlanIssueCode code) => issues.any((PlanIssue i) => i.code == code);
}

bool _positiveIntOrNull(int? v) => v == null || (v > 0 && v <= kMaxPlanInt);

PlanValidation validatePlanDraft(PlanDraft draft) {
  final List<PlanIssue> out = <PlanIssue>[];

  // Phasen
  final Set<String> phaseIds = <String>{};
  final Set<String> seenPhaseIds = <String>{};
  for (final DraftPhase p in draft.phases) {
    if (!seenPhaseIds.add(p.id)) {
      out.add(
        PlanIssue(PlanIssueCode.duplicateId, PlanIssueScope.phase, id: p.id),
      );
    }
    phaseIds.add(p.id);
    if (isBlankText(p.title)) {
      out.add(
        PlanIssue(
          PlanIssueCode.phaseTitleRequired,
          PlanIssueScope.phase,
          id: p.id,
          field: 'title',
        ),
      );
    }
    if (p.plannedWeeks < kMinPhaseWeeks || p.plannedWeeks > kMaxPhaseWeeks) {
      out.add(
        PlanIssue(
          PlanIssueCode.phaseWeeksOutOfRange,
          PlanIssueScope.phase,
          id: p.id,
          field: 'plannedWeeks',
        ),
      );
    }
  }

  // Positionen
  final Map<String, DraftItem> byId = <String, DraftItem>{};
  final Set<String> seenItemIds = <String>{};
  for (final DraftItem i in draft.items) {
    if (!seenItemIds.add(i.id)) {
      out.add(
        PlanIssue(PlanIssueCode.duplicateId, PlanIssueScope.item, id: i.id),
      );
    }
    byId[i.id] = i;
  }
  for (final DraftItem i in draft.items) {
    void add(PlanIssueCode code, String field) =>
        out.add(PlanIssue(code, PlanIssueScope.item, id: i.id, field: field));

    if (isBlankText(i.exerciseId)) {
      add(PlanIssueCode.exerciseRequired, 'exerciseId');
    }
    if (!phaseIds.contains(i.phaseId)) {
      add(PlanIssueCode.itemPhaseUnknown, 'phaseId');
    }
    if (!_positiveIntOrNull(i.sets)) {
      add(PlanIssueCode.numberNotPositive, 'sets');
    }
    if (!_positiveIntOrNull(i.reps)) {
      add(PlanIssueCode.numberNotPositive, 'reps');
    }
    if (!_positiveIntOrNull(i.durationSec)) {
      add(PlanIssueCode.numberNotPositive, 'durationSec');
    }
    if (!_positiveIntOrNull(i.pauseSec)) {
      add(PlanIssueCode.numberNotPositive, 'pauseSec');
    }
    final double? w = i.weightKg;
    if (w != null && !(w > 0 && w <= kMaxWeightKg)) {
      add(PlanIssueCode.weightOutOfRange, 'weightKg');
    }

    // Freischaltung (6.7): active ohne Felder, prepared mit genau einem
    final int given =
        (i.releaseOn != null ? 1 : 0) + (i.releaseWithPhaseId != null ? 1 : 0);
    if (i.release == Release.active) {
      if (given != 0) add(PlanIssueCode.releaseActiveWithFields, 'release');
    } else if (given != 1) {
      add(PlanIssueCode.releasePreparedNeedsExactlyOne, 'release');
    }
    final String? rwp = i.releaseWithPhaseId;
    if (rwp != null && !phaseIds.contains(rwp)) {
      add(PlanIssueCode.releasePhaseUnknown, 'releaseWithPhaseId');
    }

    // leichtere Variante (E-30)
    final String? base = i.easierVariantOf;
    if (base != null) {
      final DraftItem? target = byId[base];
      if (target == null || base == i.id || target.phaseId != i.phaseId) {
        add(PlanIssueCode.easierVariantInvalid, 'easierVariantOf');
      } else if (target.easierVariantOf != null) {
        add(PlanIssueCode.easierVariantTargetIsVariant, 'easierVariantOf');
      }
    }
  }

  // aktuelle Phase: Pflicht, sobald Phasen existieren
  if (draft.phases.isNotEmpty) {
    final String? cur = draft.currentPhaseId;
    if (cur == null || !phaseIds.contains(cur)) {
      out.add(
        const PlanIssue(
          PlanIssueCode.currentPhaseRequired,
          PlanIssueScope.plan,
          field: 'currentPhaseId',
        ),
      );
    }
  }
  return PlanValidation(List<PlanIssue>.unmodifiable(out));
}
