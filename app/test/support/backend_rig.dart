// Gemeinsamer Aufbau für Tests des Backend-Modus (F2-4a1): die echte
// Verdrahtung (`buildProductionBackend`) mit `FakePatientBackend`, einem
// Schlüssel-Wert-Speicher im Arbeitsspeicher und dem Standard-Rahmenwerk.
import 'package:curaone/data/account_repository.dart';
import 'package:curaone/data/key_value_store.dart';
import 'package:curaone/dev/fake_backend.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/session_cues.dart';
import 'package:curaone/main.dart';
import 'package:curaone/state/app_controller.dart';
import 'package:curaone/state/backend_session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_clock.dart';
import 'framework_builders.dart';

const BackendFailure netFail = BackendFailure(FailureKind.unreachable);

/// Schlüssel-Wert-Speicher im Arbeitsspeicher, der für einzelne Schlüssel
/// beim Entfernen bzw. Schreiben scheitern kann.
class TestKeyValueStore extends MemoryKeyValueStore {
  /// `remove` dieses Schlüssels wirft.
  String? failRemoveKey;

  /// `write` dieses Schlüssels wirft.
  String? failWriteKey;

  /// `read` dieses Schlüssels wirft.
  String? failReadKey;

  @override
  Future<String?> read(String key) async {
    if (key == failReadKey) throw StateError('read $key');
    return super.read(key);
  }

  @override
  Future<void> write(String key, String value) async {
    if (key == failWriteKey) throw StateError('write $key');
    return super.write(key, value);
  }

  @override
  Future<void> remove(String key) async {
    if (key == failRemoveKey) throw StateError('remove $key');
    return super.remove(key);
  }
}

/// Ein Gerät: Backend, Speicher und die echte Verdrahtung. [restart] baut die
/// Verdrahtung über dieselben Speicher neu (App-Neustart).
class Rig {
  Rig({this.fw, this.cueOutput}) {
    backend = FakePatientBackend(
      framework: fw ?? sampleFramework(),
      patientId: kPatientId,
    );
    app = _build();
  }

  final Framework? fw;

  /// Ton/Vibration-Attrappe der Session (Standard: Systemausgabe).
  final CueOutput? cueOutput;
  final TestKeyValueStore kv = TestKeyValueStore();
  final FakeClock clock = FakeClock(DateTime(2026, 10, 7, 12));
  late final FakePatientBackend backend;
  late ProductionBackend app;

  AppController get controller => app.controller;
  BackendSession get session => app.session;

  ProductionBackend _build() => buildProductionBackend(
    backend: backend,
    clock: clock.call,
    store: kv,
    cueOutput: cueOutput,
  );

  /// Neustart der App über dieselben Speicher.
  Future<void> restart() async {
    await controller.idle;
    app.session.dispose();
    app.controller.dispose();
    app = _build();
  }

  /// Start und Bindung an `patient-1` (erste Bindung, `ok`).
  Future<void> bind() async {
    expect(await session.start(), SessionStart.ready);
    final BindOutcome out = await session.redeem('ABCDE-FGHJK');
    expect(out.isBound, isTrue);
    // Ohne vermerkte Einwilligung zeigt der Start die Einwilligung (F2-4a2).
    await session.acceptConsent();
    await session.ensureFramework();
    await session.sender.drain();
  }

  void dispose() {
    app.session.dispose();
    app.controller.dispose();
  }
}
