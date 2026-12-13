// Ton und Vibration der Session (Brief E-V3-8, 9.1): Systemklang und Haptik.
// Fehlt die Plattform (Tests, Web), bleibt es still; alles Wesentliche steht
// zusätzlich als Text und Ansage da (Plan A13).
import 'package:flutter/services.dart';

import '../../logic/session_cues.dart';

class SystemCueOutput implements CueOutput {
  const SystemCueOutput();

  @override
  void playSound(SessionCue cue) {
    try {
      SystemSound.play(SystemSoundType.alert).catchError((Object _) {});
    } catch (_) {
      // Kein Ton auf diesem Gerät.
    }
  }

  @override
  void vibrate(SessionCue cue) {
    try {
      final Future<void> done = switch (cue) {
        SessionCue.tenSecondsLeft => HapticFeedback.lightImpact(),
        SessionCue.timerEnd => HapticFeedback.mediumImpact(),
        SessionCue.exerciseDone => HapticFeedback.heavyImpact(),
      };
      done.catchError((Object _) {});
    } catch (_) {
      // Keine Haptik auf diesem Gerät.
    }
  }
}
