// Texte und Werte des Plan-Editors, die aus dem Entwurf entstehen: Werte-Zeile
// einer Position, Schätzung der Dauer (immer aus `estimateMinutes`, keine
// zweite Rechnung), Freischaltungs-Wahl und Wortlaut der Prüffehler. Alle
// Wörter stehen in `strings_physio_de.dart`.
import '../../l10n/strings_physio_de.dart';
import '../../logic/exercise_duration.dart';
import '../../logic/framework.dart' show Release;
import '../../logic/plan_draft.dart';
import '../../logic/plan_validation.dart';

/// Wahl der Freischaltung (Brief 9.3 Nr. 5): „Ab sofort“, „Ab Datum“, „Mit
/// Phase“.
enum ReleaseMode { now, date, phase }

/// Was die Oberfläche für [item] anzeigt. Ist die Position vorbereitet, aber
/// weder Datum noch Phase gesetzt, gilt die gemerkte Wahl [remembered], sonst
/// „Ab Datum“.
ReleaseMode releaseModeOf(DraftItem item, [ReleaseMode? remembered]) {
  if (item.release == Release.active) return ReleaseMode.now;
  if (item.releaseOn != null) return ReleaseMode.date;
  if (item.releaseWithPhaseId != null) return ReleaseMode.phase;
  return remembered == null || remembered == ReleaseMode.now
      ? ReleaseMode.date
      : remembered;
}

/// Geschätzte Minuten einer Position (Plan 8.4).
int planItemMinutes(DraftItem i) => estimateMinutes(
  sets: i.sets,
  reps: i.reps,
  durationSec: i.durationSec,
  pauseSec: i.pauseSec,
);

/// Die gesetzten Werte der Position als einzelne Teile (Brief 9.2: nur
/// gesetzte), am Ende „ca. N Min“.
List<String> planValueParts(DraftItem i) {
  final List<String> parts = <String>[];
  bool durationShown = false;
  if (i.sets != null && i.reps != null) {
    parts.add(SP.setsTimesReps(i.sets!, i.reps!));
  } else if (i.sets != null && i.durationSec != null) {
    parts.add(SP.setsTimesSeconds(i.sets!, i.durationSec!));
    durationShown = true;
  } else if (i.sets != null) {
    parts.add(SP.setsOnly(i.sets!));
  } else if (i.reps != null) {
    parts.add(SP.repsOnly(i.reps!));
  }
  if (i.durationSec != null && !durationShown) {
    parts.add(SP.secondsEach(i.durationSec!));
  }
  if (i.weightKg != null) parts.add(SP.weightKg(i.weightKg!));
  if (i.pauseSec != null) parts.add(SP.pauseSeconds(i.pauseSec!));
  parts.add(SP.approxMinutes(planItemMinutes(i)));
  return parts;
}

String planValuesLine(DraftItem i) => planValueParts(i).join(SP.valueSeparator);

/// Feldname einer Verletzung („Sätze“, „Titel“).
String issueFieldLabel(PlanIssue issue) => switch (issue.field) {
  'title' => SP.fieldTitle,
  'plannedWeeks' => SP.fieldWeeks,
  'sets' => SP.fieldSets,
  'reps' => SP.fieldReps,
  'durationSec' => SP.fieldDuration,
  'weightKg' => SP.fieldWeight,
  'pauseSec' => SP.fieldPause,
  'exerciseId' => SP.fieldExercise,
  'release' || 'releaseOn' || 'releaseWithPhaseId' => SP.fieldRelease,
  'easierVariantOf' => SP.fieldRole,
  'phaseId' => SP.fieldPhase,
  _ => '',
};

/// Fehlertext einer Verletzung („fehlt“, „Zahl größer als 0“). [mode] ist die
/// gemerkte Freischaltungs-Wahl der Position (damit „Datum fehlt“ bzw. „Phase
/// fehlt“ genau benannt wird).
String issueMessage(PlanIssue issue, {ReleaseMode? mode}) =>
    switch (issue.code) {
      PlanIssueCode.phaseTitleRequired => SP.issueMissing,
      PlanIssueCode.phaseWeeksOutOfRange => SP.issueWeeks,
      PlanIssueCode.numberNotPositive => SP.issueNumber,
      PlanIssueCode.weightOutOfRange => SP.issueWeight,
      PlanIssueCode.exerciseRequired => SP.issueMissing,
      PlanIssueCode.releaseActiveWithFields => SP.issueActiveWithFields,
      PlanIssueCode.releasePreparedNeedsExactlyOne => switch (mode) {
        ReleaseMode.date => SP.issueDateMissing,
        ReleaseMode.phase => SP.issuePhaseMissing,
        _ => SP.issueDateOrPhaseMissing,
      },
      PlanIssueCode.releasePhaseUnknown => SP.issuePhaseMissing,
      PlanIssueCode.easierVariantInvalid => SP.issueBaseMissing,
      PlanIssueCode.easierVariantTargetIsVariant => SP.issueBaseIsVariant,
      PlanIssueCode.itemPhaseUnknown => SP.issuePhaseMissing,
      PlanIssueCode.duplicateId => SP.issueDuplicate,
      PlanIssueCode.currentPhaseRequired => SP.needCurrentPhase,
    };
