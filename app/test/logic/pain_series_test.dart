import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/pain_series.dart';
import 'package:flutter_test/flutter_test.dart';

PainPoint p(LocalDay d, int v) => PainPoint(day: d, pain: v);

void main() {
  const LocalDay today = LocalDay(2026, 12, 21);

  test('30 Kalendertage bis heute, Lücken sind null und nie 0', () {
    final PainSeries s = PainSeries.lastDays(<PainPoint>[
      p(today, 3),
      p(today.addDays(-1), 5),
      p(today.addDays(-19), 7),
    ], today);
    expect(s.totalDays, 30);
    expect(s.from, today.addDays(-29));
    expect(s.to, today);
    expect(s.slots.first.day, today.addDays(-29));
    expect(s.slots.last.day, today);
    expect(s.kind, PainSeriesKind.withValues);
    expect(s.daysWithValue, 3);
    expect(s.slots[28].pain, 5);
    expect(s.slots[27].pain, isNull);
    expect(s.slots.where((PainSlot x) => x.pain == 0), isEmpty);
  });

  test('Eckwerte: zuletzt, davor, höchster Wert (später bei Gleichstand)', () {
    final PainSummary m = PainSeries.lastDays(<PainPoint>[
      p(today, 3),
      p(today.addDays(-1), 5),
      p(today.addDays(-19), 7),
      p(today.addDays(-5), 7),
    ], today).summary;
    expect(m.latest!.pain, 3);
    expect(m.latestIsToday, isTrue);
    expect(m.previous!.pain, 5);
    expect(m.previous!.day, today.addDays(-1));
    expect(m.highest!.pain, 7);
    expect(m.highest!.day, today.addDays(-5));
    expect(m.first!.day, today.addDays(-19));
  });

  test('letzter Wert nicht von heute', () {
    final PainSummary m = PainSeries.lastDays(<PainPoint>[
      p(today.addDays(-2), 4),
    ], today).summary;
    expect(m.latestIsToday, isFalse);
    expect(m.previous, isNull);
  });

  test('Leerzustände: noch nie und nicht im Zeitraum', () {
    final PainSeries never = PainSeries.lastDays(const <PainPoint>[], today);
    expect(never.kind, PainSeriesKind.noneEver);
    expect(never.summary.latest, isNull);
    expect(never.slots.length, 30);
    final PainSeries old = PainSeries.lastDays(<PainPoint>[
      p(today.addDays(-30), 6),
    ], today);
    expect(old.kind, PainSeriesKind.noneInRange);
    expect(old.daysWithValue, 0);
  });

  test('Fenstergrenzen: Tag -29 drin, -30 und Zukunft draußen', () {
    final PainSeries s = PainSeries.lastDays(<PainPoint>[
      p(today.addDays(-29), 1),
      p(today.addDays(-30), 2),
      p(today.addDays(1), 9),
    ], today);
    expect(s.valueSlots.map((PainSlot x) => x.pain), <int?>[1]);
  });

  test('mehrere Punkte am Tag: höchster Wert', () {
    final PainSeries s = PainSeries.lastDays(<PainPoint>[
      p(today, 2),
      p(today, 6),
    ], today);
    expect(s.slots.last.pain, 6);
  });

  test('Reihe über Monats- und Jahreswechsel', () {
    final PainSeries s = PainSeries.build(
      <PainPoint>[p(const LocalDay(2027, 1, 1), 4)],
      from: const LocalDay(2026, 12, 30),
      to: const LocalDay(2027, 1, 2),
    );
    expect(s.totalDays, 4);
    expect(s.slots[2].pain, 4);
    expect(s.slots[0].day, const LocalDay(2026, 12, 30));
  });

  test('to vor from ist leer', () {
    final PainSeries s = PainSeries.build(
      <PainPoint>[p(today, 1)],
      from: today,
      to: today.addDays(-1),
    );
    expect(s.slots, isEmpty);
    expect(s.kind, PainSeriesKind.noneInRange);
  });

  test('Wochenblöcke mit höchstem Wert, letzter Block kürzer', () {
    final LocalDay from = today.addDays(-9);
    final PainSeries s = PainSeries.build(
      <PainPoint>[p(from, 2), p(from.addDays(3), 8), p(from.addDays(8), 1)],
      from: from,
      to: today,
    );
    final List<PainWeek> w = s.weekly();
    expect(w.length, 2);
    expect(w[0].maxPain, 8);
    expect(w[0].maxDay, from.addDays(3));
    expect(w[0].to, from.addDays(6));
    expect(w[1].from, from.addDays(7));
    expect(w[1].to, today);
    expect(w[1].maxPain, 1);
  });

  test('Zeile der Sicht, Wertebereich, kein Gesundheitswert im Text', () {
    final PainPoint x = PainPoint.fromViewRow(<String, Object?>{
      'local_day': '2026-12-20',
      'pain': 7,
    });
    expect(x.day, const LocalDay(2026, 12, 20));
    expect(x.toString(), isNot(contains('7')));
    expect(
      () => PainPoint.fromViewRow(<String, Object?>{
        'local_day': '2026-12-20',
        'pain': 11,
      }),
      throwsA(isA<Object>()),
    );
  });
}
