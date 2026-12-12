// Ton und Vibration der geführten Session (Plan F2-5, Abschnitt 3; 8.5, O-37,
// A13). Reine Dart-Logik (KONVENTIONEN 3): Die Schnittstelle [CueOutput] setzt
// die Oberfläche mit `SystemSound`/`HapticFeedback` um (`lib/ui/session/`,
// F2-5b2); Tests nutzen eine Attrappe, die Aufrufe zählt.
//
// Die Einstellungen (`DisplaySettings.sound`/`vibration`) werden bei **jedem**
// Signal neu gelesen: Ausschalten wirkt sofort, ohne Neustart der Session. Ton
// und Vibration sind nie die einzige Information; die Anzeige zeigt dasselbe
// als Text (Plan A6).
import 'display_settings.dart';
import 'session_machine.dart' show SessionCue;

export 'session_machine.dart' show SessionCue;

/// Ausgabe der Signale (Umsetzung in der Oberfläche).
abstract interface class CueOutput {
  void playSound(SessionCue cue);

  void vibrate(SessionCue cue);
}

class SessionCues {
  SessionCues({required this.output, required this.settings});

  final CueOutput output;

  /// Liefert die aktuellen Darstellungs-Einstellungen.
  final DisplaySettings Function() settings;

  /// Gibt [cue] nach den aktuellen Einstellungen aus (aus: kein Aufruf).
  void emit(SessionCue cue) {
    final DisplaySettings s = settings();
    if (s.sound) output.playSound(cue);
    if (s.vibration) output.vibrate(cue);
  }

  void emitAll(Iterable<SessionCue> cues) {
    for (final SessionCue c in cues) {
      emit(c);
    }
  }
}
