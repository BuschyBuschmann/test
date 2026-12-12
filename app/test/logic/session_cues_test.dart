// Ton und Vibration der Session (Plan F2-5, Abschnitt 3; L4-A6, A13):
// Einstellungen bei jedem Signal gelesen, aus = kein Aufruf.
import 'package:curaone/logic/display_settings.dart';
import 'package:curaone/logic/session_cues.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeCueOutput implements CueOutput {
  final List<SessionCue> sounds = <SessionCue>[];
  final List<SessionCue> vibrations = <SessionCue>[];

  @override
  void playSound(SessionCue cue) => sounds.add(cue);

  @override
  void vibrate(SessionCue cue) => vibrations.add(cue);
}

void main() {
  test('an: Ton und Vibration je Signal', () {
    final FakeCueOutput out = FakeCueOutput();
    final SessionCues cues = SessionCues(
      output: out,
      settings: () => const DisplaySettings(),
    );
    cues.emitAll(<SessionCue>[SessionCue.tenSecondsLeft, SessionCue.timerEnd]);
    expect(out.sounds, <SessionCue>[
      SessionCue.tenSecondsLeft,
      SessionCue.timerEnd,
    ]);
    expect(out.vibrations, out.sounds);
  });

  test('aus: keine Aufrufe; Umschalten wirkt beim nächsten Signal', () {
    final FakeCueOutput out = FakeCueOutput();
    DisplaySettings settings = const DisplaySettings(
      sound: false,
      vibration: false,
    );
    final SessionCues cues = SessionCues(output: out, settings: () => settings);
    cues.emit(SessionCue.exerciseDone);
    expect(out.sounds, isEmpty);
    expect(out.vibrations, isEmpty);
    settings = const DisplaySettings(sound: false);
    cues.emit(SessionCue.timerEnd);
    expect(out.sounds, isEmpty);
    expect(out.vibrations, <SessionCue>[SessionCue.timerEnd]);
    settings = const DisplaySettings(vibration: false);
    cues.emit(SessionCue.timerEnd);
    expect(out.sounds, <SessionCue>[SessionCue.timerEnd]);
    expect(out.vibrations.length, 1);
  });
}
