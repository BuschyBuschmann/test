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
import '../data/session_store.dart';
import '../logic/app_state.dart';
import '../logic/backend_failure.dart';
import '../logic/clock.dart';
import '../logic/framework.dart' show Framework, PatientQuestion;
import '../logic/manny_text_source.dart';
import '../logic/outbox.dart';
import '../logic/record_view.dart' show AppointmentDraft, DraftTime;
import '../state/app_controller.dart';
import '../state/backend_session.dart';
import '../state/session_sources.dart';
import '../ui/path/path_source.dart';
import '../ui/today/today_source.dart';
import 'fake_backend.dart';
import 'preview_stores.dart';
import 'scenario_core.dart';

/// Titel des Termins in der Warteschlange ([PendingAppointmentSeed]).
const String kPendingAppointmentTitle = 'Massage';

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

/// Sitzung der Prüfumgebung: wie die echte, mit zwei Dev-Schaltern für die
/// Akte (F2-4b3 B3-5). Das Start-Gate zeigt Home nur mit geladenem Plan; für
/// „Laden“ und „Fehler“ der Akte blendet [hideFramework] das Framework erst
/// **nach** dem Start aus (Home steht, die Akte sieht keinen Plan), und
/// [writeGateClosed] schließt das Schreibtor wie „Alles löschen“.
class PreviewSession extends BackendSession {
  PreviewSession({
    required super.backend,
    required super.controller,
    required super.sender,
    required super.frameworks,
    required super.deleter,
    required super.accounts,
    required super.clock,
    super.sessionStore,
  });

  /// Zustand, den die Akte sieht ([RecordSeedMode.ready]: der echte).
  RecordSeedMode hideFramework = RecordSeedMode.ready;

  /// Schreibtor zu (`canWrite` false).
  bool writeGateClosed = false;

  @override
  Framework? get framework =>
      hideFramework == RecordSeedMode.ready ? super.framework : null;

  @override
  FrameworkStatus get frameworkStatus => switch (hideFramework) {
    RecordSeedMode.ready => super.frameworkStatus,
    RecordSeedMode.loading => FrameworkStatus.loading,
    RecordSeedMode.error => FrameworkStatus.error,
  };

  @override
  bool get canWrite => !writeGateClosed && super.canWrite;
}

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
      // Die Uhr des Szenarios, nicht die echte: `created_at` einer Frage und
      // die Tagesgrenze der Check-ups bleiben so von der Prüfzeit unabhängig.
      serverNow: () => clock().toUtc(),
    );
    backend.imageFiles.addAll(seed.imageFiles);
    switch (seed.imageDownload) {
      case ImageDownloadSeed.normal:
        break;
      case ImageDownloadSeed.loading:
        // Das Bild kommt nie an: die Kachel zeigt dauerhaft „Laden“.
        backend.beforeDownload = (String _) => Completer<void>().future;
      case ImageDownloadSeed.failed:
        backend.downloadError = const BackendFailure(
          FailureKind.rejected,
          httpStatus: 404,
          message: 'storage_not_found',
        );
      case ImageDownloadSeed.offline:
        backend.downloadError = const BackendFailure(FailureKind.unreachable);
    }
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
    if (seed.pendingAppointment != PendingAppointmentSeed.none) {
      // Ein eigener Termin soll in der Warteschlange stehen bleiben: „sending“
      // (der Versand hängt von Anfang an) oder „waiting“ (der erste Versuch
      // scheitert ohne Verbindung, jeder weitere hängt).
      final bool waiting =
          seed.pendingAppointment == PendingAppointmentSeed.waiting;
      int attempts = 0;
      if (waiting) {
        backend.scriptedFailures.add(
          const BackendFailure(FailureKind.unreachable),
        );
      }
      backend.onSend = (OutboxEntry _) async {
        attempts++;
        if (!waiting || attempts > 1) await Completer<void>().future;
      };
    }
    if (seed.checkupSend != CheckupSendSeed.normal) {
      // Nur der Check-up nach der Einheit bleibt stehen (Heute zeigt dann den
      // Eintrag „Check-up erledigt“ mit dem Zustand der Warteschlange).
      final bool waiting = seed.checkupSend == CheckupSendSeed.waiting;
      int attempts = 0;
      backend.onSend = (OutboxEntry entry) async {
        if (entry.kind != OutboxKind.sessionCheckupSubmit) return;
        attempts++;
        if (waiting && attempts == 1) {
          throw const BackendFailure(FailureKind.unreachable);
        }
        await Completer<void>().future;
      };
    }
    if (seed.dailySend != CheckupSendSeed.normal ||
        seed.questionSend != QuestionSendSeed.normal) {
      // Nur der Tages-Check-up bzw. die Frage an den Physio bleibt stehen;
      // alles andere (und ein vorher gesetzter Haken) geht ganz normal durch.
      final Future<void> Function(OutboxEntry)? before = backend.onSend;
      final bool dailyWaiting = seed.dailySend == CheckupSendSeed.waiting;
      int dailyAttempts = 0;
      int questionAttempts = 0;
      backend.onSend = (OutboxEntry entry) async {
        await before?.call(entry);
        if (entry.kind == OutboxKind.dailyCheckupSubmit &&
            seed.dailySend != CheckupSendSeed.normal) {
          dailyAttempts++;
          if (dailyWaiting && dailyAttempts == 1) {
            throw const BackendFailure(FailureKind.unreachable);
          }
          await Completer<void>().future;
        }
        if (entry.kind == OutboxKind.questionSubmit) {
          questionAttempts++;
          switch (seed.questionSend) {
            case QuestionSendSeed.normal:
              break;
            case QuestionSendSeed.sending:
              await Completer<void>().future;
            case QuestionSendSeed.waiting:
              if (questionAttempts == 1) {
                throw const BackendFailure(FailureKind.unreachable);
              }
              await Completer<void>().future;
            case QuestionSendSeed.rejected:
              // Dauerhaft abgelehnt (`ask_physio`): die Frage wird gehalten.
              throw const BackendFailure(
                FailureKind.rejected,
                sqlState: '22023',
                message: 'invalid_text',
              );
          }
        }
      };
    }
    for (final PatientQuestion q in seed.serverQuestions) {
      backend.questions[q.id] =
          FakeQuestion(
              id: q.id,
              patientId: kPreviewPatientId,
              text: q.text,
              createdAt: q.createdAt,
            )
            ..status = q.status
            ..discussedAt = q.discussedAt;
    }
    final MemoryKeyValueStore kv = MemoryKeyValueStore();
    final StoreOutboxStore outboxStore = StoreOutboxStore(kv);
    final StoreFrameworkCache cache = StoreFrameworkCache(kv);
    final List<DataEraser> erasers = <DataEraser>[store, cache, outboxStore];

    late final PreviewSession session;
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
    session = PreviewSession(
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
      sessionStore: MemorySessionStore(seed.storedSession),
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
      if (seed.pendingAppointment != PendingAppointmentSeed.none) {
        // Über den echten Schreibweg der Sitzung (Tor, Warteschlange): zwei
        // Tage nach „heute“, 17:30, in Ortszeit.
        final DateTime now = clock();
        final DateTime day = DateTime(now.year, now.month, now.day + 2);
        await session.saveOwnAppointment(
          AppointmentDraft(
            title: kPendingAppointmentTitle,
            date: LocalDay(day.year, day.month, day.day),
            time: const DraftTime(17, 30),
          ),
        );
      }
      session.hideFramework = seed.record;
      session.writeGateClosed = seed.writeGateClosed;
    }

    return PreviewBackendStack._(
      controller: controller,
      session: session,
      startup: startup,
    );
  }

  final AppController controller;
  final PreviewSession session;
  final Future<void> Function(AppController) startup;

  PathSource get pathSource => SessionPathSource(session);
  TodaySource get todaySource => SessionTodaySource(session);

  void dispose() {
    session.dispose();
    controller.dispose();
  }
}
