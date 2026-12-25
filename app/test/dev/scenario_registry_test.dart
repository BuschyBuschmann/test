// Gegenprüfung der Aufteilung von `lib/dev/scenarios.dart` (V3-2, Plan 2.3):
// Die Szenarien liegen in Bereichsdateien und werden in der bisherigen
// Reihenfolge registriert. Die Kennungen vor der Aufteilung stehen in
// `test/fixtures/scenario_ids_pre_v3_2.txt` (aus dem Stand von Commit
// `8539442` gezogen).
//
// Ab V3-3 dürfen Pakete Szenarien ihres Bereichs hinzufügen, ändern oder
// entfernen: **entfernte** Kennungen trägt das Paket in [kRemovedScenarioIds]
// ein (mit Begründung); hinzugefügte brauchen keinen Eintrag. Die Datei wird
// bei V3-6 ∥ V3-7 nur von dem Paket geschrieben, das Kennungen entfernt.
import 'dart:io';

import 'package:curaone/dev/scenarios.dart';
import 'package:curaone/dev/scenarios_akte_plan.dart';
import 'package:curaone/dev/scenarios_checkup.dart';
import 'package:curaone/dev/scenarios_app.dart';
import 'package:curaone/dev/scenarios_code_start.dart';
import 'package:curaone/dev/scenarios_components.dart';
import 'package:curaone/dev/scenarios_exercise_images.dart';
import 'package:curaone/dev/scenarios_iceberg.dart';
import 'package:curaone/dev/scenarios_path.dart';
import 'package:curaone/dev/scenarios_path_plan.dart';
import 'package:curaone/dev/scenarios_session.dart';
import 'package:curaone/dev/scenarios_today.dart';
import 'package:curaone/dev/scenarios_today_plan.dart';
import 'package:flutter_test/flutter_test.dart';

/// Kennungen des Standes vor V3-2, die ein späteres Paket bewusst entfernt hat.
const Set<String> kRemovedScenarioIds = <String>{
  // V3-5: Chips Freeze und Streak erklären sich nicht mehr (Brief 7.4), und
  // die Manny-Knopf-Gruppe entfällt (Brief 5.1): Szenarien dazu sinnlos.
  'path-stat-hint-freeze',
  'path-stat-hint-streak',
  'path-cluster-bubble',
  'path-cluster-hint',
  'path-scrolled-bottom',
  // V3-8: Die Leiste trägt keinen Manny-Knopf mehr; der Baustein „Leiste über
  // Wahlkarten“ heißt `cmp-nav`.
  'cmp-nav-manny',
  // V3-8: Das Sheet „Deine Daten“ öffnet über Profil, nicht mehr über dem Pfad;
  // `data-sheet` deckt den Fall (Szenario unter dem Scrim wäre ein Duplikat).
  'path-sheet-open',
};

List<String> _ids(List<Scenario> list) =>
    list.map((Scenario s) => s.id).toList();

void main() {
  final List<String> before = File('test/fixtures/scenario_ids_pre_v3_2.txt')
      .readAsLinesSync()
      .where((String l) => l.isNotEmpty)
      .toList();
  final List<String> now = _ids(kScenarios);

  test('Stand vor V3-2 hat 99 Kennungen', () {
    expect(before, hasLength(99));
    expect(before.toSet(), hasLength(99));
  });

  test('jede Kennung des Standes vor V3-2 ist weiter registriert', () {
    final Set<String> missing = before
        .where((String id) => !kRemovedScenarioIds.contains(id))
        .toSet()
        .difference(now.toSet());
    expect(missing, isEmpty);
  });

  test('Reihenfolge der bisherigen Kennungen bleibt', () {
    final List<String> kept = now.where(before.contains).toList();
    final List<String> expected = before
        .where((String id) => !kRemovedScenarioIds.contains(id))
        .toList();
    expect(kept, expected);
  });

  test('jede Bereichsliste steht genau einmal in der Registry', () {
    final List<List<Scenario>> areas = <List<Scenario>>[
      kComponentScenarios,
      kOnboardingScenarios,
      kCodeStartScenarios,
      kPathScenarios,
      kTodayScenarios,
      kShellScenarios,
      kIcebergScenarios,
      kPathPlanScenarios,
      kTodayPlanScenarios,
      kRecordScenarios,
      kSessionScenarios,
      kAbschlussScenarios,
      kCheckupScenarios,
      kExerciseImageScenarios,
    ];
    final List<String> concatenated = <String>[
      for (final List<Scenario> a in areas) ..._ids(a),
    ];
    expect(now, concatenated);
    expect(now.toSet(), hasLength(now.length));
  });

  test('Eisberg-Liste ist angelegt (V3-6 füllt sie)', () {
    expect(kIcebergScenarios, isA<List<Scenario>>());
  });
}
