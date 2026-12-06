// Quellen-Ableitung des Pfads für Heute, Pfad und Profil (Plan 2.4.3 F2-3b,
// 8.3, B-40) und der Schreibweg „Einheit erledigt“. Reine Dart-Logik.
//
// Heute, Pfad und Profilkopf leiten ihre Sicht bisher je für sich aus dem
// Beispielpfad ab. Mit dem Backend kommt der Pfad aus den Phasen des Physios.
// Diese Datei ist die eine Stelle, die beide Quellen auf dieselbe Sicht
// abbildet: ohne Framework der Beispielpfad (Demo, unverändert, B-40), mit
// Framework der Phasenpfad (Plan 8.3).
import 'clock.dart';
import 'framework.dart';
import 'path_from_phases.dart';
import 'path_generator.dart';
import 'path_view_model.dart';

/// Abgeleiteter Pfad mit den Werten, die Heute und Profil zusätzlich zur Sicht
/// brauchen.
class DerivedPath {
  const DerivedPath({
    required this.model,
    required this.week,
    required this.phase,
    required this.phaseTitle,
    required this.unitToComplete,
    required this.fromPlan,
  });

  /// Sicht auf den Pfad (Eisberg, Heute, Karten).
  final PathViewModel model;

  /// Kopfzeile „Woche N“; 0 ohne Pfad.
  final int week;

  /// Kopfzeile „Phase P“ (Position der aktuellen Phase, 1-basiert); 0 ohne
  /// Pfad.
  final int phase;

  /// Titel der aktuellen Phase aus dem Plan; `null` im Beispielpfad und ohne
  /// Pfad.
  final String? phaseTitle;

  /// ID der Einheit, die ein Training erledigt (die aktuelle, T-5, 8.3);
  /// `null` im Endfall und ohne Pfad. Eine ausgelassene Einheit ist nie
  /// aktuell (Regel 6) und damit nie erledigbar.
  final String? unitToComplete;

  /// `true`: aus den Phasen des Physios; `false`: Beispielpfad (Demo).
  final bool fromPlan;

  bool get isEmpty => model.isEmpty;
}

/// Leitet den Pfad ab.
///
/// - [framework] `null`: Beispielpfad (Demo-Modus) aus [injuryDate].
/// - [framework] vorhanden: Phasenpfad aus `framework.plan`. Ohne Plan oder
///   ohne Phasen ist der Pfad leer (Regel 10, Leerzustand). Das Bezugsdatum
///   der Kopfzeile ist `injury.referenceDate`; fehlt die Verletzung, gilt
///   [today] (Woche 1; Annahme).
DerivedPath derivePath({
  required Framework? framework,
  required LocalDay? injuryDate,
  required Iterable<String> completedUnitIds,
  required LocalDay today,
}) {
  if (framework == null) {
    final PathProgress progress = computePathProgress(
      injuryDate: injuryDate,
      today: today,
      completedUnitIds: completedUnitIds,
    );
    return DerivedPath(
      model: PathViewModel.fromProgress(progress),
      week: progress.week,
      phase: progress.phase,
      phaseTitle: null,
      unitToComplete: progress.current?.id,
      fromPlan: false,
    );
  }
  final Plan? plan = framework.plan;
  if (plan == null || plan.phases.isEmpty) {
    return DerivedPath(
      model: PathViewModel.empty,
      week: 0,
      phase: 0,
      phaseTitle: null,
      unitToComplete: null,
      fromPlan: true,
    );
  }
  final PhasePath path = buildPathFromPhases(
    phases: plan.phases,
    currentPhaseId: plan.currentPhaseId,
    completedUnitIds: completedUnitIds,
    referenceDate: framework.injury?.referenceDate ?? today,
    today: today,
  );
  return DerivedPath(
    model: PathViewModel.fromPhasePath(path),
    week: path.week,
    phase: path.phasePosition,
    phaseTitle: path.phaseTitle,
    unitToComplete: path.unitToComplete,
    fromPlan: true,
  );
}

/// Erledigte Einheiten nach dem Training des Tages (Plan 8.3): hängt
/// [unitToComplete] an, falls vorhanden und noch nicht erledigt. Gilt für jede
/// Art gleich: Trainingstag, Ziel-Training, Phasen-Abschluss (`phaseEnd`) und
/// Return to Sport (`boss`); der Abschluss erledigt die Einheit der Art
/// `phaseEnd`, nicht eine Woche. Die Server-Seite (Session und Ergebnisse) läuft
/// unabhängig von der Art über `RecordRepository.markDone` und die
/// Warteschlange. Pro lokalem Tag erledigt der Aufrufer höchstens eine Einheit.
List<String> withUnitCompleted(
  Iterable<String> completedUnitIds,
  String? unitToComplete,
) {
  final List<String> list = List<String>.of(completedUnitIds);
  if (unitToComplete == null || list.contains(unitToComplete)) return list;
  return <String>[...list, unitToComplete];
}

/// Nimmt [unitId] zurück (alle Häkchen des Tages entfernt, B-23); unbekannte
/// IDs lassen die Liste unverändert.
List<String> withUnitReopened(
  Iterable<String> completedUnitIds,
  String unitId,
) => <String>[
  for (final String id in completedUnitIds)
    if (id != unitId) id,
];
