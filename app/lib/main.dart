// Produktions-Einstieg (Plan 3): echter Speicher, Systemuhr, Platzhalter-
// Textquelle. Der Speicher steht zugleich in der Löscher-Liste (KS-9); sonst
// bliebe nach „Alles löschen“ bzw. unlesbaren Daten alles beim Alten und die
// App startete endlos neu. Nichts aus `lib/dev/` gelangt hierher.
//
// Zwei Betriebsarten ([AppMode], Plan 8.12): **Demo** (Onboarding und
// Beispielpfad, kein Backend) und **Backend** (Start mit Code, Plan vom
// Backend, Warteschlange; F2-4a1). Die Wahl trifft [resolveAppMode] aus dem
// Schalter `--dart-define=CURAONE_DEMO=true` und der Konfiguration
// (`SUPABASE_URL`, `SUPABASE_ANON_KEY`, nur per `--dart-define`).
//
// Die Verdrahtung steht in [buildProductionController] und
// [buildProductionBackend], damit ein Test genau diese Verdrahtung prüft (und
// nicht eine nachgebaute).
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'backend/outbox_sender.dart';
import 'backend/patient_backend.dart';
import 'backend/supabase_bootstrap.dart';
import 'backend/supabase_config.dart';
import 'data/account_deleter.dart';
import 'data/account_repository.dart';
import 'data/checkup_store.dart';
import 'data/data_eraser.dart';
import 'data/display_store.dart';
import 'data/framework_cache.dart';
import 'data/framework_repository.dart';
import 'data/key_value_store.dart';
import 'data/outbox_store.dart';
import 'data/prefs_state_store.dart';
import 'data/question_draft_store.dart';
import 'data/session_store.dart';
import 'logic/backend_failure.dart' show BindingLostCause;
import 'logic/clock.dart';
import 'logic/display_settings.dart';
import 'logic/manny_text_source.dart';
import 'logic/session_cues.dart';
import 'state/app_controller.dart';
import 'state/app_mode.dart';
import 'state/backend_session.dart';
import 'state/display_controller.dart';
import 'state/session_sources.dart';
import 'theme/font_licenses.dart';
import 'ui/session/session_cue_output.dart';

/// Der Controller des Produktionsstarts im Demo-Modus: Speicher in
/// `shared_preferences`, derselbe Speicher als [DataEraser]. [clock] und
/// [prefs] gibt es nur für Tests (Standard: Systemuhr, echte Plattform).
///
/// Die Darstellungs-Einstellungen ([display], Plan 3.4) stehen mit in der
/// Löscher-Liste: „Alles löschen“ setzt sie zurück.
AppController buildProductionController({
  Clock? clock,
  SharedPreferencesAsync? prefs,
  DisplayController? display,
}) {
  final Clock now = clock ?? DateTime.now;
  final PrefsStateStore store = PrefsStateStore(clock: now, prefs: prefs);
  return AppController(
    clock: now,
    store: store,
    mannyText: const PlaceholderMannyTextSource(),
    erasers: <DataEraser>[store, ?display],
  );
}

/// Controller, Sitzung und Quellen des Backend-Modus (F2-4a1).
class ProductionBackend {
  const ProductionBackend({
    required this.controller,
    required this.session,
    required this.pathSource,
    required this.todaySource,
  });

  final AppController controller;
  final BackendSession session;
  final SessionPathSource pathSource;
  final SessionTodaySource todaySource;
}

/// Baut den Backend-Modus über [backend]. [store] ist der Schlüssel-Wert-
/// Speicher für Framework, Warteschlange und Merkzeichen (Standard:
/// `shared_preferences`); [clock] und [store] gibt es nur für Tests.
///
/// Die lokalen Löscher (Zustand, Darstellung, Framework-Zwischenspeicher,
/// Warteschlange) stehen in einer Liste: „Alles löschen“ (über
/// [AccountDeleter]), unlesbare Daten und gelöste Bindung räumen dieselben
/// Speicher auf.
ProductionBackend buildProductionBackend({
  required PatientBackend backend,
  Clock? clock,
  SharedPreferencesAsync? prefs,
  KeyValueStore? store,
  DisplayController? display,
  CueOutput? cueOutput,
}) {
  final Clock now = clock ?? DateTime.now;
  final KeyValueStore kv = store ?? PrefsKeyValueStore(prefs: prefs);
  final PrefsStateStore stateStore = PrefsStateStore(clock: now, prefs: prefs);
  final StoreOutboxStore outboxStore = StoreOutboxStore(kv);
  final StoreFrameworkCache cache = StoreFrameworkCache(kv);
  final StoreSessionStore sessionStore = StoreSessionStore(kv);
  final StoreCheckupStore checkupStore = StoreCheckupStore(kv);
  final StoreQuestionDraftStore questionDraftStore = StoreQuestionDraftStore(
    kv,
  );
  final List<DataEraser> erasers = <DataEraser>[
    stateStore,
    cache,
    outboxStore,
    sessionStore,
    checkupStore,
    questionDraftStore,
    ?display,
  ];

  late final BackendSession session;
  final OutboxSender sender = OutboxSender(
    store: outboxStore,
    backend: backend,
    onBindingLost: (BindingLostCause cause) =>
        session.onSenderBindingLost(cause),
    onRetryLater: (Duration after) => session.armRetry(after),
  );
  final AppController controller = AppController(
    clock: now,
    store: stateStore,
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
      clock: now,
    ),
    deleter: AccountDeleter(
      backend: backend,
      sender: sender,
      marker: StoreDeletionMarkerStore(kv),
      localErasers: erasers,
    ),
    accounts: AccountRepository(backend: backend, sender: sender, clock: now),
    clock: now,
    sessionStore: sessionStore,
    checkupStore: checkupStore,
    questionDraftStore: questionDraftStore,
    cues: SessionCues(
      output: cueOutput ?? const SystemCueOutput(),
      settings: () => display?.settings ?? const DisplaySettings(),
    ),
  );
  return ProductionBackend(
    controller: controller,
    session: session,
    pathSource: SessionPathSource(session),
    todaySource: SessionTodaySource(session),
  );
}

/// Die Darstellungs-Einstellungen des Produktionsstarts: Speicher in
/// `shared_preferences`, Uhr des Himmels ist die Systemuhr.
DisplayController buildProductionDisplay({SharedPreferencesAsync? prefs}) {
  return DisplayController(store: PrefsDisplayStore(prefs: prefs));
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicenses();
  final DisplayController display = buildProductionDisplay();
  // Einstellungen vor dem ersten Frame laden (Thema und Himmel ohne Flackern).
  await display.load();
  final SupabaseConfig? config = SupabaseConfig.fromEnvironment();
  final AppMode mode = resolveAppMode(demoFlag: kDemoFlag, config: config);
  if (mode == AppMode.backend) {
    final PatientBackend? backend = await createPatientBackend(config);
    if (backend != null) {
      final ProductionBackend app = buildProductionBackend(
        backend: backend,
        display: display,
      );
      runApp(
        CuraApp(
          controller: app.controller,
          display: display,
          session: app.session,
          pathSource: app.pathSource,
          todaySource: app.todaySource,
        ),
      );
      return;
    }
  }
  runApp(
    CuraApp(
      controller: buildProductionController(display: display),
      display: display,
    ),
  );
}
