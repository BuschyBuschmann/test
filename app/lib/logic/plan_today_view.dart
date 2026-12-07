// Anzeige-Helfer für „Heute“ aus dem Plan (F2-4b2). Reine Dart-Logik.
import '../l10n/strings_de.dart';
import 'framework.dart';

/// Umfang einer Plan-Position als Text, aus den Angaben des Physios:
/// - Dauer je Satz gesetzt (Vorrang wie in `estimateMinutes`): „3 × 30 Sek.“
///   bzw. ohne Sätze „30 Sek.“; ab 60 s und glatt durch 60 teilbar in Minuten
///   („2 Min“, „3 × 2 Min“);
/// - sonst Sätze und Wiederholungen: „3 × 12 Wdh.“; nur Wiederholungen:
///   „12 Wdh.“;
/// - sonst nur Sätze: „3 Sätze“;
/// - sonst ein leerer Text (die Zeile zeigt dann nur die Dauer).
/// Werte ≤ 0 gelten als nicht angegeben. Gewicht, Pause und Hinweis gehören ins
/// Übungsdetail (B2-6).
String formatItemAmount(PlanItem item) {
  final int? sets = _positive(item.sets);
  final int? reps = _positive(item.reps);
  final int? sec = _positive(item.durationSec);
  if (sec != null) {
    final String per = (sec >= 60 && sec % 60 == 0)
        ? S.amountMinutes(sec ~/ 60)
        : S.amountSeconds(sec);
    return sets == null ? per : S.amountTimes(sets, per);
  }
  if (reps != null) {
    final String per = S.amountReps(reps);
    return sets == null ? per : S.amountTimes(sets, per);
  }
  if (sets != null) return S.amountSets(sets);
  return '';
}

int? _positive(int? v) => (v == null || v <= 0) ? null : v;
