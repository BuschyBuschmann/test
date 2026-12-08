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
// - [checkItem]/[uncheckItem]/[finishToday] (F2-4b2): Abhaken auf dem
//   Plan-Pfad hinter dem Schreibtor [canWrite].
// - [swapItem]/[removeItem]/[undoRemoveItem] (F2-4b2 B2-6): Tauschen und
//   Entfernen im Tagesprogramm hinter demselben Tor; nur lokal, nichts zum
//   Server.
// - [saveOwnAppointment]/[deleteOwnAppointment] (F2-4b3 B3-2): eigene
//   Termine über `RecordRepository.saveAppointment/deleteAppointment` hinter
//   demselben Tor; [appointmentEntries] ist die Terminsicht der Oberfläche.
//
// Terminsicht (B3-2, Plan „Sitzung“, Risiko „Überlagerung“): Framework, darüber
// die schon gesendeten, noch nicht neu geladenen Termin-Einträge
// ([_sentAppointments]), darüber die Warteschlange (`appointmentEntries` aus
// `record_view.dart`, mit Zustand für den `StatusChip`). Der Sender meldet
// einen gesendeten Eintrag synchron, **bevor** er die Warteschlange verlässt
// ([OutboxSender.delivered]); so gibt es keinen Zwischenstand ohne den Termin.
// Danach lädt die Sitzung still neu. Ein gesendeter Eintrag gilt, bis ein
// frisches Framework-Laden übernommen ist, das **nach** dem Senden begonnen hat
// (Zähler, keine Uhr); ein Zwischenspeicher-Stand (`stale`) zählt nicht. Ein
// älteres Laden, das nach einem neueren frischen endet, wird nicht übernommen
// (sonst verschwände der Termin bis zum nächsten Laden). Gleiche IDs ersetzen
// sich (keine Duplikate); Termine des Physios (`physio`, `seed`) überschreibt
// keine Ebene.
//
// Bekannte Grenzen:
// - Wird die App nach dem Senden, aber vor einem frischen Laden neu gestartet
//   und ist dann offline, fehlt der gesendete Termin bis zum nächsten
//   gelungenen Laden: [_sentAppointments] steht nur im Arbeitsspeicher, der
//   Zwischenspeicher wird nicht umgeschrieben (Plan, ohne echtes Backend
//   unverifiziert).
// - Ein vom Server dauerhaft abgelehnter Termin-Eintrag wird vom Sender
//   verworfen (R9) und verschwindet ohne Meldung aus der Sicht (er war nie
//   gesendet; beim Ändern erscheint wieder der Framework-Stand).
// - Ein Doppeltipp beim **Anlegen** legt zwei Termine an (zwei IDs); die
//   Oberfläche schließt das Sheet nach dem ersten Speichern. Ändern mit
//   unverändertem Inhalt und Löschen eines nicht mehr sichtbaren Termins sind
//   wirkungslos ([PlanWrite.unchanged]).
// - Ein gesendeter Eintrag kann länger als nötig überlagern (das Neuladen nach
//   dem Senden lief schon vorher an oder scheiterte); das ist harmlos, er
//   entspricht dem Server, und das nächste frische Laden räumt ihn ab.
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../backend/outbox_sender.dart';
import '../backend/patient_backend.dart';
import '../data/account_deleter.dart';
import '../data/account_repository.dart';
import '../data/framework_repository.dart';
import '../data/record_repository.dart';
import '../logic/account.dart';
import '../logic/app_state.dart' show AccountState, AppState;
import '../logic/clock.dart';
import '../logic/framework.dart';
import '../logic/ids.dart' show newUuid;
import '../logic/outbox.dart' show Outbox, OutboxEntry, OutboxKind;
import '../logic/path_derivation.dart';
import '../logic/plan_training.dart';
import '../logic/backend_failure.dart';
import '../logic/record_view.dart' as rv;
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

/// Warum die Bindung gelöst wurde (Hinweis vor dem Code-Start, Ergänzung 2 A4).
enum BindingLostNotice {
  none,

  /// Auf einem anderen Gerät neu angemeldet (Konto nicht mehr gültig).
  otherDevice,

  /// Zugang beendet (`access_deleted`).
  accessEnded,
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
class DeletionIncompleteException implements DeletionHookFailure {
  const DeletionIncompleteException(this.outcome);

  final DeletionOutcome outcome;

  /// [DeletionOutcome.localFailure]: das Konto ist im Backend gelöscht; der
  /// Controller zeigt und schreibt den alten Zustand nicht mehr.
  @override
  bool get dataGone => outcome == DeletionOutcome.localFailure;

  @override
  String toString() => 'DeletionIncompleteException($outcome)';
}

/// Ergebnis eines Abhak-Schritts der Sitzung ([BackendSession.checkItem],
/// [BackendSession.uncheckItem], [BackendSession.finishToday]).
enum PlanWrite {
  /// Lokal wirksam; der Eintrag ist eingereiht (beim Abschluss: nur lokal).
  applied,

  /// Wirkungslos (Doppeltipp, nicht gelistet, anderer Tag).
  unchanged,

  /// Schreibtor zu ([BackendSession.canWrite]): nichts geändert, nichts
  /// eingereiht.
  blocked,

  /// Kein Plan geladen: nichts geändert.
  unavailable,
}

/// Ergebnis von Tauschen und Entfernen der Sitzung ([BackendSession.swapItem],
/// [BackendSession.removeItem], [BackendSession.undoRemoveItem]).
class PlanEdit {
  const PlanEdit(
    this.write, {
    this.dayChanged = false,
    this.itemId,
    this.token,
  });

  final PlanWrite write;

  /// Der Schritt hat einen Tageswechsel ausgelöst (die Oberfläche übernimmt
  /// die Folgen).
  final bool dayChanged;

  /// Tauschen: die danach gezeigte Position.
  final String? itemId;

  /// Entfernen: Token für „Rückgängig“ (nicht nach einem Tageswechsel).
  final RemovalToken? token;
}

/// Ergebnis von [BackendSession.saveOwnAppointment] (wie [PlanWrite], dazu
/// die ID des Termins).
class AppointmentWrite {
  const AppointmentWrite(this.write, {this.appointmentId});

  final PlanWrite write;

  /// Bei [PlanWrite.applied]: ID des angelegten bzw. geänderten Termins.
  final String? appointmentId;
}

/// Ein gesendeter, noch nicht neu geladener Termin-Eintrag.
class _SentAppointment {
  const _SentAppointment(this.entry, this.seq, this.patientId);

  final OutboxEntry entry;

  /// Laufende Nummer der Meldung ([BackendSession._deliverySeq]).
  final int seq;

  /// Bindung, unter der er gesendet wurde.
  final String patientId;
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
    _deliveries = sender.delivered.listen(_onDelivered);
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
  Future<void>? _bindingLost;

  BindingLostNotice _lostNotice = BindingLostNotice.none;

  /// Der Hinweis „Du bist auf einem anderen Gerät angemeldet“ bzw. „Dein
  /// Zugang wurde beendet“ steht aus, bis der Code-Start ihn gezeigt hat
  /// ([clearLostNotice]). Nur im Arbeitsspeicher.
  BindingLostNotice get lostNotice => _lostNotice;

  void clearLostNotice() {
    if (_lostNotice == BindingLostNotice.none) return;
    _lostNotice = BindingLostNotice.none;
    _notify();
  }

  /// Zählt jede Entwertung laufender Framework-Ladevorgänge (Aufräumen,
  /// Löschen, Neubindung). Ein Laden mit älterer Generation übernimmt nichts
  /// und schreibt den Zwischenspeicher nicht (Review F2-4a1-R MAJOR-2).
  int _generation = 0;

  /// [redeem] läuft: eine gelöste **alte** Bindung (Framework-Laden) räumt
  /// nicht mehr auf, die Neubindung ersetzt sie.
  bool _redeeming = false;
  RecordRepository? _records;
  bool _disposed = false;
  late final StreamSubscription<Outbox> _outboxChanges;
  late final StreamSubscription<OutboxEntry> _deliveries;

  /// Gesendete, noch nicht neu geladene Termin-Einträge in Sendereihenfolge
  /// (Plan „Nach dem Senden“). Nur im Arbeitsspeicher; geleert mit dem
  /// Framework ([_clearMemory]: Aufräumen, Neubindung, „Alles löschen“).
  final List<_SentAppointment> _sentAppointments = <_SentAppointment>[];

  /// Zählt gesendete Termin-Einträge (Reihenfolge, ohne Uhr).
  int _deliverySeq = 0;

  /// Zählt begonnene Framework-Ladevorgänge; [_appliedFreshSeq] ist der
  /// jüngste übernommene frische (nicht `stale`).
  int _fetchSeq = 0;
  int _appliedFreshSeq = 0;

  /// Neuladen nach dem Senden läuft bzw. soll danach noch einmal laufen.
  bool _sendRefreshRunning = false;
  bool _sendRefreshAgain = false;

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

  /// Gehaltene Einträge einer abgelehnten Session (Plan 8.11); Heute zeigt sie
  /// zusammen mit [deferredCount] als Karte `SyncNotice` (A10).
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
      // Zusätzlich: Das Repository gehört zu genau diesem Patienten. Wurde
      // inzwischen ein anderer gebunden, wartende Schritte einreihen nichts.
      writable: () =>
          canWrite && controller.state.account?.patientId == account.patientId,
    );
  }

  /// Schreibtor für alle Schreibwege der Patienten-App (F2-4b2, B2-A12): nur
  /// gebunden, nicht während „Alles löschen“, nicht nach `dataGone`, nicht
  /// während einer Neubindung ([redeem]) und nicht während des Aufräumens
  /// nach gelöster Bindung ([handleBindingLost]). Geprüft **vor** jeder
  /// lokalen Zustandsänderung und noch einmal vor jedem Einreihen
  /// ([RecordRepository.writable]).
  bool get canWrite =>
      !_disposed &&
      isBound &&
      !controller.isDeleting &&
      !controller.isDataGone &&
      !_redeeming &&
      _bindingLost == null;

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
    unawaited(_drainQuietly(retryDeferred: true));
    unawaited(_ensureFrameworkQuietly());
    return SessionStart.ready;
  }

  // -------------------------------------------------------------------------
  // Abhaken auf dem Plan-Pfad (Plan 8.4, B-23, F2-4b2)
  // -------------------------------------------------------------------------

  /// Hakt die Position [itemId] am angezeigten Tag (`state.day.dayKey`) ab.
  ///
  /// Reihenfolge: (1) Schreibtor [canWrite] (zu: [PlanWrite.blocked], keine
  /// Änderung); (2) Controller-Zustand (`AppController.checkPlanItem`, Haken
  /// zuerst, dann Tageswechsel); (3) `RecordRepository.markDone` (Session
  /// `checklist` vor Ergebnis, feste IDs je Tag, ohne `logged_at`). Eine
  /// gehaltene Session desselben Tages wird dabei neu aufgebaut (F2-3K).
  ///
  /// Scheitert nur das Einreihen bzw. Speichern der Warteschlange, bleibt der
  /// lokale Zustand; der Fehler geht an `debugPrint` (die Einträge stehen im
  /// Arbeitsspeicher, siehe `record_repository.dart`).
  ///
  /// [forDay] ist der Tag, den die Oberfläche beim Tippen zeigt: weicht er vom
  /// Tag des Programms ab (der Zustand hat inzwischen gewechselt), bleibt der
  /// Aufruf wirkungslos ([PlanWrite.unchanged]), statt auf den neuen Tag zu
  /// wirken. Ohne Angabe gilt der Tag des Programms.
  Future<PlanWrite> checkItem(String itemId, {LocalDay? forDay}) async {
    if (!canWrite) return PlanWrite.blocked;
    final _PlanDay? ctx = _planDay();
    if (ctx == null) return PlanWrite.unavailable;
    if (forDay != null && forDay != ctx.day) return PlanWrite.unchanged;
    final PlanStepResult step = controller.checkPlanItem(
      forDay: ctx.day,
      itemId: itemId,
      listedItemIds: ctx.listedIds,
      unitToComplete: ctx.unitToComplete,
    );
    if (!step.applied) return PlanWrite.unchanged;
    final PlanItem item = ctx.listed.firstWhere((PlanItem i) => i.id == itemId);
    try {
      await records?.markDone(
        plan: ctx.plan,
        item: item,
        exercise: ctx.framework.exerciseById(item.exerciseId),
        localDay: ctx.day,
        todayItems: ctx.listed,
        framework: ctx.framework,
      );
    } on Object catch (e) {
      debugPrint('Häkchen nicht gespeichert (bleibt lokal): $e');
    }
    return PlanWrite.applied;
  }

  /// Nimmt den Haken [itemId] am angezeigten Tag zurück: Tor, Controller
  /// (`AppController.uncheckPlanItem`; letzter Haken: Einheit und Streak
  /// zurück), dann `RecordRepository.undoDone` (löscht das Ergebnis). Fehler
  /// und [forDay] wie bei [checkItem].
  Future<PlanWrite> uncheckItem(String itemId, {LocalDay? forDay}) async {
    if (!canWrite) return PlanWrite.blocked;
    final _PlanDay? ctx = _planDay();
    if (ctx == null) return PlanWrite.unavailable;
    if (forDay != null && forDay != ctx.day) return PlanWrite.unchanged;
    final PlanStepResult step = controller.uncheckPlanItem(
      forDay: ctx.day,
      itemId: itemId,
      listedItemIds: ctx.listedIds,
    );
    if (!step.applied) return PlanWrite.unchanged;
    final PlanItem item = ctx.listed.firstWhere((PlanItem i) => i.id == itemId);
    try {
      await records?.undoDone(item: item, localDay: ctx.day);
    } on Object catch (e) {
      debugPrint('Rücknahme nicht gespeichert (bleibt lokal): $e');
    }
    return PlanWrite.applied;
  }

  /// „Fertig für heute“ am angezeigten Tag: Tor, dann Controller
  /// (`AppController.finishToday`). Schreibt nichts zum Server; die
  /// Wiederöffnung durch einen entfernten Haken bleibt lokal (O-47).
  Future<PlanWrite> finishToday() async {
    if (!canWrite) return PlanWrite.blocked;
    final _PlanDay? ctx = _planDay();
    if (ctx == null) return PlanWrite.unavailable;
    final PlanStepResult step = controller.finishToday(
      forDay: ctx.day,
      listedItemIds: ctx.listedIds,
    );
    return step.applied ? PlanWrite.applied : PlanWrite.unchanged;
  }

  // -------------------------------------------------------------------------
  // Tauschen und Entfernen (B2-6, B2-A17)
  // -------------------------------------------------------------------------

  /// Tausch-Ziel der gezeigten Position [itemId] am angezeigten Tag
  /// (`planSwapTarget`); `null`: Tauschen wird nicht angeboten (kein
  /// Kandidat, abgehakt, kein Plan).
  PlanItem? swapTargetFor(String itemId) {
    final _PlanDay? ctx = _planDay();
    if (ctx == null) return null;
    final AppState s = controller.state;
    return planSwapTarget(
      plan: ctx.plan,
      day: s.day,
      timeChoice: s.prefs.timeChoice,
      itemId: itemId,
    );
  }

  /// Tauscht die gezeigte Position [itemId] am angezeigten Tag gegen
  /// [swapTargetFor]. Reihenfolge: (1) Schreibtor [canWrite], (2) Controller
  /// (`AppController.swapPlanItem`), ohne `await` dazwischen. Nur
  /// Tagesprogramm (`day.swapped`), nichts zum Server; Haken und Streak
  /// bleiben. [forDay] wie bei [checkItem].
  PlanEdit swapItem(String itemId, {LocalDay? forDay}) {
    if (!canWrite) return const PlanEdit(PlanWrite.blocked);
    final _PlanDay? ctx = _planDay();
    if (ctx == null) return const PlanEdit(PlanWrite.unavailable);
    if (forDay != null && forDay != ctx.day) {
      return const PlanEdit(PlanWrite.unchanged);
    }
    final PlanStepResult step = controller.swapPlanItem(
      plan: ctx.plan,
      forDay: ctx.day,
      itemId: itemId,
    );
    return PlanEdit(
      step.applied ? PlanWrite.applied : PlanWrite.unchanged,
      dayChanged: step.dayChanged,
      itemId: step.itemId,
    );
  }

  /// Entfernt die gezeigte Position [itemId] am angezeigten Tag
  /// (`AppController.removePlanItem`; Tor und Reihenfolge wie [swapItem]).
  /// Mit [PlanEdit.token] ist ein Rückgängig-Fenster offen.
  PlanEdit removeItem(String itemId, {LocalDay? forDay}) {
    if (!canWrite) return const PlanEdit(PlanWrite.blocked);
    final _PlanDay? ctx = _planDay();
    if (ctx == null) return const PlanEdit(PlanWrite.unavailable);
    if (forDay != null && forDay != ctx.day) {
      return const PlanEdit(PlanWrite.unchanged);
    }
    final RemoveResult result = controller.removePlanItem(
      plan: ctx.plan,
      forDay: ctx.day,
      itemId: itemId,
    );
    final RemovalToken? token = result.token;
    return PlanEdit(
      // Über Mitternacht verfällt das Entfernen mit dem alten Tag.
      token != null ? PlanWrite.applied : PlanWrite.unchanged,
      dayChanged: result.dayChanged,
      itemId: token == null ? null : itemId,
      token: token,
    );
  }

  /// „Rückgängig“ nach [removeItem]: Tor, dann
  /// `AppController.undoRemovePlanItem` (nach einem Tageswechsel abgelehnt).
  PlanEdit undoRemoveItem(RemovalToken token) {
    if (!canWrite) return const PlanEdit(PlanWrite.blocked);
    final UndoResult r = controller.undoRemovePlanItem(token);
    return PlanEdit(
      r.applied ? PlanWrite.applied : PlanWrite.unchanged,
      dayChanged: r.dayChanged,
      itemId: r.applied ? token.exerciseId : null,
    );
  }

  // -------------------------------------------------------------------------
  // Eigene Termine (Plan 8.9, F2-4b3 B3-2; B3-A5, B3-A6, B3-A8, B3-A11)
  // -------------------------------------------------------------------------

  /// Terminsicht der Oberfläche: Framework, gesendete noch nicht neu geladene
  /// Einträge und Warteschlange (siehe Kopf der Datei). Leer ohne Framework
  /// oder ohne Bindung. Die Sitzung benachrichtigt bei jeder Änderung der
  /// Warteschlange und des Frameworks.
  List<rv.AppointmentEntry> appointmentEntries() {
    final Framework? fw = _framework;
    final String? patientId = controller.state.account?.patientId;
    if (fw == null || patientId == null) return const <rv.AppointmentEntry>[];
    return rv.appointmentEntries(
      _withSentAppointments(fw, patientId),
      sender.outbox,
      patientId,
    );
  }

  /// Zahl der gesendeten, noch nicht neu geladenen Termin-Einträge (Tests).
  @visibleForTesting
  int get sentAppointmentCount => _sentAppointments.length;

  /// Legt einen eigenen Termin an (ohne [id]) oder ändert den eigenen Termin
  /// [id] (stabile ID: ersetzt, legt nicht neu an).
  ///
  /// Reihenfolge wie [swapItem]: (1) Schreibtor [canWrite] (zu:
  /// [PlanWrite.blocked], nichts eingereiht), (2) Prüfungen gegen die
  /// Terminsicht, (3) `RecordRepository.saveAppointment` (prüft das Tor vor
  /// dem Einreihen noch einmal, gebunden an die `patientId`), ohne `await`
  /// zwischen (1) und dem Einreihen. Der Termin steht danach sofort in
  /// [appointmentEntries].
  ///
  /// [PlanWrite.unchanged]: Entwurf unvollständig, [id] nicht in der Sicht
  /// oder nicht eigen (Physio/`seed`), Inhalt unverändert (Doppeltipp).
  /// [PlanWrite.unavailable]: kein Framework. Scheitert nur das Speichern der
  /// Warteschlange, bleibt der Eintrag im Arbeitsspeicher und wird gesendet
  /// (`debugPrint` ohne Inhalt, B3-A16); Ergebnis [PlanWrite.applied].
  /// Ein bestehender `treater_id` bleibt erhalten (R1: kein Feld dafür).
  Future<AppointmentWrite> saveOwnAppointment(
    rv.AppointmentDraft draft, {
    String? id,
  }) async {
    if (!canWrite) return const AppointmentWrite(PlanWrite.blocked);
    final RecordRepository? repo = records;
    if (_framework == null || repo == null) {
      return const AppointmentWrite(PlanWrite.unavailable);
    }
    final DateTime? startsAt = draft.startsAtUtc;
    if (!draft.canSave || startsAt == null) {
      return const AppointmentWrite(PlanWrite.unchanged);
    }
    final String title = draft.titleTrimmed;
    final String? location = draft.locationOrNull;
    String? treaterId;
    if (id != null) {
      final Appointment? current = _ownAppointment(id);
      if (current == null) return const AppointmentWrite(PlanWrite.unchanged);
      if (current.startsAt.isAtSameMomentAs(startsAt) &&
          current.title == title &&
          current.location == location) {
        return const AppointmentWrite(PlanWrite.unchanged);
      }
      treaterId = current.treaterId;
    }
    final String appointmentId = id ?? newUuid();
    final Future<String?> queued = repo.saveAppointment(
      appointmentId: appointmentId,
      startsAt: startsAt,
      title: title,
      treaterId: treaterId,
      location: location,
    );
    try {
      final String? saved = await queued;
      if (saved == null) return const AppointmentWrite(PlanWrite.blocked);
    } on Object catch (e) {
      debugPrint('Termin nicht gespeichert (bleibt lokal): ${e.runtimeType}');
    }
    return AppointmentWrite(PlanWrite.applied, appointmentId: appointmentId);
  }

  /// Löscht den eigenen Termin [id] (auch einen noch nicht gesendeten: am
  /// Server dann Anlage, danach Löschung, FIFO). Tor und Reihenfolge wie
  /// [saveOwnAppointment]; [PlanWrite.unchanged], wenn [id] nicht (mehr) in
  /// der Sicht steht oder nicht eigen ist (Doppeltipp, Physio-Termin).
  Future<PlanWrite> deleteOwnAppointment(String id) async {
    if (!canWrite) return PlanWrite.blocked;
    final RecordRepository? repo = records;
    if (_framework == null || repo == null) return PlanWrite.unavailable;
    if (_ownAppointment(id) == null) return PlanWrite.unchanged;
    final Future<bool> queued = repo.deleteAppointment(id);
    try {
      if (!await queued) return PlanWrite.blocked;
    } on Object catch (e) {
      debugPrint('Löschen nicht gespeichert (bleibt lokal): ${e.runtimeType}');
    }
    return PlanWrite.applied;
  }

  /// Eigener Termin [id] der aktuellen Sicht; `null`, wenn nicht da oder
  /// nicht eigen.
  Appointment? _ownAppointment(String id) {
    for (final rv.AppointmentEntry e in appointmentEntries()) {
      if (e.appointment.id == id) {
        return e.appointment.isOwn ? e.appointment : null;
      }
    }
    return null;
  }

  /// Framework mit den gesendeten, noch nicht neu geladenen Einträgen dieser
  /// Bindung (Reihenfolge des Sendens; dieselbe Regel wie die Warteschlange:
  /// Physio-Termine bleiben).
  Framework _withSentAppointments(Framework fw, String patientId) {
    final List<OutboxEntry> sent = <OutboxEntry>[
      for (final _SentAppointment s in _sentAppointments)
        if (s.patientId == patientId) s.entry,
    ];
    if (sent.isEmpty) return fw;
    return Framework(
      patient: fw.patient,
      injury: fw.injury,
      plan: fw.plan,
      exercises: fw.exercises,
      treaters: fw.treaters,
      appointments: <Appointment>[
        for (final rv.AppointmentEntry e in rv.appointmentEntries(
          fw,
          Outbox(sent),
          patientId,
        ))
          e.appointment,
      ],
      history: fw.history,
    );
  }

  /// Der Sender meldet einen gesendeten Eintrag (synchron, er steht noch in
  /// der Warteschlange). Termin-Einträge der aktuellen Bindung werden bis zum
  /// nächsten frischen Laden überlagert; danach still neu laden.
  void _onDelivered(OutboxEntry entry) {
    if (entry.kind != OutboxKind.appointmentUpsert &&
        entry.kind != OutboxKind.appointmentDelete) {
      return;
    }
    if (_disposed || _redeeming || _bindingLost != null) return;
    final String? patientId = controller.state.account?.patientId;
    if (patientId == null) return;
    if (entry.kind == OutboxKind.appointmentUpsert &&
        entry.payload['patient_id'] != patientId) {
      return;
    }
    _sentAppointments.add(_SentAppointment(entry, ++_deliverySeq, patientId));
    _refreshAfterSend();
  }

  /// Stilles Neuladen nach dem Senden; mehrere Meldungen während eines
  /// Ladens ergeben genau ein weiteres.
  void _refreshAfterSend() {
    if (_sendRefreshRunning) {
      _sendRefreshAgain = true;
      return;
    }
    _sendRefreshRunning = true;
    unawaited(() async {
      try {
        do {
          _sendRefreshAgain = false;
          await _ensureFrameworkQuietlyRefresh();
        } while (_sendRefreshAgain && !_disposed && isBound);
      } finally {
        _sendRefreshRunning = false;
      }
    }());
  }

  /// Liste und Einheit des angezeigten Tages aus dem geladenen Plan.
  _PlanDay? _planDay() {
    final Framework? fw = _framework;
    final Plan? plan = fw?.plan;
    if (fw == null || plan == null) return null;
    final AppState s = controller.state;
    final LocalDay day = s.day.dayKey;
    final List<PlanItem> listed = planItemsForDay(
      plan: plan,
      day: s.day,
      timeChoice: s.prefs.timeChoice,
    );
    final DerivedPath path = derivePath(
      demo: false,
      framework: fw,
      injuryDate: null,
      completedUnitIds: s.path.completedUnitIds,
      today: day,
    );
    return _PlanDay(
      framework: fw,
      plan: plan,
      day: day,
      listed: listed,
      unitToComplete: path.unitToComplete,
    );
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

  /// Stilles Neuladen ohne Fehler an den Aufrufer (Öffnen von „Heute“).
  void refreshInBackground() => unawaited(_ensureFrameworkQuietlyRefresh());

  Future<void> _ensureFrameworkQuietly() async {
    try {
      await ensureFramework();
    } on Object catch (e) {
      debugPrint('Framework nicht geladen: $e');
    }
  }

  Future<void> _loadFramework() async {
    final int generation = _generation;
    try {
      await _fetchFramework(silent: false);
    } on Object {
      // Fehlerzustand bzw. gelöste Bindung: das nächste Laden beginnt neu
      // (ein inzwischen begonnenes neueres Laden bleibt unberührt).
      if (generation == _generation) _frameworkFuture = null;
      rethrow;
    }
  }

  Future<void> _fetchFramework({required bool silent}) async {
    final AccountState? account = controller.state.account;
    if (account == null) {
      throw const BindingLostException('nicht gebunden');
    }
    final int generation = _generation;
    final int seq = ++_fetchSeq;
    final int sentMark = _deliverySeq;
    bool current() =>
        !_disposed &&
        generation == _generation &&
        controller.state.account?.patientId == account.patientId;
    if (!silent) {
      _status = FrameworkStatus.loading;
      _notify();
    }
    try {
      final FrameworkLoad load = await frameworks.load(
        expectedPatientId: account.patientId,
        mayWriteCache: current,
      );
      // Inzwischen gelöscht, aufgeräumt oder neu gebunden: nichts übernehmen.
      if (!current()) return;
      // Ein neueres frisches Laden ist schon übernommen: dieses ältere nicht
      // (B3-2; es kennt eben gesendete Termine womöglich nicht).
      if (seq < _appliedFreshSeq) {
        if (_status == FrameworkStatus.loading && _framework != null) {
          _status = FrameworkStatus.ready;
          _notify();
        }
        return;
      }
      _framework = load.framework;
      _stale = load.stale;
      _loadedAt = load.loadedAt;
      _status = FrameworkStatus.ready;
      if (!load.stale) {
        _appliedFreshSeq = seq;
        // Vor dem Laden gesendete Termin-Einträge stehen jetzt im Framework.
        _sentAppointments.removeWhere(
          (_SentAppointment s) => s.seq <= sentMark,
        );
      }
      _notify();
    } on BindingLostException catch (e) {
      if (current() && !_redeeming) {
        await handleBindingLost(cause: e.cause);
      }
      rethrow;
    } on FrameworkLoadException {
      if (!silent && current()) {
        _status = FrameworkStatus.error;
        _notify();
      }
      rethrow;
    }
  }

  /// Entwertet laufende Ladevorgänge (sie übernehmen nichts und schreiben den
  /// Zwischenspeicher nicht mehr). Ein angezeigter Plan bleibt.
  void _invalidateLoads() {
    _generation++;
    _frameworkFuture = null;
    if (_status == FrameworkStatus.loading) {
      _status = _framework != null
          ? FrameworkStatus.ready
          : FrameworkStatus.none;
      _notify();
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

  /// [drainNow] ohne Fehler an den Aufrufer (für `unawaited`; ein Fehler
  /// beim Speichern der Warteschlange landet sonst in
  /// `PlatformDispatcher.onError`).
  Future<void> _drainQuietly({bool retryDeferred = false}) async {
    try {
      await drainNow(retryDeferred: retryDeferred);
    } on Object catch (e) {
      debugPrint('Warteschlange nicht abgearbeitet: $e');
    }
  }

  /// Plant die nächste Runde nach [after] (ersetzt eine geplante).
  void armRetry(Duration after) {
    if (_disposed) return;
    _retryTimer?.cancel();
    _retryTimer = Timer(after, () {
      _retryTimer = null;
      if (!_disposed && isBound) unawaited(_drainQuietly());
    });
  }

  /// Die App kehrt in den Vordergrund zurück (Plan 8.11, 8.2).
  Future<void> onResume() async {
    if (!isBound) return;
    unawaited(_drainQuietly(retryDeferred: true));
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
  void onSenderBindingLost([BindingLostCause cause = BindingLostCause.other]) =>
      unawaited(handleBindingLost(cause: cause));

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
  ///
  /// Besteht schon eine Bindung, ist der Sender über das ganze Einlösen
  /// pausiert (eine laufende Anfrage wird vorher abgewartet): kein Eintrag
  /// des alten Kontos geht nach dem Einlösen hinaus, bevor feststeht, ob es
  /// derselbe Patient ist (Review F2-4a1-R MAJOR-1). Ein anderer Patient:
  /// alte Warteschlange verwerfen, erst danach den Look einreihen und senden.
  /// Endet die laufende Anfrage nicht in der Wartezeit des Senders, wird
  /// nichts eingelöst ([BackendFailure] `timeout`, Wiederholung gefahrlos).
  Future<BindOutcome> redeem(String rawCode) async {
    _redeeming = true;
    // Das Schreibtor ([canWrite]) ist zu: Oberflächen, die es anzeigen (Akte),
    // bauen neu (F2-4b3 B3-4).
    _notify();
    bool paused = false;
    try {
      // Eine laufende Bereinigung nach gelöster Bindung erst abschließen.
      await _bindingLost;
      if (isBound) {
        paused = true;
        final bool idle = await sender.pauseAndDrain();
        // Die letzte Anfrage kann eine gelöste Bindung gemeldet haben.
        await _bindingLost;
        if (!idle) {
          throw const BackendFailure(
            FailureKind.timeout,
            message: 'outbox_busy',
          );
        }
      }
      final AccountState? previous = controller.state.account;
      final BindOutcome outcome = await accounts.redeem(
        rawCode: rawCode,
        localLook: controller.state.mannyLook,
      );
      final AccountState? account = outcome.account;
      if (account == null) return outcome;

      LookSyncDecision? look = outcome.look;
      if (previous != null && previous.patientId != account.patientId) {
        // Einträge des alten Kontos dürfen nie unter dem neuen gesendet
        // werden; der Look-Eintrag der neuen Bindung wird danach neu
        // eingereiht (der Sender bleibt bis zur Übernahme pausiert).
        _invalidateLoads();
        await sender.discardAll(resume: !paused);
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
      if (paused) {
        paused = false;
        sender.resume();
      }
      unawaited(_drainQuietly(retryDeferred: true));
      unawaited(_ensureFrameworkQuietly());
      return outcome;
    } finally {
      _redeeming = false;
      _notify();
      if (paused) {
        sender.resume();
        // Nicht gebunden worden: die alte Bindung sendet weiter.
        if (isBound) unawaited(_drainQuietly());
      }
    }
  }

  /// Einwilligung `physio_sharing-2` (Plan 7.2, 8.1): `accept_consent`, danach
  /// lokal vermerkt. Wirft [BackendFailure] (Netz, Server; die Wiederholung
  /// ist gefahrlos, `accept_consent` ist idempotent) bzw. löst bei gelöster
  /// Bindung das Aufräumen aus und wirft [BindingLostException].
  Future<void> acceptConsent() async {
    try {
      await accounts.acceptConsent(kConsentKind, kConsentVersion);
    } on BindingLostException catch (e) {
      await handleBindingLost(cause: e.cause);
      rethrow;
    }
    controller.acceptConsent(version: kConsentVersion);
  }

  /// Die Bindung besteht nicht mehr (Plan 8.2): Warteschlange und lokale
  /// Daten löschen, abmelden, Controller auf den Ausgangszustand. Die
  /// Oberfläche zeigt danach den Startbildschirm. Ein zweiter Aufruf während
  /// des Aufräumens erhält denselben Vorgang.
  Future<void> handleBindingLost({
    BindingLostCause cause = BindingLostCause.other,
  }) {
    final Future<void>? running = _bindingLost;
    if (running != null) return running;
    _lostNotice = cause == BindingLostCause.accessEnded
        ? BindingLostNotice.accessEnded
        : BindingLostNotice.otherDevice;
    final Future<void> run = _runBindingLost();
    _bindingLost = run;
    // Schreibtor zu (siehe [redeem]).
    _notify();
    return run.whenComplete(() {
      if (identical(_bindingLost, run)) {
        _bindingLost = null;
        _notify();
      }
    });
  }

  Future<void> _runBindingLost() async {
    _retryTimer?.cancel();
    _retryTimer = null;
    // Laufendes Framework-Laden darf den Zwischenspeicher nach dem Aufräumen
    // nicht wieder füllen (Plan 8.10, Review F2-4a1-R MAJOR-2).
    _invalidateLoads();
    await _settleCacheWrites();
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
  }

  Future<void> _settleCacheWrites() async {
    try {
      await frameworks.settleCacheWrites();
    } on Object catch (e) {
      debugPrint('Zwischenspeicher: $e');
    }
  }

  // -------------------------------------------------------------------------
  // Löschen (Plan 8.10)
  // -------------------------------------------------------------------------

  /// Hook des Controllers für „Alles löschen“. Wirft
  /// [DeletionIncompleteException], wenn nicht alles gelöscht ist; die
  /// Oberfläche zeigt dann den Dialog mit „Nochmal versuchen“.
  ///
  /// Laufendes Framework-Laden wird vorher entwertet (es schreibt den
  /// Zwischenspeicher nicht mehr). Bei [DeletionOutcome.localFailure] ist das
  /// Konto gelöscht: Framework im Arbeitsspeicher verwerfen. Bei
  /// `notDeleted`/`unclear` bleibt alles; fehlt der Plan (Laden entwertet),
  /// wird er neu geladen (zeigt auch eine inzwischen gelöste Bindung).
  Future<void> deleteEverything() async {
    _retryTimer?.cancel();
    _retryTimer = null;
    _invalidateLoads();
    await _settleCacheWrites();
    final DeletionOutcome outcome = await deleter.run();
    switch (outcome) {
      case DeletionOutcome.done:
      case DeletionOutcome.localFailure:
        _clearMemory();
      case DeletionOutcome.notDeleted:
      case DeletionOutcome.unclear:
        if (isBound && !isFrameworkReady) {
          unawaited(_ensureFrameworkQuietly());
        }
    }
    if (outcome != DeletionOutcome.done) {
      throw DeletionIncompleteException(outcome);
    }
  }

  void _clearMemory() {
    _generation++;
    _framework = null;
    _stale = false;
    _loadedAt = null;
    _status = FrameworkStatus.none;
    _frameworkFuture = null;
    _records = null;
    _sentAppointments.clear();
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
    unawaited(_deliveries.cancel());
    super.dispose();
  }
}

class _PlanDay {
  _PlanDay({
    required this.framework,
    required this.plan,
    required this.day,
    required this.listed,
    required this.unitToComplete,
  }) : listedIds = <String>[for (final PlanItem i in listed) i.id];

  final Framework framework;
  final Plan plan;
  final LocalDay day;
  final List<PlanItem> listed;
  final List<String> listedIds;
  final String? unitToComplete;
}
