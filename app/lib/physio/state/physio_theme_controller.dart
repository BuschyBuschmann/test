// Thema des Physio-Bereichs (Nutzerentscheidung zu Brief E-V3-10, offene
// Entscheidung 3: Umschalter System · Hell · Dunkel im Konto). Gespeichert
// wird nur die Wahl, unter einem eigenen Schlüssel außerhalb der
// Patienten-Schlüssel (`curaone.*`); keine Patienten- oder Plandaten (A14).
// Lesen ist tolerant (System bei allem Unbrauchbaren), ein Schreibfehler gilt
// nur für die laufende Sitzung.
import 'package:flutter/foundation.dart';

import '../../data/key_value_store.dart';
import '../../logic/display_settings.dart' show ThemeChoice;

/// Speicherschlüssel der Wahl.
const String kPhysioThemeKey = 'physio.theme.v1';

class PhysioThemeController extends ChangeNotifier {
  PhysioThemeController({this.store});

  /// `null` = nur im Arbeitsspeicher.
  final KeyValueStore? store;
  ThemeChoice _choice = ThemeChoice.system;

  ThemeChoice get choice => _choice;

  Future<void> load() async {
    final KeyValueStore? s = store;
    if (s == null) return;
    try {
      final ThemeChoice read = ThemeChoice.fromJsonName(
        await s.read(kPhysioThemeKey),
      );
      if (read != _choice) {
        _choice = read;
        notifyListeners();
      }
    } on Object {
      // Unlesbar oder kein Speicher: System.
    }
  }

  Future<void> set(ThemeChoice choice) async {
    if (choice == _choice) return;
    _choice = choice;
    notifyListeners();
    try {
      await store?.write(kPhysioThemeKey, choice.name);
    } on Object {
      // Gilt dann bis zum Ende der Sitzung.
    }
  }
}
