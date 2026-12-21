// Verdrahtung der Session in `buildProductionBackend` (F2-5b2): Speicher,
// Löscher und Ton/Vibration kommen aus der Produktion, nicht aus dem Test.
import 'package:curaone/data/checkup_store.dart';
import 'package:curaone/data/key_value_store.dart';
import 'package:curaone/data/session_store.dart';
import 'package:curaone/dev/fake_backend.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:curaone/logic/session_machine.dart';
import 'package:curaone/main.dart';
import 'package:curaone/state/backend_session.dart';
import 'package:curaone/state/display_controller.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/backend_rig.dart';
import '../support/fake_clock.dart';
import '../support/framework_builders.dart';
import '../support/session_rig.dart' show FakeCueOutput;

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('Session-Speicher und Signale sind verdrahtet', () async {
    final FakeCueOutput out = FakeCueOutput();
    final Rig r = Rig(cueOutput: out);
    addTearDown(r.dispose);
    await r.bind();
    await r.controller.idle;
    expect(r.session.sessionStore, isA<StoreSessionStore>());
    // Tages-Check-up (F2-6b2): Plattformspeicher, mit „Alles löschen“.
    expect(r.session.checkupStore, isA<StoreCheckupStore>());
    expect(r.session.cues, isNotNull);
    expect(await r.session.startSession(), PlanWrite.applied);
    // Packliste (Material „Band“) → erste Übung: skippen, bis die Zeitübung
    // abläuft, löst `timerEnd` über die Produktions-Cues aus.
    await r.session.sessionEvent(SessionEvent.start);
    await r.session.sessionEvent(SessionEvent.skipExercise);
    await r.session.sessionEvent(SessionEvent.startTimer);
    r.clock.advance(const Duration(seconds: 31));
    await r.session.sessionEvent(SessionEvent.tick);
    expect(out.sounds, contains(SessionCue.timerEnd));
    expect(out.vibrations, contains(SessionCue.timerEnd));
  });

  test('Aus in der Darstellung: kein Aufruf, an: Aufruf', () async {
    final FakeCueOutput out = FakeCueOutput();
    final DisplayController display = DisplayController(
      initial: const DisplaySettings(sound: false, vibration: false),
    );
    final FakeClock clock = FakeClock(DateTime(2026, 10, 7, 12));
    final FakePatientBackend backend = FakePatientBackend(
      framework: sampleFramework(),
      patientId: kPatientId,
    );
    final ProductionBackend app = buildProductionBackend(
      backend: backend,
      clock: clock.call,
      store: MemoryKeyValueStore(),
      display: display,
      cueOutput: out,
    );
    addTearDown(() {
      app.session.dispose();
      app.controller.dispose();
    });
    final BackendSession s = app.session;
    await s.start();
    await s.redeem('ABCDE-FGHJK');
    await s.acceptConsent();
    await s.ensureFramework();
    await app.controller.idle;
    await s.startSession();
    await s.sessionEvent(SessionEvent.start);
    await s.sessionEvent(SessionEvent.skipExercise);
    await s.sessionEvent(SessionEvent.startTimer);
    clock.advance(const Duration(seconds: 31));
    await s.sessionEvent(SessionEvent.tick);
    expect(out.sounds, isEmpty);
    expect(out.vibrations, isEmpty);
    // Einschalten wirkt sofort (die Einstellung wird bei jedem Signal gelesen).
    display.setSound(true);
    await s.sessionEvent(SessionEvent.skipRest);
    await s.sessionEvent(SessionEvent.startTimer);
    clock.advance(const Duration(seconds: 31));
    await s.sessionEvent(SessionEvent.tick);
    expect(out.sounds, contains(SessionCue.exerciseDone));
    expect(out.vibrations, isEmpty);
  });

  test('„Alles löschen“ räumt auch den Session-Speicher', () async {
    final Rig r = Rig();
    addTearDown(r.dispose);
    await r.bind();
    await r.controller.idle;
    await r.session.startSession();
    expect(await r.kv.read('curaone.session.v1'), isNotNull);
    await r.session.deleteEverything();
    expect(await r.kv.read('curaone.session.v1'), isNull);
  });
}
