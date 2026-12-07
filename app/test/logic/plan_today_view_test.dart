import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/plan_today_view.dart';
import 'package:flutter_test/flutter_test.dart';

PlanItem item({int? sets, int? reps, int? durationSec}) => PlanItem(
  id: 'i',
  phaseId: 'p',
  exerciseId: 'e',
  position: 1,
  sets: sets,
  reps: reps,
  durationSec: durationSec,
);

void main() {
  group('formatItemAmount', () {
    test('Sätze und Wiederholungen', () {
      expect(formatItemAmount(item(sets: 3, reps: 12)), '3 × 12 Wdh.');
    });
    test('nur Wiederholungen', () {
      expect(formatItemAmount(item(reps: 12)), '12 Wdh.');
    });
    test('Dauer je Satz in Sekunden', () {
      expect(formatItemAmount(item(sets: 3, durationSec: 30)), '3 × 30 Sek.');
      expect(formatItemAmount(item(durationSec: 45)), '45 Sek.');
    });
    test('glatte Minuten ab 60 s, sonst Sekunden', () {
      expect(formatItemAmount(item(durationSec: 120)), '2 Min');
      expect(formatItemAmount(item(sets: 2, durationSec: 60)), '2 × 1 Min');
      expect(formatItemAmount(item(durationSec: 90)), '90 Sek.');
    });
    test('Dauer hat Vorrang vor Wiederholungen (wie die Schätzung)', () {
      expect(
        formatItemAmount(item(sets: 2, reps: 10, durationSec: 30)),
        '2 × 30 Sek.',
      );
    });
    test('nur Sätze', () {
      expect(formatItemAmount(item(sets: 3)), '3 Sätze');
      expect(formatItemAmount(item(sets: 1)), '1 Satz');
    });
    test('ohne Angaben oder mit 0: leer', () {
      expect(formatItemAmount(item()), '');
      expect(formatItemAmount(item(sets: 0, reps: 0, durationSec: 0)), '');
    });
  });
}
