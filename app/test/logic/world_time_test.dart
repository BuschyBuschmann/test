// Himmelsphase (Design-Brief v3 3.7): Morgen 5–10, Mittag 10–17, Abend 17–21,
// Nacht 21–5 Uhr, **ohne Überblendung** (V3-8 hat die v2-Mischung entfernt).
// Reine Funktion, feste Uhr.
import 'package:curaone/logic/world_time.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime _at(int h, int m, [int s = 0]) => DateTime(2026, 10, 14, h, m, s);

void main() {
  group('Auswahl „Himmel“ und Uhr', () {
    test('Namen für den Speicher und Rückfall auf Automatisch', () {
      for (final WorldChoice c in WorldChoice.values) {
        expect(WorldChoice.fromJsonName(c.jsonName), c);
      }
      expect(WorldChoice.fromJsonName('nachmittag'), WorldChoice.automatic);
      expect(WorldChoice.fromJsonName(null), WorldChoice.automatic);
      expect(WorldChoice.fromJsonName(3), WorldChoice.automatic);
    });

    test('Phasenreihenfolge und Startstunden (Brief v3 3.7)', () {
      expect(kWorldPhaseOrder, <WorldPhase>[
        WorldPhase.morning,
        WorldPhase.midday,
        WorldPhase.evening,
        WorldPhase.night,
      ]);
      expect(kWorldPhaseStartHour.values.toList(), <int>[5, 10, 17, 21]);
    });

    test('es gibt keine Überblendung mehr (keine Mischung, kein Fenster)', () {
      // Eine Minute vor und nach jeder Grenze ist die Phase genau eine.
      for (final WorldPhase p in kWorldPhaseOrder) {
        final int h = kWorldPhaseStartHour[p]!;
        expect(skyPhaseAt(_at(h, 0)), p);
        expect(skyPhaseAt(_at(h, 14)), p);
      }
    });
  });

  group('Brief v3 3.7: Himmelsphase ohne Überblendung (skyPhaseAt)', () {
    WorldPhase at(int h, int m, [int sec = 0]) => skyPhaseAt(_at(h, m, sec));

    test('04:59 ist noch Nacht, 05:00 ist Morgen', () {
      expect(at(4, 59), WorldPhase.night);
      expect(at(4, 59, 59), WorldPhase.night);
      expect(at(5, 0), WorldPhase.morning);
    });

    test('Grenze 10 Uhr: 09:59 Morgen, 10:00 Mittag', () {
      expect(at(9, 59), WorldPhase.morning);
      expect(at(10, 0), WorldPhase.midday);
    });

    test('Grenze 17 Uhr: 16:59 Mittag, 17:00 Abend', () {
      expect(at(16, 59), WorldPhase.midday);
      expect(at(17, 0), WorldPhase.evening);
    });

    test('Grenze 21 Uhr: 20:59 Abend, 21:00 Nacht', () {
      expect(at(20, 59), WorldPhase.evening);
      expect(at(20, 59, 59), WorldPhase.evening);
      expect(at(21, 0), WorldPhase.night);
    });

    test('Mitternacht und Tagesende sind Nacht', () {
      expect(at(0, 0), WorldPhase.night);
      expect(at(23, 59), WorldPhase.night);
    });

    test(
      'keine Überblendung: in den alten Mischfenstern gilt die reine Phase',
      () {
        // v2 mischte von T − 15 min bis T + 15 min; der Himmel wechselt sofort.
        expect(at(9, 45), WorldPhase.morning);
        expect(at(10, 14), WorldPhase.midday);
        expect(at(16, 45), WorldPhase.midday);
        expect(at(17, 14), WorldPhase.evening);
        expect(at(20, 45), WorldPhase.evening);
        expect(at(21, 14), WorldPhase.night);
        expect(at(4, 45), WorldPhase.night);
        expect(at(5, 14), WorldPhase.morning);
      },
    );

    test('jede der 1440 Minuten gehört genau einer Phase und stimmt mit den '
        'Startstunden überein', () {
      for (int minute = 0; minute < 1440; minute++) {
        final WorldPhase phase = at(minute ~/ 60, minute % 60);
        final WorldPhase expected = minute < 5 * 60
            ? WorldPhase.night
            : minute < 10 * 60
            ? WorldPhase.morning
            : minute < 17 * 60
            ? WorldPhase.midday
            : minute < 21 * 60
            ? WorldPhase.evening
            : WorldPhase.night;
        expect(phase, expected, reason: 'Minute $minute');
      }
    });

    test(
      'resolveSkyPhase: fester Himmel bleibt, Automatisch folgt der Uhr',
      () {
        expect(
          resolveSkyPhase(WorldChoice.evening, _at(3, 0)),
          WorldPhase.evening,
        );
        expect(
          resolveSkyPhase(WorldChoice.night, _at(12, 0)),
          WorldPhase.night,
        );
        expect(
          resolveSkyPhase(WorldChoice.automatic, _at(12, 0)),
          WorldPhase.midday,
        );
        expect(
          resolveSkyPhase(WorldChoice.automatic, _at(21, 0)),
          WorldPhase.night,
        );
      },
    );

    test('WorldClock.skyPhaseFor nutzt die feste Uhr', () {
      final WorldClock clock = WorldClock(() => _at(17, 0));
      expect(clock.skyPhaseFor(WorldChoice.automatic), WorldPhase.evening);
      expect(clock.skyPhaseFor(WorldChoice.morning), WorldPhase.morning);
    });
  });
}
