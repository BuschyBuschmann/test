// Texte der Übungsliste und des Baukastens, die aus Werten entstehen: Umfang
// („3 × 12 Wdh.“), Meta-Zeile („3 × 12 Wdh. · Stuhl · Zuhause“) und der
// gesprochene Satz einer Zeile. Alle Wörter stehen in `strings_physio_de.dart`.
import '../../l10n/strings_physio_de.dart';
import '../../logic/exercise_list.dart';

/// Die gesetzten Vorgaben als einzelne Teile (nur gesetzte).
List<String> exerciseScopeParts({
  int? sets,
  int? reps,
  int? durationSec,
  double? weightKg,
  int? pauseSec,
}) {
  final List<String> parts = <String>[];
  bool durationShown = false;
  if (sets != null && reps != null) {
    parts.add(SP.setsTimesReps(sets, reps));
  } else if (sets != null && durationSec != null) {
    parts.add(SP.setsTimesSeconds(sets, durationSec));
    durationShown = true;
  } else if (sets != null) {
    parts.add(SP.setsOnly(sets));
  } else if (reps != null) {
    parts.add(SP.repsOnly(reps));
  }
  if (durationSec != null && !durationShown) {
    parts.add(SP.secondsEach(durationSec));
  }
  if (weightKg != null) parts.add(SP.weightKg(weightKg));
  if (pauseSec != null) parts.add(SP.pauseSeconds(pauseSec));
  return parts;
}

String exerciseScope(ExerciseRecord e) => exerciseScopeParts(
  sets: e.sets,
  reps: e.reps,
  durationSec: e.durationSec,
  weightKg: e.weightKg,
  pauseSec: e.pauseSec,
).join(SP.valueSeparator);

String exercisePlaces(ExerciseRecord e) =>
    e.locations.map(SP.locationLabel).join(SP.listJoin);

String exerciseMaterials(ExerciseRecord e) => e.materials.join(SP.listJoin);

/// Zweite Zeile der Handy-Zeile; ohne Angaben „Keine Vorgaben“.
String exerciseMeta(ExerciseRecord e) {
  final List<String> parts = <String>[
    if (exerciseScope(e).isNotEmpty) exerciseScope(e),
    if (e.materials.isNotEmpty) exerciseMaterials(e),
    if (e.locations.isNotEmpty) exercisePlaces(e),
  ];
  return parts.isEmpty ? SP.exNoDefaults : parts.join(SP.valueSeparator);
}

String exerciseRowLabel(ExerciseRecord e) => SP.exRowSemantics(
  name: e.name,
  scope: e.hasNoDefaults
      ? null
      : SP.exScopeSpoken(
          sets: e.sets,
          reps: e.reps,
          durationSec: e.durationSec,
          weightKg: e.weightKg,
          pauseSec: e.pauseSec,
        ),
  materials: e.materials,
  places: e.locations,
  example: e.isExample,
  withImage: e.hasImage,
);
