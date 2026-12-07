// Größen des Labels mit ↷ für die Layout-Tests (F2-4b1-K): je Textskala
// (1,0 und 1,3) die Einträge „Phase N ausgelassen“ und „Phase N teilweise
// erledigt“ als (Breite, Höhe in zwei Zeilen, Höhe einer Zeile). Die Werte
// stehen mit Aufschlag über der Messung mit den echten Fonts
// (`MapLabel.measureSkipped`); der Test „Messung ≤ Konstante“ in
// `skipped_path_test.dart` hält sie daran fest.
const List<(double, List<(double, double, double)>)> kSkippedLabelSizes =
    <(double, List<(double, double, double)>)>[
      (1.0, <(double, double, double)>[(172, 54, 32), (172, 54, 32)]),
      (1.3, <(double, double, double)>[(172, 66, 38), (196, 66, 38)]),
    ];
