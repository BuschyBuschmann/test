// Eisberg-Szenarien (V3-6; Brief 7.6, E-V3-1 bis E-V3-4; Plan 5.2 „Pfad B“).
//
// - **App-Szenarien** (echte App, Beispielpfad mit 3 Phasen zu je 4 Wochen):
//   Der Eisberg ist die Standard-Ansicht, ein Umweg über die Darstellung ist
//   nicht nötig. Reiter wählt das Skript über ihr Screenreader-Label.
// - **Bausteine mit Phasenpfad** ([IcebergPhaseDemo]): andere Wochen- und
//   Phasenzahlen (6 Phasen, 1 Woche je Phase, eine Phase mit 13 Wochen). Die
//   Phasenpfad-Quelle hat in der App noch keine Oberfläche (F2-4).
//   Phasen mit 5, 8 und 12 Wochen und 6 Phasen ([kIcebergGoldenOnlyDemos]) sind
//   seit V3-8 auch in der Matrix. Bei vielen Wochen überlappen die Knoten-
//   Hit-Areas gewollt (E-V3-3, Tipp zum nächsten Mittelpunkt); die Matrix lässt
//   diese Überlappung **nur** zwischen zwei Routenknoten zu und prüft dafür den
//   Mittelpunktabstand ≥ 32 dp. Bei 6 Phasen scrollt die Reiterreihe horizontal
//   (E-V3-4); die Matrix lässt das **nur** dort zu und prüft, dass die Seite
//   selbst nicht seitlich scrollt.
import 'package:flutter/widgets.dart';

import '../l10n/strings_de.dart';
import '../logic/clock.dart';
import '../logic/framework.dart' show Phase;
import '../logic/manny_occasions.dart' show MannyPose;
import '../logic/path_from_phases.dart';
import '../logic/path_generator.dart';
import '../logic/path_model.dart';
import '../logic/path_view_model.dart';
import '../theme/cura_icons.dart';
import '../ui/components/bottom_nav.dart';
import '../ui/components/probe_keys.dart';
import '../ui/path/iceberg/iceberg_path_view.dart';
import '../ui/path/iceberg/phase_tabs.dart' show phaseTabSemantics;
import '../ui/path/path_host.dart';
import 'scenario_core.dart';
import 'scenario_support.dart';

/// Alle Unit-IDs bis vor den Boss (Return to Sport ist heute dran).
List<String> _beforeBoss() => <String>[
  for (final PathUnit u in kSamplePath)
    if (u.kind != UnitKind.boss) u.id,
];

/// Alle Unit-IDs samt Boss (Endfall).
List<String> _all() => <String>[for (final PathUnit u in kSamplePath) u.id];

/// Screenreader-Label des Reiters [index] im Beispielpfad (3 Phasen plus
/// „Ziel“, aktuelle Phase 2).
String _tab(int index) {
  final PathViewModel m = PathViewModel.fromProgress(
    computePathProgress(
      injuryDate: exampleInjuryDay,
      today: exampleInjuryDay.addDays(30),
      completedUnitIds: const <String>[],
    ),
  );
  return phaseTabSemantics(m.tabs[index], index, m.tabs.length);
}

AppSeed _current(ScenarioEnv env) =>
    AppSeed.viaPath(state: pathState(env, streak: streakActive(env)));

AppSeed _week1(ScenarioEnv env) =>
    AppSeed.viaPath(state: pathState(env, daysSinceInjury: 0));

AppSeed _phaseEndToday(ScenarioEnv env) => AppSeed.viaPath(
  state: pathState(
    env,
    daysSinceInjury: 21,
    streak: streakActive(env),
    completed: <String>[
      for (final PathUnit u in kSamplePath.takeWhile(
        (PathUnit u) => u.id != 'p1-end',
      ))
        u.id,
    ],
  ),
);

AppSeed _withTab(AppSeed seed, int tab) => AppSeed(
  state: seed.state,
  now: seed.now,
  // `seed.taps` beginnt mit dem Ziel Pfad (`AppSeed.viaPath`).
  taps: <String>[S.navPath, _tab(tab), ...seed.taps.skip(1)],
);

AppSeed _goalToday(ScenarioEnv env) => AppSeed.viaPath(
  state: pathState(
    env,
    daysSinceInjury: 200,
    streak: streakActive(env),
    completed: _beforeBoss(),
  ),
);

AppSeed _goalDone(ScenarioEnv env) => AppSeed.viaPath(
  state: pathState(
    env,
    daysSinceInjury: 200,
    streak: streakActive(env),
    completed: _all(),
  ),
);

/// Tipp auf einen gesperrten Knoten (Woche 7): Hinweis „Kommt in Woche 7“.
AppSeed _nodeHint(ScenarioEnv env) => AppSeed.viaPath(
  state: pathState(env, streak: streakActive(env)),
  taps: <String>[S.nodeLabel(7, S.statusLocked)],
);

Scenario _app(String id, AppSeedBuilder seed, {bool tablet = false}) =>
    Scenario(
      id: id,
      app: seed,
      expectsNav: true,
      expectsHeader: true,
      tablet: tablet,
    );

// ---------------------------------------------------------------------------
// Bausteine mit Phasenpfad
// ---------------------------------------------------------------------------

/// Eisberg über einem Phasenpfad mit [weeks] Wochen je Phase; aktuelle Phase
/// [current] (1-basiert), darin [doneInCurrent] erledigte Trainings.
class IcebergPhaseDemo extends StatefulWidget {
  const IcebergPhaseDemo({
    super.key,
    required this.weeks,
    required this.current,
    this.doneInCurrent = 0,
  });

  final List<int> weeks;
  final int current;
  final int doneInCurrent;

  /// Pfad-Sicht dieses Bausteins (auch für Tests).
  PathViewModel model(LocalDay today) {
    final List<Phase> phases = <Phase>[
      for (int i = 0; i < weeks.length; i++)
        Phase(
          id: 'p${i + 1}',
          position: i,
          title: S.icebergPhaseTab(i + 1),
          plannedWeeks: weeks[i],
        ),
    ];
    PhasePath build(List<String> done) => buildPathFromPhases(
      phases: phases,
      currentPhaseId: 'p$current',
      completedUnitIds: done,
      referenceDate: today.addDays(-7 * _weeksBefore()),
      today: today,
    );
    final PhasePath empty = build(const <String>[]);
    final List<String> done = <String>[];
    int inCurrent = 0;
    for (int i = 0; i < empty.units.length; i++) {
      final String? pid = empty.phaseIds[i];
      if (pid == null) continue;
      final int pos = int.parse(pid.substring(1));
      if (pos < current) {
        done.add(empty.units[i].id);
      } else if (pos == current && inCurrent < doneInCurrent) {
        done.add(empty.units[i].id);
        inCurrent++;
      }
    }
    return PathViewModel.fromPhasePath(build(done));
  }

  int _weeksBefore() {
    int w = 0;
    for (int i = 0; i < current - 1; i++) {
      w += weeks[i];
    }
    return w;
  }

  @override
  State<IcebergPhaseDemo> createState() => _IcebergPhaseDemoState();
}

class _IcebergPhaseDemoState extends State<IcebergPhaseDemo> {
  final GlobalKey _manny = GlobalKey();
  int _nav = 0;

  @override
  Widget build(BuildContext context) {
    final PathViewModel m = widget.model(LocalDay.from(ScenarioEnv.defaultNow));
    final int week = m.weekGoalWeek == 0 ? 1 : m.weekGoalWeek;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        IcebergPathView(
          model: m,
          header: PathHeaderData(
            title: S.weekTitle(week),
            phaseLine: S.phaseLine(widget.current, S.injuryShortAcl),
            streakCount: 12,
            streakFrozen: false,
            freezes: 2,
            sample: false,
          ),
          host: PathHost(
            onOpenToday: () {},
            onMannyTap: () {},
            onHint: (String _, Rect _) {},
            onUserScroll: () {},
            mannyPose: MannyPose.neutral,
            mannyKey: _manny,
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: KeyedSubtree(
            key: ProbeKeys.nav,
            child: BottomNav(
              items: <BottomNavItem>[
                BottomNavItem(icon: CuraIcons.route, label: S.navPath),
                BottomNavItem(icon: CuraIcons.today, label: S.navToday),
                BottomNavItem(icon: CuraIcons.chat, label: S.navChats),
                BottomNavItem(icon: CuraIcons.user, label: S.navProfile),
              ],
              selectedIndex: _nav,
              onSelected: (int i) => setState(() => _nav = i),
            ),
          ),
        ),
      ],
    );
  }
}

Scenario _demo(String id, List<int> weeks, int current, {int done = 0}) =>
    Scenario(
      id: id,
      builder: (BuildContext context, ScenarioEnv env) =>
          IcebergPhaseDemo(weeks: weeks, current: current, doneInCurrent: done),
      expectsNav: true,
      expectsHeader: true,
    );

/// Sechs Phasen (scrollende Reiterreihe) sowie Phasen mit 5, 8 und 12 Wochen
/// (aktuelle Phase 1, ungespiegelt, Mitte der Phase): Goldens und Matrix.
final Map<String, IcebergPhaseDemo> kIcebergGoldenOnlyDemos =
    <String, IcebergPhaseDemo>{
      'iceberg-phases-6': const IcebergPhaseDemo(
        weeks: <int>[4, 4, 4, 4, 4, 4],
        current: 4,
        doneInCurrent: 2,
      ),
      'iceberg-weeks-5': const IcebergPhaseDemo(
        weeks: <int>[5, 4],
        current: 1,
        doneInCurrent: 8,
      ),
      'iceberg-weeks-8': const IcebergPhaseDemo(
        weeks: <int>[8, 4],
        current: 1,
        doneInCurrent: 12,
      ),
      'iceberg-weeks-12': const IcebergPhaseDemo(
        weeks: <int>[12, 4],
        current: 1,
        doneInCurrent: 22,
      ),
    };

final List<Scenario> kIcebergScenarios = <Scenario>[
  _app('iceberg-current', _current, tablet: true),
  _app('iceberg-week1', _week1),
  _app('iceberg-phase-end-today', _phaseEndToday),
  _app('iceberg-phase1', (ScenarioEnv env) => _withTab(_current(env), 0)),
  _app('iceberg-phase3', (ScenarioEnv env) => _withTab(_current(env), 2)),
  _app('iceberg-goal-locked', (ScenarioEnv env) => _withTab(_current(env), 3)),
  _app('iceberg-goal-today', _goalToday),
  _app('iceberg-goal-done', _goalDone),
  _app('iceberg-node-hint', _nodeHint),
  _demo('iceberg-weeks-1', <int>[1, 1, 1], 2),
  _demo('iceberg-too-long', <int>[4, 13, 4], 2, done: 9),
  for (final MapEntry<String, IcebergPhaseDemo> e
      in kIcebergGoldenOnlyDemos.entries)
    Scenario(
      id: e.key,
      builder: (BuildContext context, ScenarioEnv env) => e.value,
      expectsNav: true,
      expectsHeader: true,
    ),
];
