// Szenarien „Heute aus dem Plan“ (F2-4b2 B2-7; Plan f2-4b2, B2-A1 bis A17).
// Präfix `sh-`.
//
// Alle Szenarien sind App-Szenarien im **Backend-Modus** (`AppSeed.bound`) wie
// die `sk-*` aus `scenarios_path_plan.dart`: die echte App mit gebundenem
// Patienten, Sitzung über einem Fake-Backend im Arbeitsspeicher und Start auf
// dem Ziel Heute. Haken, „Fertig für heute“, Detail und Heute D entstehen über
// die echten Bausteine (Tipps auf Screenreader-Labels), nicht über einen
// vorbereiteten Zustand; nur „alles entfernt“ und die Zahl der Haken im Plan
// kommen aus dem gespeicherten Zustand.
//
// Pläne (Heute ist Mittwoch, 7. Oktober 2026, Zeitwahl 20 Minuten):
// - **Standard** drei Phasen zu 4 Wochen, aktuell Phase 2 (Woche 6), nichts
//   ausgelassen. Die Liste zeigt zwei Übungen (14 Minuten); eine dritte ist
//   freigegeben, passt aber nicht mehr hinein (Tausch-Kandidat). Eine
//   leichtere Variante der ersten Übung steht weder in der Liste noch bei den
//   Kandidaten.
// - **A** vier Phasen zu 2 Wochen, aktuell Phase 3 (Woche 5), Phase 1
//   ausgelassen, Phase 2 teilweise erledigt (wie `sk-*`).
// - **C** drei Phasen zu 2 Wochen, aktuell Phase 3 vollständig erledigt:
//   Return to Sport ist dran (wie `sk-*`).
import '../l10n/strings_de.dart';
import '../logic/app_state.dart';
import '../logic/clock.dart';
import '../logic/day_program.dart';
import '../logic/exercise_duration.dart';
import '../logic/framework.dart';
import '../logic/plan_today_view.dart';
import '../theme/cura_component_metrics.dart' show CuraTodayDim;
import 'preview_backend.dart';
import 'preview_script.dart' show previewAdvance;
import 'preview_texts.dart';
import 'scenario_core.dart';
import 'scenario_support.dart';

// ---------------------------------------------------------------------------
// Pläne
// ---------------------------------------------------------------------------

/// IDs der Einheiten einer Woche: drei Trainingstage und das Ziel-Training.
List<String> _week(String phase, int week, {int days = 3, bool goal = true}) =>
    <String>[
      for (int d = 1; d <= days; d++) '$phase-w$week-d$d',
      if (goal) '$phase-w$week-goal',
    ];

/// Alle Einheiten einer Phase samt Abschluss.
List<String> _phase(String phase, int weeks) => <String>[
  for (int w = 1; w <= weeks; w++) ..._week(phase, w),
  '$phase-end',
];

/// Übungen des Katalogs (Namen aus dem Alltag, ohne Beispiel-Kennzeichen).
const Map<String, String> _names = <String, String>{
  'i1': 'Kniebeuge am Stuhl',
  'i2': 'Wandsitzen',
  'i3': 'Brücke',
  'i4': 'Ausfallschritt',
  'i5': 'Kniebeuge am Stuhl leicht',
};

/// Positionen der aktuellen Phase [phaseId]: zwei passen in die Zeitwahl 20
/// (6 + 8 Minuten), `i3` (7 Minuten) nicht mehr (Tausch-Kandidat), `i4` ist
/// noch nicht freigegeben, `i5` ist die leichtere Variante von `i1`.
List<PlanItem> _items(String phaseId, {bool candidates = true}) => <PlanItem>[
  PlanItem(
    id: 'i1',
    phaseId: phaseId,
    exerciseId: 'ex-i1',
    position: 0,
    sets: 3,
    reps: 20,
  ),
  PlanItem(
    id: 'i2',
    phaseId: phaseId,
    exerciseId: 'ex-i2',
    position: 1,
    sets: 3,
    durationSec: 120,
  ),
  if (candidates)
    PlanItem(
      id: 'i3',
      phaseId: phaseId,
      exerciseId: 'ex-i3',
      position: 2,
      sets: 3,
      durationSec: 90,
    ),
  PlanItem(
    id: 'i4',
    phaseId: phaseId,
    exerciseId: 'ex-i4',
    position: 3,
    sets: 2,
    reps: 10,
    release: Release.prepared,
    releaseOn: const LocalDay(2026, 10, 20),
  ),
  PlanItem(
    id: 'i5',
    phaseId: phaseId,
    exerciseId: 'ex-i5',
    position: 4,
    sets: 3,
    reps: 10,
    easierVariantOf: 'i1',
  ),
];

enum _Items { standard, withoutCandidate, none, allPrepared }

/// Ein Plan: Phasen mit [weeks] Wochen, aktuell Phase [current] (1-basiert),
/// Kopfzeile „Woche [week]“ (das Bezugsdatum liegt entsprechend zurück).
Framework _framework(
  ScenarioEnv env, {
  required List<int> weeks,
  required int current,
  required int week,
  _Items items = _Items.standard,
}) {
  final LocalDay today = scenarioToday(env);
  final List<Phase> phases = <Phase>[
    for (int i = 0; i < weeks.length; i++)
      Phase(
        id: 'p${i + 1}',
        position: i,
        title: S.icebergPhaseTab(i + 1),
        plannedWeeks: weeks[i],
      ),
  ];
  final String phaseId = 'p$current';
  final List<PlanItem> planItems = switch (items) {
    _Items.standard => _items(phaseId),
    _Items.withoutCandidate => _items(phaseId, candidates: false),
    _Items.none => const <PlanItem>[],
    _Items.allPrepared => <PlanItem>[
      for (final PlanItem i in _items(phaseId))
        if (i.id == 'i4') i,
    ],
  };
  final LocalDay reference = today.addDays(-7 * (week - 1));
  return Framework(
    patient: PatientInfo(
      id: kPreviewPatientId,
      firstName: PreviewTexts.nameValue,
      boundAt: env.now.toUtc().subtract(const Duration(days: 60)),
    ),
    injury: Injury(
      id: 'injury-1',
      label: PreviewTexts.boundInjury,
      referenceDate: reference,
      startedOn: reference,
    ),
    plan: Plan(
      id: 'plan-1',
      injuryId: 'injury-1',
      version: 1,
      currentPhaseId: weeks.isEmpty ? null : phaseId,
      closed: false,
      phases: weeks.isEmpty ? const <Phase>[] : phases,
      items: weeks.isEmpty ? const <PlanItem>[] : planItems,
    ),
    exercises: <Exercise>[
      for (final MapEntry<String, String> e in _names.entries)
        Exercise(
          id: 'ex-${e.key}',
          name: e.value,
          description:
              'Aufrecht stehen, Füße hüftbreit. Langsam beugen und wieder '
              'strecken, das Knie bleibt über dem Fuß.',
          materials: const <String>['Stuhl'],
          locations: const <String>['home'],
        ),
    ],
    treaters: const <Treater>[],
    appointments: const <Appointment>[],
    history: const <HistoryEntry>[],
  );
}

/// Die Daten eines Szenarios: Plan und erledigte Einheiten.
class _Plan {
  _Plan(
    ScenarioEnv env, {
    required List<int> weeks,
    required int current,
    required int week,
    this.done = const <String>[],
    _Items items = _Items.standard,
  }) : framework = _framework(
         env,
         weeks: weeks,
         current: current,
         week: week,
         items: items,
       );

  final Framework framework;
  final List<String> done;
}

_Plan _standard(ScenarioEnv env, {_Items items = _Items.standard}) => _Plan(
  env,
  weeks: const <int>[4, 4, 4],
  current: 2,
  week: 6,
  // Phase 1 erledigt, Phase 2: Woche 1 erledigt, Woche 2 begonnen.
  done: <String>[..._phase('p1', 4), ..._week('p2', 1), 'p2-w2-d1'],
  items: items,
);

/// Plan A: Phase 1 ausgelassen, Phase 2 teilweise, aktuell Phase 3.
_Plan _planA(ScenarioEnv env) => _Plan(
  env,
  weeks: const <int>[2, 2, 2, 2],
  current: 3,
  week: 5,
  done: _week('p2', 1),
);

/// Plan C: Phase 2 ausgelassen, Phase 3 vollständig, Return to Sport dran.
_Plan _planC(ScenarioEnv env) => _Plan(
  env,
  weeks: const <int>[2, 2, 2],
  current: 3,
  week: 6,
  done: <String>[..._phase('p1', 2), ..._phase('p3', 2)],
);

// ---------------------------------------------------------------------------
// Seeds und Wege
// ---------------------------------------------------------------------------

/// Label des Kästchens der Übung [id], noch offen.
String _check(String id) => S.exerciseCheckLabel(_names[id]!, false);

/// Label der Zeile (Heute A): Tipp öffnet das Detail.
String _row(String id) {
  final PlanItem item = _items('p').firstWhere((PlanItem i) => i.id == id);
  return S.exerciseRowLabel(
    S.exerciseLabel(
      _names[id]!,
      formatItemAmount(item),
      estimateItemMinutes(item),
    ),
  );
}

/// Profil -> Darstellung -> Kartenstapel, Sheet schließen, zurück zu Heute
/// (Heute D über den echten Weg, wie `scenarios_today.dart`).
final List<String> _toCards = <String>[
  S.navProfile,
  S.profileRowLabel(S.profileRowDisplay, null),
  S.todayViewCards,
  S.close,
  S.navToday,
];

AppSeed _seed(
  ScenarioEnv env,
  _Plan plan, {
  List<String> taps = const <String>[],
  bool stale = false,
  bool rejectFirstSend = false,
  bool holdRetry = false,
  bool cards = false,
  bool bubble = false,
  DayProgramState? day,
}) {
  AppState state = boundState(
    pathState(env, streak: streakActive(env), completed: plan.done),
    env.now,
  );
  if (day != null) state = state.copyWith(day: day);
  return AppSeed(
    state: state,
    bound: BoundSeed(
      framework: plan.framework,
      stale: stale,
      rejectFirstSend: rejectFirstSend,
      holdRetry: holdRetry,
    ),
    todayBubble: bubble,
    taps: <String>[if (cards) ..._toCards, ...taps],
  );
}

/// Haken der Übungen [ids] (echte Kästchen).
List<String> _ticks(Iterable<String> ids) => <String>[
  for (final String id in ids) _check(id),
];

/// „Fertig für heute“ über den Primärknopf (alle abgehakt).
final List<String> _finish = <String>[S.finishedToday];

Scenario _sh(
  String id,
  AppSeedBuilder seed, {
  bool primary = false,
  bool loops = false,
  bool sheet = false,
}) => Scenario(
  id: id,
  app: seed,
  // Unter einem Sheet liegt die Leiste unter dem Scrim (nicht bedienbar, ohne
  // Marker), wie bei `today-detail`.
  expectsNav: !sheet,
  expectsPrimary: primary,
  primaryBarBelowScale: primary ? CuraTodayDim.buttonAlongFromScale : null,
  loops: loops,
);

/// Szenarien dieses Bereichs, in der Reihenfolge der Kontaktbögen.
final List<Scenario> kTodayPlanScenarios = <Scenario>[
  // Heute A: Liste ohne, mit einem und mit allen Haken. Ohne Haken weder
  // Primär- noch Sekundärknopf (B2-A5).
  _sh(
    'sh-board',
    (ScenarioEnv env) => _seed(env, _standard(env)),
    primary: true,
  ),
  // Teilweise abgehakt: ein Haken, eine offene Übung; der Sekundärknopf steht
  // am Listenende, das heutige Segment des Wochenziels bleibt ein Rahmen.
  _sh(
    'sh-finish-secondary',
    (ScenarioEnv env) => _seed(
      env,
      _standard(env),
      taps: <String>[
        ..._ticks(<String>['i1']),
      ],
    ),
    primary: true,
  ),
  // Primärknopf in der Leiste: alle abgehakt.
  _sh(
    'sh-finish-bar',
    (ScenarioEnv env) =>
        _seed(env, _standard(env), taps: _ticks(<String>['i1', 'i2'])),
    primary: true,
  ),
  // Nach „Fertig für heute“ und „Später“ im Abschluss: „Heute erledigt“, die
  // Feier-Blase mit Manny (B2-A14) und der Eintrag „Wie lief dein Training?“.
  _sh(
    'sh-done',
    (ScenarioEnv env) => _seed(
      env,
      _standard(env),
      bubble: true,
      taps: <String>[
        ..._ticks(<String>['i1', 'i2']),
        ..._finish,
        S.later,
      ],
    ),
  ),
  // Abschluss (Vollbild, F2-5c2): alle und nicht alle Übungen erledigt.
  _sh(
    'sh-summary',
    (ScenarioEnv env) => _seed(
      env,
      _standard(env),
      taps: <String>[
        ..._ticks(<String>['i1', 'i2']),
        ..._finish,
      ],
    ),
    sheet: true,
  ),
  _sh(
    'sh-summary-early',
    (ScenarioEnv env) => _seed(
      env,
      _standard(env),
      taps: <String>[
        ..._ticks(<String>['i1']),
        S.finishedTodayEarlyLabel(1),
      ],
    ),
    sheet: true,
  ),

  // Heute D (Kartenstapel): ohne Haken, mit einem Haken, alle abgehakt.
  _sh(
    'sh-d-board',
    (ScenarioEnv env) => _seed(env, _standard(env), cards: true),
  ),
  _sh(
    'sh-d-partial',
    (ScenarioEnv env) =>
        _seed(env, _standard(env), cards: true, taps: _ticks(<String>['i1'])),
  ),
  _sh(
    'sh-d-finish',
    (ScenarioEnv env) => _seed(
      env,
      _standard(env),
      cards: true,
      taps: <String>[
        ..._ticks(<String>['i1', 'i2']),
      ],
    ),
  ),

  // „Nicht aktuell“ (A9): Inhalt sofort sichtbar.
  _sh(
    'sh-stale',
    (ScenarioEnv env) => _seed(env, _standard(env), stale: true),
    primary: true,
  ),
  // „Eintrag nicht gesendet“ (A11).
  _sh(
    'sh-sync-notice',
    (ScenarioEnv env) => _seed(
      env,
      _standard(env),
      rejectFirstSend: true,
      taps: <String>[
        ..._ticks(<String>['i1']),
      ],
    ),
    primary: true,
  ),
  // „Nochmal senden“ läuft: Ring und „Wird gesendet“ (Versuch hängt).
  _sh(
    'sh-sync-busy',
    (ScenarioEnv env) => _seed(
      env,
      _standard(env),
      rejectFirstSend: true,
      holdRetry: true,
      taps: <String>[
        ..._ticks(<String>['i1']),
        S.syncRetry,
      ],
    ),
    loops: true,
    primary: true,
  ),
  // Heute D: Nicht aktuell oben, die Sendekarte hinter der Liste und vor
  // „Termine“ (Reihenfolge der Karten).
  _sh(
    'sh-cards',
    (ScenarioEnv env) => _seed(
      env,
      _standard(env),
      stale: true,
      rejectFirstSend: true,
      cards: true,
      taps: <String>[
        ..._ticks(<String>['i1']),
      ],
    ),
  ),
  // Heute A mit beiden Karten.
  _sh(
    'sh-notices',
    (ScenarioEnv env) => _seed(
      env,
      _standard(env),
      stale: true,
      rejectFirstSend: true,
      taps: _ticks(<String>['i1']),
    ),
    primary: true,
  ),

  // Leere Zustände (A5, A8).
  _sh(
    'sh-plan-pending',
    (ScenarioEnv env) =>
        _seed(env, _Plan(env, weeks: const <int>[], current: 1, week: 1)),
  ),
  _sh(
    'sh-empty-today',
    (ScenarioEnv env) => _seed(env, _standard(env, items: _Items.allPrepared)),
  ),
  _sh(
    'sh-all-removed',
    (ScenarioEnv env) => _seed(
      env,
      _standard(env),
      day: DayProgramState(
        dayKey: scenarioToday(env),
        removed: const <String>['i1', 'i2'],
      ),
    ),
  ),

  // Übungsdetail (A17): mit Tausch-Kandidat, ohne, abgehakte Übung.
  _sh(
    'sh-detail',
    (ScenarioEnv env) => _seed(env, _standard(env), taps: <String>[_row('i1')]),
    sheet: true,
  ),
  _sh(
    'sh-detail-no-swap',
    (ScenarioEnv env) => _seed(
      env,
      _standard(env, items: _Items.withoutCandidate),
      taps: <String>[_row('i1')],
    ),
    sheet: true,
  ),
  _sh(
    'sh-detail-checked',
    (ScenarioEnv env) => _seed(
      env,
      _standard(env),
      taps: <String>[
        ..._ticks(<String>['i1']),
        _row('i1'),
      ],
    ),
    sheet: true,
  ),

  // Timer und Zähler im Übungsdetail (F2-5d, Ergänzung 4, Abschnitt 10):
  // `i2` ist die Zeitübung (3 × 2 Min, Timer 2:00), `i1` die Zählübung
  // (3 × 20 Wdh.). Die Uhr des Szenarios steht still und springt nur über
  // `previewAdvance`.
  _sh(
    'sh-detail-timer',
    (ScenarioEnv env) => _seed(env, _standard(env), taps: <String>[_row('i2')]),
    sheet: true,
  ),
  _sh(
    'sh-detail-timer-running',
    (ScenarioEnv env) => _seed(
      env,
      _standard(env),
      taps: <String>[_row('i2'), S.timerStart, previewAdvance(30)],
    ),
    sheet: true,
  ),
  _sh(
    'sh-detail-timer-ten',
    (ScenarioEnv env) => _seed(
      env,
      _standard(env),
      taps: <String>[_row('i2'), S.timerStart, previewAdvance(112)],
    ),
    sheet: true,
  ),
  _sh(
    'sh-detail-timer-paused',
    (ScenarioEnv env) => _seed(
      env,
      _standard(env),
      taps: <String>[_row('i2'), S.timerStart, previewAdvance(30), S.pause],
    ),
    sheet: true,
  ),
  _sh(
    'sh-detail-timer-ended',
    (ScenarioEnv env) => _seed(
      env,
      _standard(env),
      taps: <String>[_row('i2'), S.timerStart, previewAdvance(125)],
    ),
    sheet: true,
  ),
  _sh(
    'sh-detail-timer-count',
    (ScenarioEnv env) => _seed(
      env,
      _standard(env),
      taps: <String>[_row('i1'), S.counterValue(0, 20), S.counterValue(1, 20)],
    ),
    sheet: true,
  ),
  _sh(
    'sh-detail-timer-count-goal',
    (ScenarioEnv env) => _seed(
      env,
      _standard(env),
      taps: <String>[
        _row('i1'),
        for (int x = 0; x < 20; x++) S.counterValue(x, 20),
      ],
    ),
    sheet: true,
  ),
  _sh(
    'sh-detail-timer-checked',
    (ScenarioEnv env) => _seed(
      env,
      _standard(env),
      taps: <String>[
        ..._ticks(<String>['i2']),
        _row('i2'),
        S.timerStart,
        previewAdvance(30),
      ],
    ),
    sheet: true,
  ),

  // Wochenziel und Return to Sport (A3, A6, A7).
  _sh(
    'sh-skipped-plan',
    (ScenarioEnv env) => _seed(env, _planA(env)),
    primary: true,
  ),
  _sh('sh-rts', (ScenarioEnv env) => _seed(env, _planC(env)), primary: true),
];
