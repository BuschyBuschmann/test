// Umfangstexte der Übungsliste: Zahl und Einheit sind durch ein geschütztes
// Leerzeichen verbunden, „s“ und „Wdh.“ stehen nie allein in einer Zeile.
import 'package:curaone/l10n/strings_physio_de.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const String nb = '\u00A0';

  test('Zahl und Einheit hängen am geschützten Leerzeichen', () {
    expect(SP.setsTimesReps(3, 12), '3 × 12${nb}Wdh.');
    expect(SP.setsTimesSeconds(2, 30), '2 × 30${nb}s');
    expect(SP.repsOnly(8), '8${nb}Wdh.');
    expect(SP.secondsEach(45), '45${nb}s je Satz');
    expect(SP.pauseSeconds(60), 'Pause 60${nb}s');
  });

  test('für den Screenreader bleibt es ein gewöhnlicher Wortabstand', () {
    final String line = SP.pauseSeconds(60).replaceAll(nb, ' ');
    expect(line, 'Pause 60 s');
    expect(line.contains(nb), isFalse);
  });
}
