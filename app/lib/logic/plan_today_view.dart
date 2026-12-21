// Anzeige-Helfer für „Heute“ aus dem Plan (F2-4b2). Reine Dart-Logik.
import '../l10n/strings_de.dart';
import 'day_program.dart' show ShortenedInfo;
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

/// Die gezeigte Menge einer gekürzten Position gegenüber dem Plan (Ergänzung 5,
/// 6.2): „2 × 12 statt 3 × 12“, „20 statt 30 Sek.“, „8 statt 12 Wdh.“,
/// „2 statt 3 Sätze“; dazu der Satz fürs Übungsdetail. [shown] und [planned]
/// haben dieselbe `id`; die Kürzung ändert genau eine Größe (Sätze, sonst
/// Dauer, sonst Wiederholungen). `null`, wenn sich nichts geändert hat.
ShortenedInfo? shortenedAmountOf(PlanItem shown, PlanItem planned) {
  final int? s1 = _positive(shown.sets);
  final int? s0 = _positive(planned.sets);
  final int? d1 = _positive(shown.durationSec);
  final int? d0 = _positive(planned.durationSec);
  final int? r1 = _positive(shown.reps);
  final int? r0 = _positive(planned.reps);
  if (s1 == s0 && d1 == d0 && r1 == r0) return null;

  String per(PlanItem i) {
    final int? sec = _positive(i.durationSec);
    if (sec != null) {
      return (sec >= 60 && sec % 60 == 0)
          ? S.amountMinutes(sec ~/ 60)
          : S.amountSeconds(sec);
    }
    return S.amountReps(_positive(i.reps) ?? 0);
  }

  String number(String amount) => amount.split(' ').first;
  String unit(String amount) {
    final List<String> parts = amount.split(' ');
    return parts.length > 1 ? parts.sublist(1).join(' ') : '';
  }

  if (s1 != s0 && s1 != null && s0 != null) {
    final bool hasPer = d0 != null || r0 != null;
    final String a = hasPer ? '$s1 × ${number(per(shown))}' : '$s1';
    final String b = hasPer ? '$s0 × ${number(per(planned))}' : '$s0';
    return ShortenedInfo.shortened(
      amountText: hasPer
          ? S.shortAmount(a, b)
          : S.shortAmount(a, S.amountSets(s0)),
      detailText: S.shortDetail('$s1', '$s0', S.shortUnitSets),
    );
  }
  if (d1 != d0 || r1 != r0) {
    final String a = per(shown);
    final String b = per(planned);
    final bool sameUnit = unit(a) == unit(b);
    return ShortenedInfo.shortened(
      amountText: sameUnit ? S.shortAmount(number(a), b) : S.shortAmount(a, b),
      detailText: sameUnit
          ? S.shortDetail(number(a), number(b), unit(b))
          : S.shortDetail(a, b, ''),
    );
  }
  return null;
}
