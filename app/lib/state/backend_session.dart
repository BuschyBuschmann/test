// Sitzungsschicht des Backend-Modus (Plan 2.4.3 F2-4a1, 8.1, 8.2, 8.10, 8.11).
//
// Verbindet Controller, Backend, Warteschlange, Framework-Laden, Konto und
// Löschen. Sie hat keine Oberfläche; Oberflächen lesen ihren Zustand
// ([ChangeNotifier]) über den `SessionScope`. Im Demo-Modus gibt es keine
// Sitzung.
//
// - [start]: unterbrochene Löschung fortsetzen (vor allem anderen), Zustand
//   laden, Warteschlange laden und anstoßen, Framework laden.
// - [ensureFramework]/[retryFramework]/[refreshFramework]: Framework laden
//   (Zwischenspeicher als Rückfall, Plan 8.2). `framework == null` bedeutet
//   hier **nie** Demo: es gilt der Lade- bzw. Fehlerzustand.
// - [drainNow]/[onResume]: Auslöser der Warteschlange (Start, Fortsetzen,
//   Wartezeit). Ein Auslöser „neue Verbindung“ gibt es noch nicht (kein
//   Verbindungs-Paket in `pubspec.yaml`).
// - [redeem]: Code einlösen und binden (die Eingabe selbst folgt in F2-4a2).
// - [deleteEverything]: „Alles löschen“ mit Backend, Hook des Controllers.
// - Gelöste Bindung (Sender oder Framework): lokale Daten löschen, Controller
//   auf den Ausgangszustand, Startbildschirm.
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../backend/outbox_sender.dart';
import '../backend/patient_backend.dart';
import '../data/account_deleter.dart';
import '../data/account_repository.dart';
import '../data/framework_repository.dart';
import '../data/record_repository.dart';
import '../logic/account.dart';
import '../logic/app_state.dart' show AccountState;
import '../logic/clock.dart';
import '../logic/framework.dart';
import '../logic/outbox.dart' show Outbox;
import '../logic/path_derivation.dart';
import '../logic/backend_failure.dart';
import 'app_controller.dart';

/// Ergebnis von [BackendSession.start].
enum SessionStart {
  /// Zustand geladen (Prüfen: `controller.loadStatus`).
  ready,

  /// Eine Löschung ist noch nicht abgeschlossen (Backend unklar oder lokales
  /// Aufräumen gescheitert). Die Daten des Geräts werden nicht angezeigt;
  /// „Nochmal versuchen“ ruft [BackendSession.start] erneut.
  deletionPending,
}

enum FrameworkStatus {
  /// Nicht gebunden oder noch nicht angefordert.
  none,
  loading,
  ready,

  /// Nicht ladbar, kein Zwischenspeicher (Fehlerzustand, Plan 8.2).
  error,
}

/// „Alles löschen“ war nicht vollständig ([DeletionOutcome] außer `done`).
class DeletionIncompleteException implements Exception {
  const DeletionIncompleteException(this.outcome);

  final DeletionOutcome outcome;

  @override
  String toString() => 'DeletionIncompleteException($outcome)';
}

class BackendSession extends ChangeNotifier {
  BackendSession({
    required this.backend,
    required this.controller,
    required this.sender,
    required this.frameworks,
    required this.deleter,
    required this.accounts,
    required this.clock,
  }) {
    // Änderungen der Warteschlange (gehaltene Einträge) erreichen die
    // Oberfläche über die Sitzung.
    _outboxChanges = sender.changes.listen((_) => _notify());
  }

  final PatientBackend backend;
  final AppController controller;
  final OutboxSender sender;
  final FrameworkRepository frameworks;
  final AccountDeleter deleter;
  final AccountRepository accounts;
  final Clock clock;

  Framework? _framework;
  bool _stale = false;
  DateTime? _loadedAt;
  FrameworkStatus _status = FrameworkStatus.none;
  Future<void>? _frameworkFuture;
  Timer? _retryTimer;
  bool _bindingLostRunning = false;
  RecordRepository? _records;
  bool _disposed = false;
  late final StreamSubscription<Outbox> _outboxChanges;

  /// Geladenes Framework (auch aus dem Zwischenspeicher); `null` solange es
  /// lädt, fehlt oder nicht gebunden ist. **Nie** als Demo lesen.
  Framework? get framework => _framework;

  /// `true`: Zwischenspeicher, Hinweis „nicht aktuell“ (Plan 8.2).
  bool get frameworkStale => _stale;
  DateTime? get frameworkLoadedAt => _loadedAt;
  FrameworkStatus get frameworkStatus => _status;

  /// Der Plan ist da (frisch oder aus dem Zwischenspeicher).
  bool get isFrameworkReady => _framework != null;

  /// Der Patient ist gebunden.
  bool get isBound => controller.state.account != null;

  /// Gehaltene Einträge einer abgelehnten Session (Plan 8.11); Oberfläche
  /// folgt (Wortlaut: `S.outboxBlocked`).
  int get blockedCount => sender.blockedCount;

  /// Zurückgestellte Einträge (`invalid_local_day`).
  int get deferredCount => sender.deferredCount;

  /// Schreibwege der Patienten-App (Abhaken, Termine); `null` ohne Bindung.
  /// Folgt dem Konto: eine neue Bindung liefert ein neues Objekt.
  RecordRepository? get records {
    final AccountState? account = controller.state.account;
    if (account == null) {
      _records = null;
      return null;
    }
    final RecordRepository? current = _records;
    if (current != null && current.patientId == account.patientId) {
      return current;
    }
    return _records = RecordRepository(
      sender: sender,
      clock: clock,
      patientId: account.patientId,
    );
  }

  /// Pfadsicht für Heute, Pfad und Profil aus dem Framework dieser Sitzung.
  /// Ohne Framework: [DerivedPath.unavailable], nie der Beispielpfad.
  DerivedPath derivedPath() => derivePath(
    demo: false,
    framework: _framework,
    injuryDate: null,
    completedUnitIds: controller.state.path.completedUnitIds,
    today: controller.today,
  );

  // -------------------------------------------------------------------------
  // Start
  // -------------------------------------------------------------------------

  /// Reihenfolge (Plan 8.10: vor allem anderen): unterbrochene Löschung
  /// fortsetzen, Zustand laden, Warteschlange laden, anstoßen, Framework laden.
  Future<SessionStart> start() async {
    DeletionResume resume;
    try {
      resume = await deleter.resumeOnStart();
    } on Object catch (e) {
      debugPrint('Fortsetzen der Löschung fehlgeschlagen: $e');
      resume = DeletionResume.unknown;
    }
    switch (resume) {
      case DeletionResume.none:
      case DeletionResume.completed:
        break;
      case DeletionResume.accountStillExists:
        // Die Löschung ist nicht geschehen (das Konto besteht): Merkzeichen
        // entfernen, nichts ändern. Der Nutzer kann sie erneut anstoßen.
        await deleter.marker.clear();
      case DeletionResume.unknown:
      case DeletionResume.localFailure:
        _clearMemory();
        return SessionStart.deletionPending;
    }

    await controller.load();
    if (controller.loadStatus != LoadStatus.ready) return SessionStart.ready;

    // Die Warteschlange immer laden: ein späterer `enqueue` (Look nach der
    // Bindung) würde sonst den gespeicherten Stand überschreiben.
    await sender.load();
    if (!isBound) {
      // Einträge ohne Bindung gehören zu keinem Konto.
      if (!sender.outbox.isEmpty) await sender.discardAll();
      return SessionStart.ready;
    }
    unawaited(drainNow(retryDeferred: true));
    unawaited(_ensureFrameworkQuietly());
    return SessionStart.ready;
  }

  // -------------------------------------------------------------------------
  // Framework laden (Plan 8.2)
  // -------------------------------------------------------------------------

  /// Das Framework ist geladen, sonst Laden (bzw. erneutes Laden nach einem
  /// Fehler). Wirft [FrameworkLoadException] (Fehlerzustand) oder
  /// [BindingLostException] (nach dem Aufräumen).
  Future<void> ensureFramework() {
    if (isFrameworkReady) return Future<void>.value();
    return _frameworkFuture ??= _loadFramework();
  }

  /// „Nochmal versuchen“.
  Future<void> retryFramework() {
    if (_status == FrameworkStatus.loading) return ensureFramework();
    _frameworkFuture = null;
    return ensureFramework();
  }

  /// Stilles Neuladen bei Fortsetzen und Öffnen von „Heute“ (Plan 8.2): der
  /// alte Stand bleibt sichtbar, bis der neue da ist; ein Fehler ändert nichts
  /// (der Zwischenspeicher gilt weiter).
  Future<void> refreshFramework() async {
    if (!isBound) return;
    if (!isFrameworkReady) return ensureFramework();
    if (_status == FrameworkStatus.loading) return;
    try {
      await _fetchFramework(silent: true);
    } on FrameworkLoadException {
      // Alter Stand bleibt.
    }
  }

  Future<void> _ensureFrameworkQuietly() async {
    try {
      await ensureFramework();
    } on Object catch (e) {
      debugPrint('Framework nicht geladen: $e');
    }
  }

  Future<void> _loadFramework() async {
    try {
      await _fetchFramework(silent: false);
    } on Object {
      // Fehlerzustand bzw. gelöste Bindung: das nächste Laden beginnt neu.
      _frameworkFuture = null;
      rethrow;
    }
  }

  Future<void> _fetchFramework({required bool silent}) async {
    final AccountState? account = controller.state.account;
    if (account == null) {
      throw const BindingLostException('nicht gebunden');
    }
    if (!silent) {
      _status = FrameworkStatus.loading;
      _notify();
    }
    try {
      final FrameworkLoad load = await frameworks.load(
        expectedPatientId: account.patientId,
      );
      if (controller.state.account?.patientId != account.patientId) return;
      _framework = load.framework;
      _stale = load.stale;
      _loadedAt = load.loadedAt;
      _status = FrameworkStatus.ready;
      _notify();
    } on BindingLostException {
      await handleBindingLost();
      rethrow;
    } on FrameworkLoadException {
      if (!silent) {
        _status = FrameworkStatus.error;
        _notify();
      }
      rethrow;
    }
  }

  // -------------------------------------------------------------------------
  // Warteschlange (Plan 8.11)
  // -------------------------------------------------------------------------

  /// Eine Runde der Warteschlange. Auslöser: Start, Fortsetzen, Wartezeit
  /// (über [OutboxSender.onRetryLater] und [armRetry]).
  Future<DrainReport> drainNow({bool retryDeferred = false}) {
    _retryTimer?.cancel();
    _retryTimer = null;
    return sender.drain(retryDeferred: retryDeferred);
  }

  /// Plant die nächste Runde nach [after] (ersetzt eine geplante).
  void armRetry(Duration after) {
    if (_disposed) return;
    _retryTimer?.cancel();
    _retryTimer = Timer(after, () {
      _retryTimer = null;
      if (!_disposed && isBound) unawaited(drainNow());
    });
  }

  /// Die App kehrt in den Vordergrund zurück (Plan 8.11, 8.2).
  Future<void> onResume() async {
    if (!isBound) return;
    unawaited(drainNow(retryDeferred: true));
    await _ensureFrameworkQuietlyRefresh();
  }

  Future<void> _ensureFrameworkQuietlyRefresh() async {
    try {
      await refreshFramework();
    } on Object catch (e) {
      debugPrint('Framework nicht aktualisiert: $e');
    }
  }

  /// Der Sender meldet eine gelöste Bindung ([OutboxSender.onBindingLost]).
  void onSenderBindingLost() => unawaited(handleBindingLost());

  // -------------------------------------------------------------------------
  // Konto
  // -------------------------------------------------------------------------

  /// Löst [rawCode] ein und bindet bei Erfolg (Plan 7.2, 8.1). Wirft
  /// [BackendFailure] bei Netz-/Serverfehlern (nichts angenommen, die
  /// Wiederholung ist gefahrlos).
  ///
  /// Nach der Bindung: Zustand neu (B-9), lokaler Look bleibt bzw. der Wert
  /// des Kontos wird übernommen (O-44), Warteschlange anstoßen, Framework
  /// laden. Eine bestehende Bindung an einen anderen Patienten verwirft die
  /// alte Warteschlange (B-11).
  Future<BindOutcome> redeem(String rawCode) async {
    final AccountState? previous = controller.state.account;
    final BindOutcome outcome = await accounts.redeem(
      rawCode: rawCode,
      localLook: controller.state.mannyLook,
    );
    final AccountState? account = outcome.account;
    if (account == null) return outcome;

    LookSyncDecision? look = outcome.look;
    if (previous != null && previous.patientId != account.patientId) {
      // Einträge des alten Kontos dürfen nie unter dem neuen gesendet werden;
      // der Look-Eintrag der neuen Bindung wird danach neu eingereiht.
      await sender.discardAll();
      look = await accounts.syncLookAfterBinding(
        result: outcome.result,
        localLook: controller.state.mannyLook,
      );
    }
    _clearMemory();
    controller.applyBinding(
      account,
      adoptedLook: look is AdoptAccountLook ? look.look : null,
    );
    unawaited(drainNow(retryDeferred: true));
    unawaited(_ensureFrameworkQuietly());
    return outcome;
  }

  /// Die Bindung besteht nicht mehr (Plan 8.2): Warteschlange und lokale
  /// Daten löschen, abmelden, Controller auf den Ausgangszustand. Die
  /// Oberfläche zeigt danach den Startbildschirm.
  Future<void> handleBindingLost() async {
    if (_bindingLostRunning) return;
    _bindingLostRunning = true;
    try {
      _retryTimer?.cancel();
      _retryTimer = null;
      try {
        await backend.signOut();
      } on Object catch (e) {
        debugPrint('Abmelden fehlgeschlagen: $e');
      }
      try {
        await sender.discardAll();
      } on Object catch (e) {
        debugPrint('Warteschlange nicht verworfen: $e');
      }
      _clearMemory();
      await controller.resetAfterBindingLost();
    } finally {
      _bindingLostRunning = false;
    }
  }

  // -------------------------------------------------------------------------
  // Löschen (Plan 8.10)
  // -------------------------------------------------------------------------

  /// Hook des Controllers für „Alles löschen“. Wirft
  /// [DeletionIncompleteException], wenn nicht alles gelöscht ist; die
  /// Oberfläche zeigt dann den Dialog mit „Nochmal versuchen“.
  Future<void> deleteEverything() async {
    _retryTimer?.cancel();
    _retryTimer = null;
    final DeletionOutcome outcome = await deleter.run();
    if (outcome != DeletionOutcome.done) {
      throw DeletionIncompleteException(outcome);
    }
    _clearMemory();
  }

  void _clearMemory() {
    _framework = null;
    _stale = false;
    _loadedAt = null;
    _status = FrameworkStatus.none;
    _frameworkFuture = null;
    _records = null;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _retryTimer?.cancel();
    unawaited(_outboxChanges.cancel());
    super.dispose();
  }
}
