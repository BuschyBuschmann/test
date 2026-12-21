// Kürzung des Tagesprogramms bei Schmerz (Plan F2-6, 2; Flutter-Plan 8.7;
// KI-Plan 4.2.3, E-28, E-36, O-17 b). Reine Dart-Logik ohne Flutter
// (KONVENTIONEN 3); die Uhr kommt nur als [LocalDay]-Parameter.
//
// Ab Schmerz >= [kPainShorteningThreshold] (6) aus dem **heutigen**
// Tages-Check-up (ohne Check-up: `pain == null`, keine Kürzung):
//  1. Zeitbudget = halbe Zeitwahl, abgerundet auf ganze Minuten, mindestens
//     5 Minuten (10 -> 5, 20 -> 10, 30 -> 15);
//  2. je Position: hat der Physio eine leichtere Variante freigegeben, gilt
//     **nur diese** (unverändert, mit ihren Grenzen); sonst die erste
//     zutreffende Zeile: `sets` gesetzt -> `max(1, aufrunden(sets / 2))`;
//     sonst `duration_sec` -> `max(1, abrunden(Dauer / 2))` Sekunden; sonst
//     `reps` -> `max(1, aufrunden(reps / 2))`; sonst unverändert (zählt mit
//     der Schätzung gegen das Budget);
//  3. der Reihe nach aufnehmen, solange die Summe der Schätzungen im Budget
//     bleibt; mindestens eine; die Füllung hört bei der ersten Position auf,
//     die nicht mehr passt (Reihenfolge des Physios, wie `buildTodayPlan`).
//
// Haken und Streak bleiben unberührt: eine gekürzte Position behält ihre
// `id` (nur Sätze/Dauer/Wiederholungen ändern sich). Nur die leichtere
// Variante trägt ihre eigene `id`; damit ein schon abgehakter Eintrag nicht
// aus der Liste fällt, bleiben die Positionen in [keepItemIds] unverändert
// und immer gelistet.
import 'clock.dart';
import 'exercise_duration.dart';
import 'framework.dart';
import 'plan_today.dart';

/// Ein Platz der gekürzten Liste: die Position der Füllregel ([baseId], die
/// ursprüngliche Position, an der ein Tausch hängt) und die gezeigte Fassung
/// ([shown]: gekürzt oder die leichtere Variante).
class ShortenedSlot {
  const ShortenedSlot(this.baseId, this.shown);

  final String baseId;
  final PlanItem shown;
}

/// Ergebnis von [fallbackToday].
class FallbackToday {
  const FallbackToday({
    required this.slots,
    required this.shortened,
    required this.budgetMinutes,
  });

  /// Plätze in Reihenfolge des Physios.
  final List<ShortenedSlot> slots;

  /// `true`, wenn die Liste heute gegenüber der ungekürzten Fassung wirklich
  /// anders ist (nur dann gilt der Hinweis „Heute etwas kürzer“; bei Schmerz
  /// unter der Schwelle, ohne Check-up oder wenn sich nichts ändert, `false`).
  final bool shortened;

  /// Zeitbudget der Kürzung in Minuten (bei `pain` unter der Schwelle: die
  /// Zeitwahl).
  final int budgetMinutes;

  /// Die gezeigten Positionen.
  List<PlanItem> get items => List<PlanItem>.unmodifiable(<PlanItem>[
    for (final ShortenedSlot s in slots) s.shown,
  ]);
}

/// Halbe Zeitwahl, abgerundet, mindestens 5 Minuten.
int shorteningBudgetMinutes(int timeChoice) {
  final int half = timeChoice ~/ 2;
  return half < 5 ? 5 : half;
}

/// Gilt [pain] als Anlass zur Kürzung? `null` (kein Check-up) nie.
bool isShorteningPain(int? pain) =>
    pain != null && pain >= kPainShorteningThreshold;

/// Die Position mit gekürzten Mengen nach Schritt 2 (gleiche `id`).
PlanItem shortenItem(PlanItem i) {
  int? sets = i.sets;
  int? reps = i.reps;
  int? durationSec = i.durationSec;
  final int? s = i.sets;
  final int? d = i.durationSec;
  final int? r = i.reps;
  if (s != null) {
    final int half = (s + 1) ~/ 2;
    sets = half < 1 ? 1 : half;
  } else if (d != null) {
    final int half = d ~/ 2;
    durationSec = half < 1 ? 1 : half;
  } else if (r != null) {
    final int half = (r + 1) ~/ 2;
    reps = half < 1 ? 1 : half;
  } else {
    return i;
  }
  return PlanItem(
    id: i.id,
    phaseId: i.phaseId,
    exerciseId: i.exerciseId,
    position: i.position,
    sets: sets,
    reps: reps,
    durationSec: durationSec,
    weightKg: i.weightKg,
    pauseSec: i.pauseSec,
    loadNote: i.loadNote,
    release: i.release,
    releaseOn: i.releaseOn,
    releaseWithPhaseId: i.releaseWithPhaseId,
    easierVariantOf: i.easierVariantOf,
  );
}

bool _sameAmount(PlanItem a, PlanItem b) =>
    a.id == b.id &&
    a.sets == b.sets &&
    a.reps == b.reps &&
    a.durationSec == b.durationSec;

/// `fallbackToday(phaseItems, timeChoice, pain)` laut 8.7. [plan] und
/// [localDay] liefern die freigegebenen Positionen der aktuellen Phase und
/// die leichteren Varianten; [pain] ist der Schmerz des heutigen Tages-
/// Check-ups (`null` ohne Check-up). [keepItemIds] sind Positionen, die
/// unverändert und immer gelistet bleiben (schon abgehakte, damit Haken und
/// Rücknahme nicht kippen).
///
/// Unter der Schwelle (oder ohne Schmerzwert) ist das Ergebnis genau die
/// Füllregel [buildTodayPlan] mit `shortened == false`.
FallbackToday fallbackToday({
  required Plan plan,
  required LocalDay localDay,
  required int timeChoice,
  required int? pain,
  Set<String> keepItemIds = const <String>{},
}) {
  final List<PlanItem> normal = buildTodayPlan(
    plan: plan,
    localDay: localDay,
    timeChoice: timeChoice,
  ).items;
  if (!isShorteningPain(pain)) {
    return FallbackToday(
      slots: List<ShortenedSlot>.unmodifiable(<ShortenedSlot>[
        for (final PlanItem i in normal) ShortenedSlot(i.id, i),
      ]),
      shortened: false,
      budgetMinutes: timeChoice,
    );
  }

  final int budget = shorteningBudgetMinutes(timeChoice);
  final List<ShortenedSlot> picked = <ShortenedSlot>[];
  int total = 0;
  bool full = false;
  for (final PlanItem base in releasedItemsOfCurrentPhase(plan, localDay)) {
    if (isEasierVariant(base)) continue;
    final bool keep = keepItemIds.contains(base.id);
    PlanItem shown = base;
    if (!keep) {
      final PlanItem? variant = releasedEasierVariantOf(
        plan: plan,
        localDay: localDay,
        itemId: base.id,
      );
      shown = variant ?? shortenItem(base);
    }
    final int minutes = estimateItemMinutes(shown);
    if (!keep) {
      if (full) continue;
      if (picked.isNotEmpty && total + minutes > budget) {
        full = true;
        continue;
      }
    }
    picked.add(ShortenedSlot(base.id, shown));
    total += minutes;
  }

  bool changed = picked.length != normal.length;
  if (!changed) {
    for (int i = 0; i < picked.length; i++) {
      if (!_sameAmount(picked[i].shown, normal[i])) {
        changed = true;
        break;
      }
    }
  }
  return FallbackToday(
    slots: List<ShortenedSlot>.unmodifiable(picked),
    shortened: changed,
    budgetMinutes: budget,
  );
}
