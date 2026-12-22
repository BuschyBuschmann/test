// Schmerzverlauf (F2-8, Brief 7, Kachel 3 und Historie): ein Platz je
// Kalendertag, Tage ohne Check-up sind eine Lücke und nie 0. Die Grenzen der
// Reihe setzt der Aufrufer (30 Tage bis heute; Historie: Beginn bis Abschluss
// bzw. heute). Quelle ist `v_pain_trend`; das Fenster setzt die App (Plan
// F2-8, 1.6). Keine Texte, Uhr nur als Parameter. Reine Dart-Logik.
import 'clock.dart';
import 'json_support.dart';

/// Tage der Kachel „Schmerz, letzte 30 Tage“ (heute eingeschlossen).
const int kPainWindowDays = 30;

/// Schmerzwert 0 bis 10 eines Check-up-Tages.
class PainPoint {
  const PainPoint({required this.day, required this.pain});

  /// Eine Zeile von `v_pain_trend` (`local_day`, `pain`).
  factory PainPoint.fromViewRow(Json j) => PainPoint(
    day: reqDay(j, 'local_day'),
    pain: inRange(reqInt(j, 'pain'), 0, 10, 'pain'),
  );

  final LocalDay day;
  final int pain;

  // Gesundheitsdaten: nicht im Text ausgeben.
  @override
  String toString() => 'PainPoint';
}

/// Ein Tag der Reihe; [pain] ist `null` ohne Check-up (Lücke).
class PainSlot {
  const PainSlot({required this.day, this.pain});

  final LocalDay day;
  final int? pain;

  bool get hasValue => pain != null;
}

/// Wochenblock für lange Zeiträume (Historie über 60 Tage): höchster Wert.
class PainWeek {
  const PainWeek({
    required this.from,
    required this.to,
    this.maxPain,
    this.maxDay,
  });

  final LocalDay from;
  final LocalDay to;
  final int? maxPain;
  final LocalDay? maxDay;
}

enum PainSeriesKind {
  /// Es gibt Werte im Zeitraum.
  withValues,

  /// Es gibt Werte, aber keine im Zeitraum („Kein Check-up in den letzten
  /// 30 Tagen“).
  noneInRange,

  /// Es gibt überhaupt keinen Wert („Noch kein Check-up“).
  noneEver,
}

class PainSeries {
  const PainSeries._({
    required this.kind,
    required this.from,
    required this.to,
    required this.slots,
  });

  /// Baut die Reihe von [from] bis [to] (beide eingeschlossen). Punkte
  /// außerhalb, auch in der Zukunft, zählen nicht in die Reihe, wohl aber für
  /// [kind] (Unterschied „noch nie“ und „nicht im Zeitraum“). Mehrere Punkte
  /// am selben Tag (kommt nicht vor): der höchste Wert gilt. Ist [to] vor
  /// [from], ist die Reihe leer.
  factory PainSeries.build(
    Iterable<PainPoint> points, {
    required LocalDay from,
    required LocalDay to,
  }) {
    final Map<LocalDay, int> byDay = <LocalDay, int>{};
    bool any = false;
    for (final PainPoint p in points) {
      any = true;
      final int? old = byDay[p.day];
      if (old == null || p.pain > old) byDay[p.day] = p.pain;
    }
    final int count = from.daysUntil(to) + 1;
    final List<PainSlot> slots = <PainSlot>[
      for (int i = 0; i < count; i++)
        PainSlot(day: from.addDays(i), pain: byDay[from.addDays(i)]),
    ];
    final bool inRange = slots.any((PainSlot s) => s.hasValue);
    return PainSeries._(
      kind: inRange
          ? PainSeriesKind.withValues
          : any
          ? PainSeriesKind.noneInRange
          : PainSeriesKind.noneEver,
      from: from,
      to: to,
      slots: List<PainSlot>.unmodifiable(slots),
    );
  }

  /// Die 30 Kalendertage bis einschließlich [today].
  factory PainSeries.lastDays(
    Iterable<PainPoint> points,
    LocalDay today, {
    int days = kPainWindowDays,
  }) => PainSeries.build(points, from: today.addDays(1 - days), to: today);

  final PainSeriesKind kind;
  final LocalDay from;
  final LocalDay to;

  /// Ein Platz je Tag, älteste zuerst.
  final List<PainSlot> slots;

  /// Tage mit Wert, älteste zuerst.
  List<PainSlot> get valueSlots => <PainSlot>[
    for (final PainSlot s in slots)
      if (s.hasValue) s,
  ];

  int get totalDays => slots.length;
  int get daysWithValue => valueSlots.length;

  /// Kernwert der Kachel und Verlauf („Zuerst 7, zuletzt 3, höchster Wert 8“).
  PainSummary get summary => PainSummary._of(this);

  /// Wochenblöcke ab [from] (je 7 Tage, der letzte kürzer) mit dem höchsten
  /// Wert; bei gleichem Wert zählt der spätere Tag.
  List<PainWeek> weekly() {
    final List<PainWeek> out = <PainWeek>[];
    for (int i = 0; i < slots.length; i += 7) {
      final int end = i + 7 < slots.length ? i + 7 : slots.length;
      int? max;
      LocalDay? maxDay;
      for (int k = i; k < end; k++) {
        final int? v = slots[k].pain;
        if (v != null && (max == null || v >= max)) {
          max = v;
          maxDay = slots[k].day;
        }
      }
      out.add(
        PainWeek(
          from: slots[i].day,
          to: slots[end - 1].day,
          maxPain: max,
          maxDay: maxDay,
        ),
      );
    }
    return out;
  }
}

/// Eckwerte einer [PainSeries]; alle `null` ohne Werte.
class PainSummary {
  const PainSummary._({
    this.first,
    this.latest,
    this.previous,
    this.highest,
    required this.latestIsToday,
  });

  factory PainSummary._of(PainSeries series) {
    final List<PainSlot> v = series.valueSlots;
    if (v.isEmpty) return const PainSummary._(latestIsToday: false);
    PainSlot high = v.first;
    for (final PainSlot s in v) {
      // Bei Gleichstand zählt der spätere Tag.
      if (s.pain! >= high.pain!) high = s;
    }
    return PainSummary._(
      first: v.first,
      latest: v.last,
      previous: v.length >= 2 ? v[v.length - 2] : null,
      highest: high,
      latestIsToday: v.last.day == series.to,
    );
  }

  /// Ältester und jüngster Wert („zuerst“, „zuletzt“).
  final PainSlot? first;
  final PainSlot? latest;

  /// Wert davor („Davor 5 am 20. Dez.“).
  final PainSlot? previous;

  /// Höchster Wert („Höchster Wert 7 am 2. Dez.“).
  final PainSlot? highest;

  /// Der jüngste Wert liegt am letzten Tag der Reihe („3 von 10 heute“).
  final bool latestIsToday;
}
