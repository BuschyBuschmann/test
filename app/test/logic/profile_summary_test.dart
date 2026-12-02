// Kennzahlen für Kopf-Karte und Profil (Brief 7.1, 7.6; F2-R3).
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/path_generator.dart';
import 'package:curaone/logic/profile_summary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('nameInitial: erster Buchstabe groß, leer bleibt leer', () {
    expect(nameInitial('jakob'), 'J');
    expect(nameInitial('  Änne '), 'Ä');
    expect(nameInitial(''), '');
    expect(nameInitial('   '), '');
  });

  test('dayInPathWeek: Tag 1 bis 7 der Pfadwoche, Randfälle', () {
    const LocalDay injury = LocalDay(2026, 9, 3);
    expect(dayInPathWeek(injury, injury), 1);
    expect(dayInPathWeek(injury, injury.addDays(6)), 7);
    expect(dayInPathWeek(injury, injury.addDays(7)), 1);
    expect(dayInPathWeek(injury, injury.addDays(30)), 3);
    expect(dayInPathWeek(injury, injury.addDays(-5)), 1, reason: 'Zukunft');
    expect(dayInPathWeek(null, injury), 1);
    expect(dayInPathWeek(injury, injury.addDays(kPathWeeks * 7)), 7);
    expect(dayInPathWeek(injury, injury.addDays(400)), 7);
  });

  test('trainingDaysDone: zählt erledigte Trainingstage, keine Ziele', () {
    const LocalDay injury = LocalDay(2026, 9, 3);
    final PathProgress week1 = computePathProgress(
      injuryDate: injury,
      today: injury,
      completedUnitIds: const <String>[],
    );
    expect(trainingDaysDone(week1), 0);
    final PathProgress week5 = computePathProgress(
      injuryDate: injury,
      today: injury.addDays(30),
      completedUnitIds: const <String>['w5-d1'],
    );
    // Wochen 1 bis 4 je 3 Trainingstage plus w5-d1.
    expect(trainingDaysDone(week5), 13);
  });
}
