// Gerät wie `backend_rig.dart`, zusätzlich mit dem Session-Speicher
// (`StoreSessionStore`) über denselben Schlüssel-Wert-Speicher und mit
// Ton/Vibration-Attrappe. Die Verdrahtung folgt `buildProductionBackend`;
// `lib/main.dart` reicht den Session-Speicher noch nicht durch (F2-5b2).
import 'package:curaone/backend/outbox_sender.dart';
import 'package:curaone/data/account_deleter.dart';
import 'package:curaone/data/account_repository.dart';
import 'package:curaone/data/data_eraser.dart';
import 'package:curaone/data/framework_cache.dart';
import 'package:curaone/data/framework_repository.dart';
import 'package:curaone/data/outbox_store.dart';
import 'package:curaone/data/prefs_state_store.dart';
import 'package:curaone/data/question_draft_store.dart';
import 'package:curaone/data/session_store.dart';
import 'package:curaone/dev/fake_backend.dart';
import 'package:curaone/logic/backend_failure.dart' show BindingLostCause;
import 'package:curaone/logic/display_settings.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/manny_text_source.dart';
import 'package:curaone/logic/session_cues.dart';
import 'package:curaone/state/app_controller.dart';
import 'package:curaone/state/backend_session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'backend_rig.dart' show TestKeyValueStore;
import 'fake_clock.dart';
import 'framework_builders.dart';

class FakeCueOutput implements CueOutput {
  final List<SessionCue> sounds = <SessionCue>[];
  final List<SessionCue> vibrations = <SessionCue>[];

  @override
  void playSound(SessionCue cue) => sounds.add(cue);

  @override
  void vibrate(SessionCue cue) => vibrations.add(cue);
}

class SessionRig {
  SessionRig({Framework? fw, DateTime? now})
    : clock = FakeClock(now ?? DateTime(2026, 10, 7, 12)) {
    backend = FakePatientBackend(
      framework: fw ?? sampleFramework(),
      patientId: kPatientId,
    );
    _build();
  }

  final TestKeyValueStore kv = TestKeyValueStore();
  final FakeClock clock;
  final FakeCueOutput cueOutput = FakeCueOutput();
  DisplaySettings display = const DisplaySettings();
  late final FakePatientBackend backend;
  late AppController controller;
  late BackendSession session;

  void _build() {
    final PrefsStateStore stateStore = PrefsStateStore(clock: clock.call);
    final StoreOutboxStore outboxStore = StoreOutboxStore(kv);
    final StoreFrameworkCache cache = StoreFrameworkCache(kv);
    final StoreSessionStore sessions = StoreSessionStore(kv);
    final StoreQuestionDraftStore drafts = StoreQuestionDraftStore(kv);
    final List<DataEraser> erasers = <DataEraser>[
      stateStore,
      cache,
      outboxStore,
      sessions,
      drafts,
    ];
    late final BackendSession s;
    final OutboxSender sender = OutboxSender(
      store: outboxStore,
      backend: backend,
      onBindingLost: (BindingLostCause cause) => s.onSenderBindingLost(cause),
      onRetryLater: (Duration after) => s.armRetry(after),
    );
    controller = AppController(
      clock: clock.call,
      store: stateStore,
      mannyText: const PlaceholderMannyTextSource(),
      erasers: erasers,
      backendDeletion: () => s.deleteEverything(),
    );
    s = BackendSession(
      backend: backend,
      controller: controller,
      sender: sender,
      frameworks: BackendFrameworkRepository(
        backend: backend,
        cache: cache,
        clock: clock.call,
      ),
      deleter: AccountDeleter(
        backend: backend,
        sender: sender,
        marker: StoreDeletionMarkerStore(kv),
        localErasers: erasers,
      ),
      accounts: AccountRepository(
        backend: backend,
        sender: sender,
        clock: clock.call,
      ),
      clock: clock.call,
      sessionStore: sessions,
      questionDraftStore: drafts,
      cues: SessionCues(output: cueOutput, settings: () => display),
    );
    session = s;
  }

  /// Neustart der App über dieselben Speicher.
  Future<void> restart() async {
    await controller.idle;
    session.dispose();
    controller.dispose();
    _build();
  }

  Future<void> bind() async {
    expect(await session.start(), SessionStart.ready);
    final BindOutcome out = await session.redeem('ABCDE-FGHJK');
    expect(out.isBound, isTrue);
    await session.acceptConsent();
    await session.ensureFramework();
    await session.sender.drain();
  }

  void dispose() {
    session.dispose();
    controller.dispose();
  }
}
