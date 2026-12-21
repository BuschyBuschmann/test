// Abhaken auf dem Plan-Pfad (F2-4b2; Plan 8.3, 8.4, B-23, T-5, N1, S25,
// O-47). Reine Dart-Logik, ohne Flutter (KONVENTIONEN 3).
//
// - Erster Haken des Tages: Streak (+1), Einheit erledigt, Ring-Puls, Feier;
//   der Zustand davor wird als Rücknahmebasis (`day.undoBase`) abgelegt.
//   Zurückgestellte Uhr (S25): nur das Häkchen, Streak und Einheit bleiben.
// - Weitere Haken: nur `day.checked`.
// - Haken zurück: entfernt ihn und öffnet den Tag wieder (`done = false`,
//   Annahme N2). Der letzte Haken zurück spielt die Rücknahmebasis ein
//   (Einheit offen, Streak, Puls und Feier wie vorher).
// - „Fertig für heute“: `done = true` (zählt dann fürs Wochenziel, N1).
//
// Positionen, die nicht (mehr) auf der Liste des Tages stehen, sind
// wirkungslos: sie lassen sich weder abhaken noch zurücknehmen. Ein schon
// abgehakter, inzwischen nicht mehr gelisteter Eintrag bleibt in `checked`
// und hält den Tag gezählt (er wird in Streak und Einheit nicht
// zurückgenommen). Alle Funktionen sind idempotent (Doppeltipp).
//
// Tauschen und Entfernen (B2-6, unten): nur Tagesprogramm (`day.swapped`,
// `day.removed`), nie für abgehakte Positionen; Haken und Streak bleiben.
import 'app_state.dart';
import 'clock.dart';
import 'day_program.dart';
import 'fallback_today.dart';
import 'framework.dart';
import 'path_derivation.dart';
import 'plan_today.dart';
import 'streak.dart';

/// Ergebnis eines Schritts. Bei Wirkungslosigkeit ist [state] der alte Zustand
/// und [applied] `false`.
class PlanTrainingStep {
  const PlanTrainingStep({
    required this.state,
    required this.applied,
    this.countedForStreak = false,
    this.itemId,
  });

  final AppState state;
  final bool applied;

  /// Nur beim ersten Haken: `true`, wenn er für den Streak zählt (nicht bei
  /// zurückgestellter Uhr, S25).
  final bool countedForStreak;

  /// Tauschen/Entfernen: die betroffene gezeigte Position (nach einem Tausch
  /// die eingetauschte).
  final String? itemId;
}

/// Die Positionen, die am Tag [day] auf „Heute“ stehen: Füllregel aus dem Plan
/// ([buildTodayPlan]) für [day].dayKey; eine getauschte Position
/// (`day.swapped`, aus-ID → ein-ID) wird an gleicher Stelle ersetzt, entfernte
/// (`day.removed`) fallen weg. Unbekannte oder schon gelistete Tausch-Ziele
/// bleiben unbeachtet. Grundlage für Abhaken, Session-Momentaufnahme und
/// Anzeige (eine Stelle für alle, Plan F2-4b2 Risiko 5).
///
/// [pain] ist der Schmerz aus dem **heutigen** Tages-Check-up (F2-6, 8.7);
/// ab `kPainShorteningThreshold` ist es die gekürzte Fassung
/// ([fallbackToday]), sonst (und bei `null`, ohne Check-up) die Füllregel wie
/// bisher. Heute, Detail, Packliste und Session lesen dieselbe Liste, die
/// `id`s der Positionen bleiben (Haken und Streak unberührt); nur die
/// leichtere Variante trägt ihre eigene `id`, schon abgehakte Positionen
/// bleiben unverändert gelistet.
List<PlanItem> planItemsForDay({
  required Plan plan,
  required DayProgramState day,
  required int timeChoice,
  int? pain,
}) => List<PlanItem>.unmodifiable(<PlanItem>[
  for (final _PlanSlot s in _planSlots(
    plan: plan,
    day: day,
    timeChoice: timeChoice,
    pain: pain,
  ))
    s.shown,
]);

/// Ist die Heute-Liste für [day] gekürzt (Hinweis „Heute etwas kürzer“)?
/// Nur wahr, wenn [pain] die Schwelle erreicht **und** sich die Liste dadurch
/// wirklich ändert.
bool isTodayShortened({
  required Plan plan,
  required DayProgramState day,
  required int timeChoice,
  required int? pain,
}) => fallbackToday(
  plan: plan,
  localDay: day.dayKey,
  timeChoice: timeChoice,
  pain: pain,
  keepItemIds: day.checked.toSet(),
).shortened;

/// Für jede heute gekürzte oder durch eine leichtere Variante ersetzte
/// Position (Schlüssel: `id` der gezeigten Position): die Position des
/// Physios, von der sie abweicht ([ShortenedItem.planned]) und ob es eine
/// leichtere Variante ist. Leer unter der Schwelle oder ohne Schmerzwert.
/// Getauschte und schon abgehakte Positionen bleiben unverändert und stehen
/// nicht darin.
Map<String, ShortenedItem> shortenedItemsForDay({
  required Plan plan,
  required DayProgramState day,
  required int timeChoice,
  required int? pain,
}) {
  if (!isShorteningPain(pain)) return const <String, ShortenedItem>{};
  final Map<String, ShortenedItem> out = <String, ShortenedItem>{};
  for (final _PlanSlot s in _planSlots(
    plan: plan,
    day: day,
    timeChoice: timeChoice,
    pain: pain,
  )) {
    final PlanItem? planned = plan.itemById(s.baseId);
    if (planned == null) continue;
    if (s.shown.id == planned.id) {
      if (s.shown.sets != planned.sets ||
          s.shown.reps != planned.reps ||
          s.shown.durationSec != planned.durationSec) {
        out[s.shown.id] = ShortenedItem(planned: planned, lighter: false);
      }
    } else if (s.shown.easierVariantOf == planned.id) {
      out[s.shown.id] = ShortenedItem(planned: planned, lighter: true);
    }
  }
  return out;
}

/// Eine heute geänderte Position (siehe [shortenedItemsForDay]).
class ShortenedItem {
  const ShortenedItem({required this.planned, required this.lighter});

  /// Die Position des Physios.
  final PlanItem planned;

  /// Leichtere Variante (statt gekürzter Mengen).
  final bool lighter;
}

/// Ein Platz der Heute-Liste: die Basis-Position der Füllregel ([baseId]) und
/// die gezeigte Position ([shown], nach einem Tausch die eingetauschte).
class _PlanSlot {
  const _PlanSlot(this.baseId, this.shown);

  final String baseId;
  final PlanItem shown;
}

/// Basis-IDs der Füllregel für [day] (ohne Tausch und Entfernen).
List<String> _baseIds(
  Plan plan,
  DayProgramState day,
  int timeChoice,
  int? pain,
) => <String>[
  for (final ShortenedSlot s in _baseSlots(plan, day, timeChoice, pain))
    s.baseId,
];

List<ShortenedSlot> _baseSlots(
  Plan plan,
  DayProgramState day,
  int timeChoice,
  int? pain,
) => fallbackToday(
  plan: plan,
  localDay: day.dayKey,
  timeChoice: timeChoice,
  pain: pain,
  keepItemIds: day.checked.toSet(),
).slots;

List<_PlanSlot> _planSlots({
  required Plan plan,
  required DayProgramState day,
  required int timeChoice,
  int? pain,
}) {
  final List<ShortenedSlot> base = _baseSlots(plan, day, timeChoice, pain);
  final Set<String> baseIds = <String>{
    for (final ShortenedSlot s in base) s.baseId,
  };
  final List<_PlanSlot> out = <_PlanSlot>[];
  for (final ShortenedSlot slot in base) {
    PlanItem shown = slot.shown;
    final String? inId = day.swapped[slot.baseId];
    bool swappedIn = false;
    if (inId != null && !baseIds.contains(inId)) {
      final PlanItem? target = plan.itemById(inId);
      if (target != null) {
        shown = target;
        swappedIn = true;
      }
    }
    if (day.removed.contains(shown.id)) continue;
    // Eine entfernte Position bleibt auch dann weg, wenn an ihre Stelle erst
    // durch die Kürzung eine leichtere Variante tritt.
    if (!swappedIn && day.removed.contains(slot.baseId)) continue;
    if (out.any((_PlanSlot s) => s.shown.id == shown.id)) continue;
    out.add(_PlanSlot(slot.baseId, shown));
  }
  return out;
}

/// Tausch-Ziel für die gezeigte Position [itemId] am Tag [day] (B2-6,
/// B2-A17): ein Kandidat aus [swapCandidates], `null`, wenn es keinen gibt
/// (dann wird Tauschen nicht angeboten) oder [itemId] nicht gelistet oder
/// abgehakt ist.
///
/// Ausgeschlossen sind neben den gelisteten Positionen die übrigen
/// Basis-Positionen der Füllregel (sie haben ihren eigenen Platz), entfernte
/// und abgehakte Positionen. Die ursprüngliche Position des Platzes bleibt
/// Kandidat (Zurücktauschen). Wiederholtes Tauschen geht die Kandidaten in
/// Physio-Reihenfolge durch: der erste nach [itemId], sonst wieder von vorn.
PlanItem? planSwapTarget({
  required Plan plan,
  required DayProgramState day,
  required int timeChoice,
  required String itemId,
  int? pain,
}) {
  if (day.checked.contains(itemId)) return null;
  final List<_PlanSlot> slots = _planSlots(
    plan: plan,
    day: day,
    timeChoice: timeChoice,
    pain: pain,
  );
  _PlanSlot? slot;
  for (final _PlanSlot s in slots) {
    if (s.shown.id == itemId) slot = s;
  }
  if (slot == null) return null;
  final String slotBase = slot.baseId;
  final Set<String> excluded = <String>{
    for (final _PlanSlot s in slots) s.shown.id,
    for (final String id in _baseIds(plan, day, timeChoice, pain))
      if (id != slotBase) id,
    ...day.removed,
    ...day.checked,
  };
  final List<PlanItem> candidates = swapCandidates(
    plan: plan,
    localDay: day.dayKey,
    listedItemIds: excluded,
  );
  if (candidates.isEmpty) return null;
  final List<String> order = <String>[
    for (final PlanItem i in releasedItemsOfCurrentPhase(plan, day.dayKey))
      i.id,
  ];
  final int current = order.indexOf(itemId);
  for (final PlanItem c in candidates) {
    if (order.indexOf(c.id) > current) return c;
  }
  return candidates.first;
}

/// Hakt [itemId] am Tag [forDay] ab. Wirkungslos, wenn [forDay] nicht der Tag
/// des Programms ist, die Position nicht in [listedItemIds] steht oder schon
/// abgehakt ist.
///
/// Erster Haken des Tages (`checked` leer): Rücknahmebasis ablegen; zählt der
/// Tag für den Streak, `StreakEngine.logTraining`, [unitToComplete] erledigt
/// (`withUnitCompleted`), Puls und Feier wie „Training eintragen“. Ohne offene
/// Einheit (Endfall) zählt der Haken nur für den Streak.
PlanTrainingStep applyCheck(
  AppState s, {
  required LocalDay forDay,
  required String itemId,
  required Iterable<String> listedItemIds,
  required String? unitToComplete,
}) {
  final DayProgramState d = s.day;
  if (forDay != d.dayKey ||
      d.checked.contains(itemId) ||
      !listedItemIds.contains(itemId)) {
    return PlanTrainingStep(state: s, applied: false);
  }
  final List<String> checked = <String>[...d.checked, itemId];
  if (d.checked.isNotEmpty) {
    return PlanTrainingStep(
      state: s.copyWith(day: d.copyWith(checked: checked)),
      applied: true,
    );
  }

  final DayUndoBase base = DayUndoBase(
    streak: s.streak,
    completedUnitIds: s.path.completedUnitIds,
    pulsePending: s.path.pulsePending,
    celebrationDay: s.celebration?.day,
    celebrationUnitId: s.celebration?.unitId,
  );
  final DayProgramState day = d.copyWith(checked: checked, undoBase: base);
  final StreakState evaluated = StreakEngine.evaluate(s.streak, forDay);
  if (!StreakEngine.canCount(evaluated, forDay)) {
    // S25: Uhr zurückgestellt. Nur das Häkchen zählt.
    return PlanTrainingStep(
      state: s.copyWith(streak: evaluated, day: day),
      applied: true,
    );
  }
  return PlanTrainingStep(
    state: s.copyWith(
      streak: StreakEngine.logTraining(evaluated, forDay),
      path: unitToComplete == null
          ? s.path
          : PathState(
              completedUnitIds: withUnitCompleted(
                s.path.completedUnitIds,
                unitToComplete,
              ),
              pulsePending: unitToComplete,
            ),
      day: day,
      celebration: CelebrationState(day: forDay, unitId: unitToComplete),
    ),
    applied: true,
    countedForStreak: true,
  );
}

/// Erledigte Übung einer geführten Session nach Mitternacht (Plan F2-5,
/// Abschnitt 3, Risiko 1; RF-3, N-11): Der Zustand ist schon auf einen
/// späteren Tag gewechselt, die Session gehört aber zum Starttag [forDay].
/// Das Programm des Starttags gibt es nicht mehr; nachgetragen wird nur, was
/// über den Tag hinaus gilt:
///
/// - Streak: Hat der Starttag schon gezählt (`lastTrainingDay == forDay`),
///   nichts. Sonst wird der Streak aus [streakAtStart] (Stand beim Start der
///   Session) neu berechnet — Training am Starttag, danach ausgewertet bis
///   zum aktuellen Tag —, aber nur, wenn sich der Streak seit dem Start
///   ausschließlich durch die Auswertung des Tageswechsels geändert hat
///   (`current == evaluate(streakAtStart, heute)`). Hat inzwischen etwas
///   anderes gezählt (z. B. ein Haken am neuen Tag), bleibt alles, wie es
///   ist (das Ergebnis geht trotzdem zum Server).
/// - Einheit: [unitToComplete] des Starttags wird erledigt (ohne Puls und
///   Feier; die verfallen mit dem Tag, wie bei `rollover`).
///
/// Wirkungslos, wenn der Zustand nicht nach [forDay] liegt.
PlanTrainingStep applyLateSessionCheck(
  AppState s, {
  required LocalDay forDay,
  required StreakState streakAtStart,
  required String? unitToComplete,
}) {
  final LocalDay today = s.day.dayKey;
  if (!today.isAfter(forDay) || s.streak.lastTrainingDay == forDay) {
    return PlanTrainingStep(state: s, applied: false);
  }
  if (s.streak != StreakEngine.evaluate(streakAtStart, today)) {
    return PlanTrainingStep(state: s, applied: false);
  }
  final StreakState counted = StreakEngine.logTraining(streakAtStart, forDay);
  if (counted.lastTrainingDay != forDay) {
    // S25: Der Starttag zählt nicht (Uhr zurückgestellt).
    return PlanTrainingStep(state: s, applied: false);
  }
  return PlanTrainingStep(
    state: s.copyWith(
      streak: StreakEngine.evaluate(counted, today),
      path: unitToComplete == null
          ? s.path
          : s.path.copyWith(
              completedUnitIds: withUnitCompleted(
                s.path.completedUnitIds,
                unitToComplete,
              ),
            ),
    ),
    applied: true,
    countedForStreak: true,
  );
}

/// Nimmt den Haken [itemId] am Tag [forDay] zurück und öffnet den Tag wieder
/// (`done = false`). Wirkungslos, wenn [forDay] nicht der Tag des Programms
/// ist, die Position nicht abgehakt oder nicht (mehr) gelistet ist.
///
/// Letzter Haken zurück (`checked` danach leer): Rücknahmebasis einspielen
/// (Streak, erledigte Einheiten, Puls, Feier) und leeren.
PlanTrainingStep applyUncheck(
  AppState s, {
  required LocalDay forDay,
  required String itemId,
  required Iterable<String> listedItemIds,
}) {
  final DayProgramState d = s.day;
  if (forDay != d.dayKey ||
      !d.checked.contains(itemId) ||
      !listedItemIds.contains(itemId)) {
    return PlanTrainingStep(state: s, applied: false);
  }
  final List<String> remaining = <String>[
    for (final String id in d.checked)
      if (id != itemId) id,
  ];
  if (remaining.isNotEmpty) {
    return PlanTrainingStep(
      state: s.copyWith(day: d.copyWith(checked: remaining, done: false)),
      applied: true,
    );
  }
  final DayProgramState day = d.copyWith(
    checked: const <String>[],
    done: false,
    clearUndoBase: true,
  );
  final DayUndoBase? base = d.undoBase;
  if (base == null) {
    return PlanTrainingStep(state: s.copyWith(day: day), applied: true);
  }
  final LocalDay? celebrationDay = base.celebrationDay;
  return PlanTrainingStep(
    state: s.copyWith(
      streak: base.streak,
      path: PathState(
        completedUnitIds: base.completedUnitIds,
        pulsePending: base.pulsePending,
      ),
      day: day,
      celebration: celebrationDay == null
          ? null
          : CelebrationState(
              day: celebrationDay,
              unitId: base.celebrationUnitId,
            ),
      clearCelebration: celebrationDay == null,
    ),
    applied: true,
  );
}

/// „Fertig für heute“ am Tag [forDay]: `done = true`. Wirkungslos, wenn
/// [forDay] nicht der Tag des Programms ist, der Tag schon abgeschlossen ist
/// oder keine gelistete Position abgehakt ist. Die Einheit ist schon mit dem
/// ersten Haken erledigt (N1); Streak und Pfad ändern sich hier nicht.
PlanTrainingStep applyFinish(
  AppState s, {
  required LocalDay forDay,
  required Iterable<String> listedItemIds,
}) {
  final DayProgramState d = s.day;
  if (forDay != d.dayKey ||
      d.done ||
      !d.checked.any((String id) => listedItemIds.contains(id))) {
    return PlanTrainingStep(state: s, applied: false);
  }
  return PlanTrainingStep(
    state: s.copyWith(day: d.copyWith(done: true)),
    applied: true,
  );
}

// ---------------------------------------------------------------------------
// Tauschen und Entfernen (B2-6, B2-A17)
// ---------------------------------------------------------------------------
//
// Beides gehört zum Tagesprogramm (`day.swapped`, `day.removed`) und verfällt
// mit dem Tag. Haken, Streak, Einheit und Abschluss bleiben unberührt: eine
// abgehakte Position lässt sich weder tauschen noch entfernen (sie bliebe
// sonst unsichtbar gezählt und wäre nicht mehr zurücknehmbar).

/// Tauscht die gezeigte Position [itemId] am Tag [forDay] gegen
/// [planSwapTarget]. Wirkungslos, wenn [forDay] nicht der Tag des Programms
/// ist, [itemId] nicht gelistet oder abgehakt ist oder es keinen Kandidaten
/// gibt. [PlanTrainingStep.itemId] ist danach die gezeigte Position.
PlanTrainingStep applySwap(
  AppState s, {
  required Plan plan,
  required LocalDay forDay,
  required String itemId,
  int? pain,
}) {
  final DayProgramState d = s.day;
  if (forDay != d.dayKey || d.checked.contains(itemId)) {
    return PlanTrainingStep(state: s, applied: false);
  }
  final int timeChoice = s.prefs.timeChoice;
  final PlanItem? target = planSwapTarget(
    plan: plan,
    day: d,
    timeChoice: timeChoice,
    itemId: itemId,
    pain: pain,
  );
  if (target == null) return PlanTrainingStep(state: s, applied: false);
  String? slotBase;
  for (final _PlanSlot slot in _planSlots(
    plan: plan,
    day: d,
    timeChoice: timeChoice,
    pain: pain,
  )) {
    if (slot.shown.id == itemId) slotBase = slot.baseId;
  }
  final Map<String, String> swapped = <String, String>{...d.swapped};
  if (target.id == slotBase) {
    swapped.remove(slotBase);
  } else {
    swapped[slotBase!] = target.id;
  }
  return PlanTrainingStep(
    state: s.copyWith(day: d.copyWith(swapped: swapped)),
    applied: true,
    itemId: target.id,
  );
}

/// Entfernt die gezeigte Position [itemId] am Tag [forDay] (`day.removed`).
/// Wirkungslos, wenn [forDay] nicht der Tag des Programms ist oder [itemId]
/// nicht gelistet oder abgehakt ist.
PlanTrainingStep applyRemove(
  AppState s, {
  required Plan plan,
  required LocalDay forDay,
  required String itemId,
  int? pain,
}) {
  final DayProgramState d = s.day;
  if (forDay != d.dayKey ||
      d.checked.contains(itemId) ||
      d.removed.contains(itemId)) {
    return PlanTrainingStep(state: s, applied: false);
  }
  final bool listed = planItemsForDay(
    plan: plan,
    day: d,
    timeChoice: s.prefs.timeChoice,
    pain: pain,
  ).any((PlanItem i) => i.id == itemId);
  if (!listed) return PlanTrainingStep(state: s, applied: false);
  return PlanTrainingStep(
    state: s.copyWith(day: d.copyWith(removed: <String>[...d.removed, itemId])),
    applied: true,
    itemId: itemId,
  );
}

/// Nimmt das Entfernen von [itemId] am Tag [forDay] zurück. Wirkungslos,
/// wenn [forDay] nicht der Tag des Programms ist oder [itemId] nicht entfernt
/// ist.
PlanTrainingStep applyUndoRemove(
  AppState s, {
  required LocalDay forDay,
  required String itemId,
}) {
  final DayProgramState d = s.day;
  if (forDay != d.dayKey || !d.removed.contains(itemId)) {
    return PlanTrainingStep(state: s, applied: false);
  }
  return PlanTrainingStep(
    state: s.copyWith(
      day: d.copyWith(
        removed: <String>[
          for (final String id in d.removed)
            if (id != itemId) id,
        ],
      ),
    ),
    applied: true,
    itemId: itemId,
  );
}
