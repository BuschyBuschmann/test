// Backend-Modus der Prüfumgebung (F2-4b1-7): dieselbe Verdrahtung wie
// `buildProductionBackend` (`lib/main.dart`), aber über Speichern im
// Arbeitsspeicher und einem `FakePatientBackend`. So laufen Szenarien mit
// gebundenem Patienten (`sk-*`) durch dieselbe Sitzung, dieselben Quellen und
// dieselbe `HomeShell` wie das Gerät, ohne Plattformspeicher und Netz.
//
// Der Start entspricht dem Neustart eines gebundenen Geräts: Konto und
// Einwilligung stehen im Zustand, die Sitzung lädt den Plan (frisch oder, bei
// [BoundSeed.stale], aus dem Zwischenspeicher bei unerreichbarem Server).
import 'dart:async';

import '../backend/outbox_sender.dart';
import '../data/account_deleter.dart';
import '../data/account_repository.dart';
import '../data/data_eraser.dart';
import '../data/framework_cache.dart';
import '../data/framework_repository.dart';
import '../data/key_value_store.dart';
import '../data/outbox_store.dart';
import '../logic/app_state.dart';
import '../logic/backend_failure.dart';
import '../logic/clock.dart';
import '../logic/manny_text_source.dart';
import '../logic/outbox.dart';
import '../state/app_controller.dart';
import '../state/backend_session.dart';
import '../state/session_sources.dart';
import '../ui/path/path_source.dart';
import '../ui/today/today_source.dart';
import 'fake_backend.dart';
import 'preview_stores.dart';
import 'scenario_core.dart';

/// Konto der Szenarien (Patienten-ID des Fake-Backends).
const String kPreviewPatientId = '11111111-1111-4111-8111-111111111111';

/// Zustand eines gebundenen Geräts: Konto und Einwilligung gesetzt, übrige
/// Felder aus [base] (Pfad, Streak).
AppState boundState(AppState base, DateTime now) => base.copyWith(
  account: AccountState(
    patientId: kPreviewPatientId,
    boundAt: now.toUtc().subtract(const Duration(days: 60)),
  ),
  consent: ConsentState(
    acceptedAt: now.toUtc(),
    version: ConsentState.kVersion,
  ),
);

/// Sitzung, Quellen und Startfunktion eines gebundenen App-Szenarios.
class PreviewBackendStack {
  PreviewBackendStack._({
    required this.controller,
    required this.session,
    required this.startup,
  });

  factory PreviewBackendStack.create({
    required Clock clock,
    required MemoryStateStore store,
    required BoundSeed seed,
  }) {
    final FakePatientBackend backend = FakePatientBackend(
      framework: seed.framework,
      patientId: kPreviewPatientId,
    );
    if (seed.rejectFirstSend) {
      // Ein Eintrag scheitert beim Server (A10); danach, mit [holdRetry],
      // hängt jeder weitere Versuch.
      backend.scriptedFailures.add(
        const BackendFailure(
          FailureKind.rejected,
          sqlState: '22023',
          message: 'invalid_local_day',
        ),
      );
      if (seed.holdRetry) {
        bool failed = false;
        backend.onSend = (OutboxEntry _) async {
          if (failed) await Completer<void>().future;
          failed = backend.scriptedFailures.isNotEmpty || failed;
        };
      }
    }
    final MemoryKeyValueStore kv = MemoryKeyValueStore();
    final StoreOutboxStore outboxStore = StoreOutboxStore(kv);
    final StoreFrameworkCache cache = StoreFrameworkCache(kv);
    final List<DataEraser> erasers = <DataEraser>[store, cache, outboxStore];

    late final BackendSession session;
    final OutboxSender sender = OutboxSender(
      store: outboxStore,
      backend: backend,
      onBindingLost: (BindingLostCause cause) =>
          session.onSenderBindingLost(cause),
      onRetryLater: (Duration after) => session.armRetry(after),
    );
    final AppController controller = AppController(
      clock: clock,
      store: store,
      mannyText: const PlaceholderMannyTextSource(),
      erasers: erasers,
      backendDeletion: () => session.deleteEverything(),
    );
    session = BackendSession(
      backend: backend,
      controller: controller,
      sender: sender,
      frameworks: BackendFrameworkRepository(
        backend: backend,
        cache: cache,
        clock: clock,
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
        clock: clock,
      ),
      clock: clock,
    );

    Future<void> startup(AppController _) async {
      if (seed.stale) {
        // Ein früherer Stand liegt im Zwischenspeicher, der Server antwortet
        // nicht: der Plan erscheint mit „Nicht aktuell“.
        await cache.write(
          seed.framework,
          clock().subtract(const Duration(hours: 3)),
        );
        backend.fetchFrameworkError = const BackendFailure(
          FailureKind.unreachable,
        );
      }
      await session.start();
      try {
        await session.ensureFramework();
      } on Object {
        // Der Fehlerzustand gehört dem Szenario (hier nicht vorgesehen).
      }
    }

    return PreviewBackendStack._(
      controller: controller,
      session: session,
      startup: startup,
    );
  }

  final AppController controller;
  final BackendSession session;
  final Future<void> Function(AppController) startup;

  PathSource get pathSource => SessionPathSource(session);
  TodaySource get todaySource => SessionTodaySource(session);

  void dispose() {
    session.dispose();
    controller.dispose();
  }
}
