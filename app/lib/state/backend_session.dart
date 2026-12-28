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
// - [startSession]/[sessionEvent]/[finishSession]/[endSession]/
//   [swapPackingItem] (F2-5b1): geführte Session (`session_machine.dart`)
//   hinter demselben Tor, siehe Abschnitt „Geführte Session“ unten.
// - [abschluss]/[checkupDraft]/[submitSessionCheckup]/[postponeCheckup]/
//   [checkupEntry] (F2-5c1): Abschluss und Check-up nach der Einheit, beide
//   Wege (Ende der Session, „Fertig für heute“), siehe „Geführte Session“.
// - [dailyCheckup]/[submitDailyCheckup]/[dismissDailyCheckup]/[reopenDailyCheckup]/
//   [acknowledgeDailyWarning]/[todayPain] (F2-6b2): Tages-Check-up,
//   Rückkanal `warning_raised` und Kürzung, siehe „Tages-Check-up“.
// - [questionEntries]/[openQuestionCount]/[askPhysio] (F2-6b2): Frage an
//   meinen Physio, siehe „Frage an meinen Physio“.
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
import '../data/checkup_store.dart';
import '../data/framework_repository.dart';
import '../data/question_draft_store.dart';
import '../data/record_repository.dart';
import '../data/session_store.dart';
import '../logic/abschluss_view.dart';
import '../logic/account.dart';
import '../logic/app_state.dart' show AccountState, AppState;
import '../logic/clock.dart';
import '../logic/daily_checkup_draft.dart';
import '../logic/framework.dart';
import '../logic/ids.dart' show newUuid;
import '../logic/json_support.dart' show Json;
import '../logic/outbox.dart'
    show Outbox, OutboxDelivery, OutboxEntry, OutboxKind;
import '../logic/packing_list.dart';
import '../logic/path_derivation.dart';
import '../logic/plan_today.dart' show releasedEasierVariantOf;
import '../logic/plan_training.dart';
import '../logic/plan_training.dart' as plan_training show isTodayShortened;
import '../logic/question_view.dart' as qv;
import '../logic/session_checkup_draft.dart';
import '../logic/session_cues.dart';
import '../logic/session_machine.dart';
import '../logic/backend_failure.dart';
import '../logic/record_view.dart' as rv;
import 'app_controller.dart';
import 'exercise_image_store.dart';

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

  /// „Alles löschen“ ohne Bestätigung des Servers: Die Sitzung war schon
  /// verloren, nur das Gerät ist aufgeräumt ([DeletionOutcome.deviceDetached]).
  deletionUnconfirmed,
}

enum FrameworkStatus {
  /// Nicht gebunden oder noch nicht angefordert.
  none,
  loading,
  ready,

  /// Nicht ladbar, kein Zwischenspeicher (Fehlerzustand, Plan 8.2).
  error,
}

/// „Alles löschen“ war nicht vollständig ([DeletionOutcome] außer `done` und
/// `deviceDetached`).
class DeletionIncompleteException implements DeletionHookFailure {
  const DeletionIncompleteException(this.outcome);

  final DeletionOutcome outcome;

  /// Das Konto ist im Backend gelöscht ([DeletionOutcome.localFailure]) bzw.
  /// für dieses Gerät verloren ([DeletionOutcome.detachedLocalFailure]); der
  /// Controller zeigt und schreibt den alten Zustand nicht mehr.
  @override
  bool get dataGone =>
      outcome == DeletionOutcome.localFailure ||
      outcome == DeletionOutcome.detachedLocalFailure;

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

/// Ergebnis von [BackendSession.askPhysio] (wie [PlanWrite], dazu die ID
/// der Frage).
class QuestionWrite {
  const QuestionWrite(this.write, {this.questionId});

  final PlanWrite write;

  /// Bei [PlanWrite.applied]: ID der neuen Frage.
  final String? questionId;
}

/// Ein gesendeter, noch nicht neu geladener Eintrag (Termin oder Frage).
class _SentEntry {
  const _SentEntry(this.entry, this.seq, this.patientId);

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
    SessionStore? sessionStore,
    CheckupStore? checkupStore,
    QuestionDraftStore? questionDraftStore,
    this.cues,
  }) : sessionStore = sessionStore ?? MemorySessionStore(),
       checkupStore = checkupStore ?? MemoryCheckupStore(),
       questionDraftStore = questionDraftStore ?? MemoryQuestionDraftStore(),
       images = ExerciseImageStore(download: backend.downloadExerciseImage) {
    // Änderungen der Warteschlange (gehaltene Einträge) erreichen die
    // Oberfläche über die Sitzung.
    _outboxChanges = sender.changes.listen((_) => _notify());
    _deliveries = sender.deliveries.listen(_onDelivered);
    _discardedSub = sender.discarded.listen(_onDiscarded);
  }

  final PatientBackend backend;

  /// Bilder der Übungen (F2-9c2): nur im Arbeitsspeicher, mit der Sitzung
  /// geladen; geleert mit dem Framework ([_clearMemory]).
  final ExerciseImageStore images;
  final AppController controller;
  final OutboxSender sender;
  final FrameworkRepository frameworks;
  final AccountDeleter deleter;
  final AccountRepository accounts;
  final Clock clock;

  /// Speicher der geführten Session (`curaone.session.v1`). Ohne Angabe nur
  /// im Arbeitsspeicher (keine Wiederherstellung nach einem Neustart).
  final SessionStore sessionStore;

  /// Speicher des Tages-Check-ups (`curaone.checkup.v1`, nur der heutige
  /// Tag). Ohne Angabe nur im Arbeitsspeicher.
  final CheckupStore checkupStore;

  /// Speicher des ungesendeten Fragetextes (`curaone.questiondraft.v1`).
  /// Ohne Angabe nur im Arbeitsspeicher.
  final QuestionDraftStore questionDraftStore;

  /// Ton und Vibration der Session (die Oberfläche setzt die Ausgabe, F2-5b2);
  /// `null`: keine Signale.
  SessionCues? cues;

  Framework? _framework;
  bool _stale = false;
  DateTime? _loadedAt;
  FrameworkStatus _status = FrameworkStatus.none;
  Future<void>? _frameworkFuture;
  Timer? _retryTimer;
  Future<void>? _bindingLost;

  BindingLostNotice _lostNotice = BindingLostNotice.none;

  /// Der Hinweis „Du bist auf einem anderen Gerät angemeldet“, „Dein Zugang
  /// wurde beendet“ bzw. „Löschen nicht bestätigt“ steht aus, bis der Code-Start ihn gezeigt hat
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
  late final StreamSubscription<OutboxDelivery> _deliveries;
  late final StreamSubscription<OutboxEntry> _discardedSub;

  /// IDs der Tages-Check-ups, die der Server dauerhaft abgelehnt hat
  /// (verworfen). Sie gelten nie als „gesendet“ (Brief 2.3: „dauerhaft nicht
  /// angekommen“); nur im Prozess, nach einem Neustart ist nichts bekannt.
  final Set<String> _dailyDiscarded = <String>{};

  /// Ein Tages-Check-up von heute ist nicht angekommen (verworfen): Heute
  /// zeigt dafür den Hinweis „Eintrag nicht gesendet“ statt „Gesendet“.
  int get lostDailyCount {
    final String? patientId = controller.state.account?.patientId;
    if (patientId == null) return 0;
    return _dailyDiscarded.contains(
          dailyCheckupIdFor(patientId, controller.today),
        )
        ? 1
        : 0;
  }

  void _onDiscarded(OutboxEntry entry) {
    if (entry.kind != OutboxKind.dailyCheckupSubmit) return;
    _dailyDiscarded.add('${entry.payload['id']}');
    _notify();
  }

  /// Gesendete, noch nicht neu geladene Termin-Einträge in Sendereihenfolge
  /// (Plan „Nach dem Senden“). Nur im Arbeitsspeicher; geleert mit dem
  /// Framework ([_clearMemory]: Aufräumen, Neubindung, „Alles löschen“).
  final List<_SentEntry> _sentAppointments = <_SentEntry>[];

  /// Gesendete, noch nicht neu geladene Fragen (wie [_sentAppointments]).
  final List<_SentEntry> _sentQuestions = <_SentEntry>[];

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
    try {
      return await _start();
    } finally {
      // Ab hier ist bekannt, ob ein Check-up des Tages gespeichert ist; vorher
      // zeigt Heute keine Karte (kein Aufblitzen nach dem Neustart, UI-L5-6).
      _started = true;
      _notify();
    }
  }

  /// Der Start hat einmal geendet (auch ohne Bindung).
  bool _started = false;

  Future<SessionStart> _start() async {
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
      case DeletionResume.deviceDetached:
        _lostNotice = BindingLostNotice.deletionUnconfirmed;
      case DeletionResume.accountStillExists:
        // Die Löschung ist nicht geschehen (das Konto besteht): Merkzeichen
        // entfernen, nichts ändern. Der Nutzer kann sie erneut anstoßen.
        await deleter.marker.clear();
      case DeletionResume.unknown:
      case DeletionResume.localFailure:
        _clearMemory();
        _guided = null;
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
    // Gespeicherte Session (F2-5b1): vor dem ersten Senden, damit ein
    // Ende-Upsert einer älteren Session mit der nächsten Runde geht.
    await _restoreSession();
    await _restoreDailyCheckup();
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
  ///
  /// Mit dem Abschluss entsteht der Träger für Abschluss und Check-up (ohne
  /// Zeit, [SessionWay.checklist]; die Checklisten-Session des Tages ist die
  /// Session des Check-ups, Plan A8/A9). Eine abgeschlossene geführte Session
  /// desselben Tages bleibt dabei bestehen; eine laufende oder pausierte
  /// schließt vorzeitig (`ended_early`) und trägt selbst Abschluss und
  /// Check-up ([_closeGuidedEarly]).
  Future<PlanWrite> finishToday() async {
    if (!canWrite) return PlanWrite.blocked;
    final _PlanDay? ctx = _planDay();
    if (ctx == null) return PlanWrite.unavailable;
    // Haken vor dem Controller-Schritt erfassen (er kann den Tag wechseln).
    final Set<String> checkedBefore = controller.state.day.checked.toSet();
    final PlanStepResult step = controller.finishToday(
      forDay: ctx.day,
      listedItemIds: ctx.listedIds,
    );
    if (!step.applied) return PlanWrite.unchanged;
    final SessionState? running = guided;
    if (running != null && running.isActive && running.startDay == ctx.day) {
      await _closeGuidedEarly(running, checkedBefore);
    }
    _openChecklistClosing(ctx);
    await _persistSession();
    return PlanWrite.applied;
  }

  /// „Fertig für heute“ bei laufender oder pausierter geführter Session: Die
  /// Session schließt vorzeitig (Ende-Upsert `ended_early`, Haken von Heute
  /// zählen als erledigt) und öffnet denselben Abschluss samt Check-up wie
  /// nach dem Training (Titel „Geschafft“). In der Packliste steht noch nichts
  /// am Server: sie wird nur verworfen (dann trägt die Checkliste den
  /// Abschluss).
  Future<void> _closeGuidedEarly(
    SessionState running,
    Set<String> checked,
  ) async {
    if (running.phase == SessionPhase.packing) {
      _guided = null;
      _notify();
      return;
    }
    final SessionState ended = reduceSession(
      running,
      SessionEvent.end,
      clock(),
    );
    SessionState closed = ended.copyWith(
      phase: SessionPhase.finished,
      endQueued: true,
      checkupStage: CheckupStage.pending,
      progress: <ItemProgress>[
        for (int i = 0; i < ended.items.length; i++)
          checked.contains(ended.items[i].itemId) &&
                  ended.progress[i].outcome == ItemOutcome.open
              ? ItemProgress(
                  outcome: ItemOutcome.done,
                  setsTarget: ended.progress[i].setsTarget,
                  setsDone: ended.progress[i].setsTarget,
                )
              : ended.progress[i],
      ],
    );
    final String? unit =
        closed.unitId ??
        (running.startDay == controller.state.day.dayKey
            ? _unitCompletedToday()
            : null);
    if (unit != null) closed = closed.copyWith(unitId: unit);
    _guided = closed;
    _notify();
    await _tracked<void>(
      () => _queueEnd(_guidedHead(closed), closed, endedEarly: true),
    );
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
      pain: ctx.pain,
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
      pain: ctx.pain,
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
      pain: ctx.pain,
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
  // Geführte Session (Plan F2-5, Abschnitt 3 und 4; 8.5, RF-2, RF-3, E2)
  // -------------------------------------------------------------------------
  //
  // Jeder Schritt: (1) Schreibtor [canWrite] (zu: [PlanWrite.blocked], kein
  // Zustand geändert, nichts eingereiht); (2) Automat (`stepSession`) und
  // Controller-Weg (erledigte Übung wie ein Haken, `checkSessionItem`; Ende
  // der letzten Übung wie „Fertig für heute“), ohne `await` dazwischen;
  // (3) Einreihen in der Kette des Repositorys: Session-Upsert (beim Verlassen
  // der Packliste) vor Ergebnissen vor Ende-Upsert; (4) Speichern des
  // Zustands (`curaone.session.v1`). Eingereiht wird vor dem Speichern: Bricht
  // die App dazwischen ab, wiederholt die wiederhergestellte Session höchstens
  // einen Schritt, dessen Ergebnis dieselbe ID trägt (am Server ignoriert).
  //
  // Tag: Die Session trägt ihren Starttag; Ergebnisse, Ende-Upsert und
  // Abschluss gelten für ihn, auch nach Mitternacht. Der Tageswechsel schließt
  // die laufende Session nicht.
  //
  // „Beenden“ (E2) ist kein Abschluss: Ende-Upsert mit `ended_early = true`,
  // Erledigtes bleibt, der Tag bleibt offen, kein Wochenziel, kein Check-up.

  SessionState? _guided;

  /// Speicherschlange des Session-Dokuments (schreibt immer den jüngsten
  /// Stand, in Aufrufreihenfolge).
  Future<void> _sessionWrites = Future<void>.value();

  /// Aktuelle geführte Session dieser Bindung (laufend bzw. zuletzt
  /// abgeschlossen); `null` ohne Session.
  SessionState? get guided {
    final SessionState? g = _guided;
    if (g == null || g.patientId != controller.state.account?.patientId) {
      return null;
    }
    return g;
  }

  /// Eine Session läuft noch (Heute: „Training fortsetzen“ statt „Training
  /// starten“).
  bool get hasResumableSession => guided?.isActive ?? false;

  /// Startet die geführte Session ab der nächsten offenen Übung des
  /// angezeigten Tages (8.4): alle offenen Positionen in der Reihenfolge von
  /// Heute, mit Material zuerst die Packliste (A3). Liegt der Tag des
  /// Programms vor dem heutigen, gilt zuerst der Tageswechsel.
  ///
  /// [PlanWrite.unchanged]: Es läuft schon eine Session (fortsetzen) oder es
  /// gibt keine offene Übung. [PlanWrite.blocked]: Tor zu.
  /// [PlanWrite.unavailable]: kein Plan.
  Future<PlanWrite> startSession() async {
    if (!canWrite) return PlanWrite.blocked;
    if (hasResumableSession) return PlanWrite.unchanged;
    if (controller.state.day.dayKey != controller.today) {
      controller.checkDayChange();
    }
    final _PlanDay? ctx = _planDay();
    final String? patientId = controller.state.account?.patientId;
    if (ctx == null || patientId == null) return PlanWrite.unavailable;
    final List<String> checked = controller.state.day.checked;
    final List<SessionItem> items = <SessionItem>[
      for (final PlanItem i in ctx.listed)
        if (!checked.contains(i.id)) _sessionItem(ctx, i),
    ];
    if (items.isEmpty) return PlanWrite.unchanged;
    final bool withPacking = packingList(
      items: <({String itemId, String exerciseId})>[
        for (final SessionItem i in items)
          (itemId: i.itemId, exerciseId: i.exerciseId),
      ],
      exerciseById: ctx.framework.exerciseById,
    ).isNotEmpty;
    final SessionState created = SessionState.create(
      sessionId: newUuid(),
      patientId: patientId,
      startDay: ctx.day,
      now: clock(),
      streakAtStart: controller.state.streak,
      planId: ctx.plan.id,
      planVersion: ctx.plan.version,
      phaseId: ctx.plan.currentPhase?.id,
      items: items,
      withPacking: withPacking,
    );
    _guided = created;
    // Titelbilder im Hintergrund vorladen; der Start wartet nie darauf.
    _prefetchTitleImages(ctx.framework, items);
    _notify();
    await _afterStep(null, created, const <SessionCue>[]);
    return PlanWrite.applied;
  }

  void _prefetchTitleImages(Framework f, List<SessionItem> items) {
    final List<ExerciseImageRef> titles = <ExerciseImageRef>[];
    for (final SessionItem i in items) {
      final Exercise? e = f.exerciseById(i.exerciseId);
      final ExerciseImageRef? t = e == null ? null : titleImageOf(e);
      if (t != null) titles.add(t);
    }
    images.prefetch(titles);
  }

  /// Ein Ereignis der laufenden Session (Zähler, Timer, Pause, Überspringen,
  /// Schmerz melden, `tick` …). `end` geht an [endSession].
  /// [PlanWrite.unchanged]: das Ereignis bewirkt nichts (Doppeltipp, `tick`
  /// ohne Übergang). Erreicht die Session das Ende der letzten Übung, folgt
  /// [finishSession] im selben Schritt.
  Future<PlanWrite> sessionEvent(SessionEvent event) async {
    if (event.kind == SessionEventKind.end) return endSession();
    if (!canWrite) return PlanWrite.blocked;
    final SessionState? current = guided;
    if (current == null) return PlanWrite.unavailable;
    final SessionStep step = stepSession(current, event, clock());
    if (identical(step.state, current)) return PlanWrite.unchanged;
    _guided = step.state;
    _notify();
    await _afterStep(current, step.state, step.cues);
    return PlanWrite.applied;
  }

  /// Abschluss einer zu Ende geführten Session (letzte Übung erledigt oder
  /// übersprungen): wie „Fertig für heute“ für den Starttag (nur, wenn das
  /// Programm noch dieser Tag ist; nach Mitternacht zählt der Tag über die
  /// nachgetragenen Haken) und Ende-Upsert mit `streak_after`. Idempotent:
  /// der Ende-Upsert wird genau einmal eingereiht.
  Future<PlanWrite> finishSession() async {
    if (!canWrite) return PlanWrite.blocked;
    final SessionState? current = guided;
    if (current == null) return PlanWrite.unavailable;
    if (current.phase != SessionPhase.finished || current.endQueued) {
      return PlanWrite.unchanged;
    }
    final GuidedSession head = _guidedHead(current);
    _finishLocally(current);
    SessionState closed = current.copyWith(endQueued: true);
    if (closed.unitId == null &&
        current.startDay == controller.state.day.dayKey) {
      final String? unit = _unitCompletedToday();
      if (unit != null) closed = closed.copyWith(unitId: unit);
    }
    _guided = closed;
    _notify();
    await _tracked<void>(() => _queueEnd(head, closed, endedEarly: false));
    await _persistSession();
    return PlanWrite.applied;
  }

  /// „Beenden“ (E2): Ende-Upsert mit `ended_early = true`, Erledigtes bleibt,
  /// kein Abschluss; die Session wird verworfen (Heute zeigt wieder „Training
  /// starten“). In der Packliste (noch nichts am Server) wird nur verworfen.
  Future<PlanWrite> endSession() async {
    if (!canWrite) return PlanWrite.blocked;
    final SessionState? current = guided;
    if (current == null || !current.isActive) return PlanWrite.unchanged;
    final SessionState ended = reduceSession(
      current,
      SessionEvent.end,
      clock(),
    );
    final bool started = current.phase != SessionPhase.packing;
    _guided = null;
    _notify();
    if (started) {
      await _tracked<void>(
        () => _queueEnd(_guidedHead(ended), ended, endedEarly: true),
      );
    }
    await _persistSession();
    return PlanWrite.applied;
  }

  /// Packliste: tauscht die Übung [itemId], weil ihr Material fehlt (V2-45),
  /// wie Tauschen auf Heute ([swapItem]: Tor, nur freigegebene Positionen
  /// derselben Phase, Haken und Streak unberührt) und ersetzt sie in der
  /// Session an derselben Stelle. Nur im Abschnitt Packliste und am Starttag.
  PlanEdit swapPackingItem(String itemId) {
    if (!canWrite) return const PlanEdit(PlanWrite.blocked);
    final SessionState? current = guided;
    if (current == null) return const PlanEdit(PlanWrite.unavailable);
    final int index = current.items.indexWhere(
      (SessionItem i) => i.itemId == itemId,
    );
    if (current.phase != SessionPhase.packing || index < 0) {
      return const PlanEdit(PlanWrite.unchanged);
    }
    final PlanEdit edit = swapItem(itemId, forDay: current.startDay);
    final String? newId = edit.itemId;
    if (edit.write != PlanWrite.applied || newId == null) return edit;
    final _PlanDay? ctx = _planDay();
    final PlanItem? swapped = ctx?.plan.itemById(newId);
    if (ctx == null || swapped == null) return edit;
    _guided = reduceSession(
      current,
      SessionEvent.replaceItem(index, _sessionItem(ctx, swapped)),
      clock(),
    );
    _notify();
    unawaited(_persistSession());
    return edit;
  }

  /// Packliste der laufenden Session (leer ohne Session oder Framework).
  List<PackingEntry> packingEntries() {
    final SessionState? g = guided;
    final Framework? fw = _framework;
    if (g == null || fw == null) return const <PackingEntry>[];
    return packingList(
      items: <({String itemId, String exerciseId})>[
        for (final SessionItem i in g.items)
          (itemId: i.itemId, exerciseId: i.exerciseId),
      ],
      exerciseById: fw.exerciseById,
    );
  }

  /// Tausch-Ziel einer Übung der Packliste; `null`: kein Kandidat.
  PlanItem? packingSwapTargetFor(String itemId) {
    final SessionState? g = guided;
    if (g == null || g.startDay != controller.state.day.dayKey) return null;
    return swapTargetFor(itemId);
  }

  SessionItem _sessionItem(_PlanDay ctx, PlanItem i) {
    final PlanItem? v = releasedEasierVariantOf(
      plan: ctx.plan,
      localDay: ctx.day,
      itemId: i.id,
    );
    SessionItem of(PlanItem p, {SessionItem? variant}) => SessionItem.fromPlan(
      itemId: i.id,
      exerciseId: p.exerciseId,
      exerciseName: ctx.framework.exerciseById(p.exerciseId)?.name,
      sets: p.sets,
      reps: p.reps,
      durationSec: p.durationSec,
      pauseSec: p.pauseSec,
      weightKg: p.weightKg,
      variant: variant,
    );
    return of(i, variant: v == null ? null : of(v));
  }

  GuidedSession _guidedHead(SessionState s) => GuidedSession(
    sessionId: s.sessionId,
    planId: s.planId,
    planVersion: s.planVersion,
    phaseId: s.phaseId,
    localDay: s.startDay,
    startedAt: s.startedAt,
    items: <Json>[
      for (final SessionItem i in s.items)
        <String, Object?>{
          'plan_item_id': i.itemId,
          'exercise_id': i.exerciseId,
          'name': i.exerciseName,
          'sets': i.sets,
          'reps': i.reps,
          'duration_sec': i.durationSec,
        },
    ],
  );

  /// Gelistete Positionen des Starttags plus die der Session (die Session ist
  /// eine Momentaufnahme; eine inzwischen anders gefüllte Liste nimmt ihr
  /// nichts weg).
  List<String> _sessionListed(SessionState s, _PlanDay? ctx) => <String>{
    ...?ctx?.listedIds,
    for (final SessionItem i in s.items) i.itemId,
  }.toList();

  /// Controller-Weg einer erledigten Übung (synchron, vor jedem `await`).
  /// Liefert nach Mitternacht die Einheit des Starttags, die der Schritt
  /// nachgetragen hat; am Starttag `null` (dort liefert [_unitCompletedToday]
  /// die Einheit).
  String? _checkSessionItem(SessionState s, String itemId) {
    final Framework? fw = _framework;
    if (fw == null) return null;
    final AppState st = controller.state;
    if (st.day.dayKey == s.startDay) {
      final _PlanDay? ctx = _planDay();
      controller.checkSessionItem(
        startDay: s.startDay,
        itemId: itemId,
        listedItemIds: _sessionListed(s, ctx),
        unitToComplete: ctx?.unitToComplete,
        streakAtStart: s.streakAtStart,
      );
      return null;
    }
    final String? unit = derivePath(
      demo: false,
      framework: fw,
      injuryDate: null,
      completedUnitIds: st.path.completedUnitIds,
      today: s.startDay,
    ).unitToComplete;
    final PlanStepResult step = controller.checkSessionItem(
      startDay: s.startDay,
      itemId: itemId,
      listedItemIds: const <String>[],
      unitToComplete: unit,
      streakAtStart: s.streakAtStart,
    );
    return step.applied ? unit : null;
  }

  /// Einheit, die der erste Haken des Tages am Tag des Programms erledigt hat
  /// (gegenüber der Rücknahmebasis neu erledigt); `null`, wenn unbekannt.
  String? _unitCompletedToday() {
    final AppState st = controller.state;
    final base = st.day.undoBase;
    if (base == null) return null;
    for (final String id in st.path.completedUnitIds) {
      if (!base.completedUnitIds.contains(id)) return id;
    }
    return null;
  }

  /// Abschluss am Starttag (wie „Fertig für heute“); nach einem Tageswechsel
  /// wirkungslos (das Programm des Starttags gibt es nicht mehr).
  void _finishLocally(SessionState s) {
    if (controller.state.day.dayKey != s.startDay) return;
    controller.finishToday(
      forDay: s.startDay,
      listedItemIds: _sessionListed(s, _planDay()),
    );
  }

  /// Laufende Schritte der Session (Einreihen von Start, Ergebnissen und
  /// Ende). Der Check-up wartet darauf ([_stepsIdle]), damit er nie vor dem
  /// Ende-Upsert eingereiht wird.
  int _stepsRunning = 0;
  final List<Completer<void>> _idleWaiters = <Completer<void>>[];

  Future<void> _stepsIdle() {
    if (_stepsRunning == 0) return Future<void>.value();
    final Completer<void> c = Completer<void>();
    _idleWaiters.add(c);
    return c.future;
  }

  Future<T> _tracked<T>(Future<T> Function() body) async {
    _stepsRunning++;
    try {
      return await body();
    } finally {
      _stepsRunning--;
      if (_stepsRunning == 0) {
        final List<Completer<void>> waiting = List<Completer<void>>.of(
          _idleWaiters,
        );
        _idleWaiters.clear();
        for (final Completer<void> c in waiting) {
          c.complete();
        }
      }
    }
  }

  /// Folgen eines Schritts von [before] (`null`: neu angelegt) nach [after].
  Future<void> _afterStep(
    SessionState? before,
    SessionState after,
    List<SessionCue> stepCues,
  ) => _tracked<void>(() => _afterStepBody(before, after, stepCues));

  Future<void> _afterStepBody(
    SessionState? before,
    SessionState after,
    List<SessionCue> stepCues,
  ) async {
    cues?.emitAll(stepCues);
    final List<SessionResult> results = before == null
        ? const <SessionResult>[]
        : newResults(before, after);
    // Controller zuerst, synchron (wie `checkItem`).
    String? lateUnit;
    bool anyDone = false;
    for (final SessionResult r in results) {
      if (r.outcome != ItemOutcome.done) continue;
      anyDone = true;
      lateUnit ??= _checkSessionItem(after, r.itemId);
    }
    final bool finishedNow =
        after.phase == SessionPhase.finished &&
        !after.endQueued &&
        before?.phase != SessionPhase.finished;
    if (finishedNow) _finishLocally(after);
    // Einheit des Trainings für die Belohnung im Abschluss (einmal).
    SessionState current = after;
    if (current.unitId == null && (anyDone || finishedNow)) {
      final String? unit =
          lateUnit ??
          (current.startDay == controller.state.day.dayKey
              ? _unitCompletedToday()
              : null);
      if (unit != null) {
        current = current.copyWith(unitId: unit);
        _guided = current;
      }
    }
    if (finishedNow) {
      _guided = current.copyWith(endQueued: true);
      _notify();
    }
    final bool startedNow =
        after.phase != SessionPhase.packing &&
        (before == null || before.phase == SessionPhase.packing);

    final RecordRepository? repo = records;
    final GuidedSession head = _guidedHead(after);
    final List<Future<Object?>> queued = <Future<Object?>>[
      if (repo != null && startedNow) repo.startGuided(head),
      if (repo != null)
        for (final SessionResult r in results)
          repo.recordExercise(
            session: head,
            planItemId: r.itemId,
            done: r.outcome == ItemOutcome.done,
            exerciseId: r.exerciseId,
            exerciseName: r.exerciseName,
            setsDone: r.setsDone,
            repsDone: r.repsDone,
          ),
    ];
    for (final Future<Object?> f in queued) {
      try {
        await f;
      } on Object catch (e) {
        debugPrint('Session-Eintrag nicht gespeichert: ${e.runtimeType}');
      }
    }
    if (finishedNow) await _queueEnd(head, after, endedEarly: false);
    await _persistSession();
  }

  Future<void> _queueEnd(
    GuidedSession head,
    SessionState s, {
    required bool endedEarly,
    bool withStreak = true,
  }) async {
    final RecordRepository? repo = records;
    if (repo == null) return;
    try {
      await repo.endGuided(
        session: head,
        endedAt: s.updatedAt,
        activeSeconds: s.activeMs ~/ 1000,
        endedEarly: endedEarly,
        streakAfter: withStreak ? controller.state.streak.count : null,
      );
    } on Object catch (e) {
      debugPrint('Session-Ende nicht gespeichert: ${e.runtimeType}');
    }
  }

  /// Speichert den aktuellen Stand der Session (ohne Session: entfernt das
  /// Dokument). Bei geschlossenem Tor wird nichts geschrieben (nach „Alles
  /// löschen“ darf kein Dokument zurückkommen), nur entfernt.
  Future<void> _persistSession() {
    final Future<void> run = _sessionWrites.then((_) async {
      final SessionState? g = guided;
      try {
        if (g == null) {
          await sessionStore.clear();
        } else if (canWrite) {
          await sessionStore.save(g);
        }
      } on Object catch (e) {
        debugPrint('Session nicht gespeichert: ${e.runtimeType}');
      }
    });
    _sessionWrites = run;
    return run;
  }

  /// Verwirft die Session im Arbeitsspeicher und im Speicher (Löschen,
  /// gelöste Bindung, Neubindung an einen anderen Patienten).
  Future<void> _dropSession() {
    _guided = null;
    return _persistSession();
  }

  /// Beim Start (Plan 8.5, A6, L4-A13): gespeicherte Session desselben
  /// Patienten und desselben Tages pausiert wiederherstellen; eine laufende
  /// eines älteren Tages mit `ended_early` beenden (Ende-Upsert zur Zeit der
  /// letzten Änderung, kein Abschluss) und verwerfen; anderes Konto:
  /// verwerfen. Eine abgeschlossene Session desselben Tages bleibt (Abschluss
  /// und Check-up, F2-5c1), ältere werden verworfen.
  Future<void> _restoreSession() async {
    SessionState? stored;
    try {
      stored = await sessionStore.load();
    } on Object catch (e) {
      debugPrint('Session nicht gelesen: ${e.runtimeType}');
    }
    if (stored == null) return;
    final String? patientId = controller.state.account?.patientId;
    if (patientId == null || stored.patientId != patientId) {
      await _dropSession();
      return;
    }
    final LocalDay today = controller.state.day.dayKey;
    final bool sameDay = stored.startDay == today;
    // Ein abgeschlossenes Dokument bleibt auch nach Mitternacht, solange sein
    // Check-up-Eintrag (Tag von „Später“ bzw. Speichern) auf Heute steht.
    final bool checkupToday = stored.checkupDay == today;
    if (stored.isActive) {
      if (sameDay) {
        _guided = restorePaused(stored);
        _notify();
        await _persistSession();
        return;
      }
      if (stored.phase != SessionPhase.packing) {
        final SessionState ended = reduceSession(
          stored,
          SessionEvent.end,
          stored.updatedAt,
        );
        await _queueEnd(
          _guidedHead(ended),
          ended,
          endedEarly: true,
          withStreak: false,
        );
      }
      await _dropSession();
      return;
    }
    if (stored.phase == SessionPhase.finished && !stored.endQueued) {
      // Abgebrochen zwischen Abschluss und Ende-Upsert.
      if (sameDay) {
        _finishLocally(stored);
        final String? unit = stored.unitId ?? _unitCompletedToday();
        if (unit != null) stored = stored.copyWith(unitId: unit);
      }
      await _queueEnd(
        _guidedHead(stored),
        stored,
        endedEarly: false,
        withStreak: sameDay,
      );
      stored = stored.copyWith(endQueued: true);
    }
    if (stored.phase == SessionPhase.finished && (sameDay || checkupToday)) {
      // Der Abschluss war beim Beenden der App noch offen: der Check-up wird
      // auf Heute angeboten (wie „Später“).
      if (stored.checkupStage == CheckupStage.pending) {
        stored = stored.copyWith(
          checkupStage: CheckupStage.later,
          checkupDay: today,
        );
      }
      _guided = stored;
      _notify();
      await _persistSession();
      return;
    }
    await _dropSession();
  }

  // -------------------------------------------------------------------------
  // Abschluss und Check-up nach der Einheit (F2-5c1; Plan 8.6, A8, A9, A12)
  // -------------------------------------------------------------------------
  //
  // Beide Wege (Ende der Session, „Fertig für heute“) lassen ein
  // abgeschlossenes Session-Dokument zurück ([guided] mit Phase `finished`);
  // es trägt den Check-up-Stand ([SessionState.checkupStage]/`checkupDay`,
  // „Später“ bis Tagesende) und wird mit der Session gespeichert und
  // gelöscht. Der Check-up geht über `RecordRepository.submitCheckup` (Tor,
  // Kette `_inTurn`, stabile ID aus der Session-ID).

  /// Der Abschluss ist offen (noch weder „Später“ noch gespeichert).
  bool get hasPendingAbschluss {
    final SessionState? g = guided;
    return g != null &&
        g.phase == SessionPhase.finished &&
        g.checkupStage == CheckupStage.pending;
  }

  /// Sicht des Abschlusses der zuletzt abgeschlossenen Session (beide Wege);
  /// `null` ohne abgeschlossene Session. Der Pfad ist der von heute
  /// ([derivedPath]), die erledigte Einheit zählt darin schon mit.
  AbschlussView? abschluss() {
    final SessionState? g = guided;
    if (g == null || g.phase != SessionPhase.finished) return null;
    final DerivedPath path = derivedPath();
    return AbschlussView.fromSession(
      g,
      model: path.model,
      fallbackWeek: path.week,
      streakDays: controller.state.streak.count,
    );
  }

  /// Entwurf für das Sheet „Wie lief’s?“; `null` ohne abgeschlossene Session
  /// oder wenn der Check-up dieser Session schon gespeichert ist (höchstens
  /// einer je Session).
  CheckupDraft? checkupDraft() {
    final SessionState? g = guided;
    if (g == null ||
        g.phase != SessionPhase.finished ||
        g.checkupStage == CheckupStage.submitted) {
      return null;
    }
    return CheckupDraft.forSession(g);
  }

  /// Der Eintrag zur Einheit auf Heute (Brief 7): `null` ohne Eintrag (kein
  /// Abschluss, Abschluss noch offen, anderer Tag als der von „Später“ bzw.
  /// Speichern: Tagesende). Gespeichert: Zustand aus der Warteschlange
  /// (`sending`, nach Fehlversuch oder gehalten `waiting`, danach `sent`).
  CheckupEntry? checkupEntry() {
    final SessionState? g = guided;
    if (g == null ||
        g.phase != SessionPhase.finished ||
        g.checkupDay != controller.today) {
      return null;
    }
    switch (g.checkupStage) {
      case CheckupStage.pending:
        return null;
      case CheckupStage.later:
        return CheckupEntry(
          status: CheckupEntryStatus.offered,
          sessionId: g.sessionId,
        );
      case CheckupStage.submitted:
        final String id = checkupIdFor(g.sessionId);
        OutboxEntry? queued;
        for (final OutboxEntry e in sender.outbox.entries) {
          if (e.kind == OutboxKind.sessionCheckupSubmit &&
              e.payload['id'] == id) {
            queued = e;
          }
        }
        final CheckupEntryStatus status = queued == null
            ? CheckupEntryStatus.sent
            : (queued.attempts > 0 || queued.isBlocked || queued.deferred
                  ? CheckupEntryStatus.waiting
                  : CheckupEntryStatus.sending);
        return CheckupEntry(status: status, sessionId: g.sessionId);
    }
  }

  /// „Später“ (und Schließen des Abschlusses): der Check-up bleibt bis zum
  /// Ende des heutigen Kalendertags auf Heute stehen (A12). Tor zuerst
  /// ([PlanWrite.blocked]); [PlanWrite.unchanged]: kein offener Abschluss
  /// (Doppeltipp, schon „Später“ oder gespeichert).
  Future<PlanWrite> postponeCheckup() async {
    if (!canWrite) return PlanWrite.blocked;
    final SessionState? current = guided;
    if (current == null) return PlanWrite.unavailable;
    if (current.phase != SessionPhase.finished ||
        current.checkupStage != CheckupStage.pending) {
      return PlanWrite.unchanged;
    }
    _guided = current.copyWith(
      checkupStage: CheckupStage.later,
      checkupDay: controller.today,
    );
    _notify();
    await _persistSession();
    return PlanWrite.applied;
  }

  /// „Speichern“ im Sheet „Wie lief’s?“: reiht genau einen
  /// `session_checkup_submit` ein (stabile ID aus der Session-ID, A8).
  ///
  /// Reihenfolge: (1) Schreibtor [canWrite] (zu: [PlanWrite.blocked], nichts
  /// geändert); (2) Prüfungen ([PlanWrite.unchanged]: Entwurf ohne
  /// Pflichtantwort, Entwurf einer anderen Session, Session nicht
  /// abgeschlossen, Check-up schon gespeichert — ein Doppeltipp reiht nichts
  /// doppelt ein); (3) Zustand `submitted` mit dem heutigen Tag, ohne `await`
  /// davor; (4) Warten, bis Start, Ergebnisse und Ende der Session eingereiht
  /// sind (der Check-up steht nie vor ihnen); (5) `RecordRepository` (Tor noch
  /// einmal, Kette `_inTurn`); (6) Speichern des Dokuments. Scheitert nur das
  /// Speichern der Warteschlange, bleibt der Eintrag im Arbeitsspeicher und
  /// wird gesendet (`debugPrint` ohne Inhalt). Schließt das Tor zwischen (3)
  /// und (5), wird der Zustand zurückgenommen ([PlanWrite.blocked]).
  Future<PlanWrite> submitSessionCheckup(CheckupDraft draft) async {
    if (!canWrite) return PlanWrite.blocked;
    final SessionState? current = guided;
    if (current == null) return PlanWrite.unavailable;
    final int? rating = draft.rating;
    final RecordRepository? repo = records;
    if (repo == null) return PlanWrite.unavailable;
    if (rating == null ||
        draft.sessionId != current.sessionId ||
        current.phase != SessionPhase.finished ||
        current.checkupStage == CheckupStage.submitted) {
      return PlanWrite.unchanged;
    }
    final CheckupStage before = current.checkupStage;
    final LocalDay? beforeDay = current.checkupDay;
    final List<Json> items = draft.toItems();
    _guided = current.copyWith(
      checkupStage: CheckupStage.submitted,
      checkupDay: controller.today,
    );
    _notify();
    await _stepsIdle();
    bool queued = false;
    final _PlanDay? ctx = current.way == SessionWay.checklist
        ? _planDay()
        : null;
    final bool useCtx = ctx != null && ctx.day == current.startDay;
    try {
      queued = await repo.submitCheckup(
        sessionId: current.sessionId,
        localDay: current.startDay,
        rating: rating,
        items: items,
        checklistPlan: useCtx ? ctx.plan : null,
        checklistItems: useCtx ? ctx.listed : const <PlanItem>[],
        checklistFramework: useCtx ? ctx.framework : null,
      );
    } on Object catch (e) {
      // Der Eintrag steht schon in der Warteschlange im Arbeitsspeicher.
      queued = true;
      debugPrint('Check-up nicht gespeichert (bleibt lokal): ${e.runtimeType}');
    }
    if (!queued) {
      final SessionState? now = _guided;
      if (now != null &&
          now.sessionId == current.sessionId &&
          now.checkupStage == CheckupStage.submitted) {
        _guided = now.copyWith(
          checkupStage: before,
          checkupDay: beforeDay,
          clearCheckupDay: beforeDay == null,
        );
        _notify();
      }
      await _persistSession();
      return PlanWrite.blocked;
    }
    await _persistSession();
    return PlanWrite.applied;
  }

  /// Träger von Abschluss und Check-up für „Fertig für heute“ (ohne Zeit):
  /// die Checklisten-Session des Tages mit den abgehakten Positionen. Eine
  /// geführte Session desselben Tages bleibt unangetastet; ein früheres
  /// Dokument derselben Checklisten-Session (Haken zurück, erneut „Fertig“)
  /// behält seinen Check-up-Stand.
  void _openChecklistClosing(_PlanDay ctx) {
    final String? patientId = controller.state.account?.patientId;
    final RecordRepository? repo = records;
    if (patientId == null || repo == null || ctx.listed.isEmpty) return;
    final SessionState? existing = guided;
    if (existing != null &&
        existing.startDay == ctx.day &&
        existing.way == SessionWay.guided) {
      return;
    }
    final String sessionId = repo.checklistSessionId(ctx.day);
    final bool same = existing != null && existing.sessionId == sessionId;
    final Set<String> checked = controller.state.day.checked.toSet();
    _guided = SessionState.closedChecklist(
      sessionId: sessionId,
      patientId: patientId,
      startDay: ctx.day,
      now: clock(),
      streak: controller.state.streak,
      planId: ctx.plan.id,
      planVersion: ctx.plan.version,
      phaseId: ctx.plan.currentPhase?.id,
      items: <SessionItem>[
        for (final PlanItem i in ctx.listed) _sessionItem(ctx, i),
      ],
      doneItemIds: checked,
      unitId: _unitCompletedToday(),
      checkupStage: same ? existing.checkupStage : CheckupStage.pending,
      checkupDay: same ? existing.checkupDay : null,
    );
    _notify();
  }

  // -------------------------------------------------------------------------
  // Tages-Check-up (Plan F2-6, 8.6, 8.7; Brief-Ergänzung 5, Teil A)
  // -------------------------------------------------------------------------
  //
  // Ein Dokument je Tag (`curaone.checkup.v1`, [checkupStore]): Stufe
  // (Wegklicken nur lokal, B-22), die heutigen Antworten (Kürzung und Hinweis
  // wirken offline und nach Neustart) und der feste Hinweis nach
  // `warning_raised = true`. Ein Dokument eines anderen Tages gilt nicht
  // (die Antworten gelten nur für ihren Tag; am nächsten Tag ist die Karte
  // wieder offen und der Hinweis weg).
  //
  // Senden (Muster `submitSessionCheckup`): (1) Tor [canWrite], (2) Prüfungen,
  // (3) Zustand zuerst (ohne `await` davor), (4) `RecordRepository`
  // (Tor noch einmal unmittelbar vor dem Einreihen, Kette `_inTurn`), bei
  // geschlossenem Tor Rücknahme, (5) Speichern des Dokuments. Eingereiht wird
  // vor dem Speichern; bricht die App dazwischen ab, stellt [start] den
  // Zustand aus dem Eintrag der Warteschlange wieder her. Auf Schritte der
  // geführten Session wartet der Tages-Check-up nicht (er hängt an keiner
  // Session).
  //
  // Tag: Der Check-up trägt den Tag, an dem das Sheet geöffnet wurde
  // ([DailyCheckupDraft.localDay]). Wechselt der Tag vor dem Senden, wird er
  // für den alten Tag eingereiht (die Warteschlange stellt
  // `invalid_local_day` zurück); die heutige Karte bleibt offen.
  //
  // Rückkanal: Der Sender meldet den gesendeten Eintrag mit `warning_raised`
  // ([OutboxDelivery]); nur beim ersten Übergang nach `done` wird der
  // Hinweis gesetzt (`DailyCheckupDay.markSent`). `already_submitted` gilt
  // als Erfolg ohne Hinweis. Geht die Antwort verloren (App beendet), wird
  // der Hinweis nicht nachgeholt (Plan E4). Keine Werte in Logs.

  DailyCheckupDay? _daily;

  /// IDs der Tages-Check-ups, deren Einreihen gerade läuft (Status
  /// „Wird gesendet“, bevor der Eintrag in der Warteschlange steht).
  final Set<String> _dailySubmitting = <String>{};

  /// In diesem Prozess eingereichte Check-ups eines früheren Tages (Sheet über
  /// Mitternacht offen): ein zweites Senden desselben Entwurfs reiht nichts
  /// mehr ein, auch wenn der Eintrag die Warteschlange schon verlassen hat.
  final Set<String> _dailyLate = <String>{};

  /// Speicherschlange des Check-up-Dokuments (jüngster Stand, in
  /// Aufrufreihenfolge).
  Future<void>? _dailyWrites;

  /// Zustand des heutigen Tages-Check-ups; `null` ohne Bindung. Die Stufe
  /// `sending`/`waiting` folgt der Warteschlange (nach einem Fehlversuch,
  /// zurückgestellt oder gehalten: `waiting`), ein nicht mehr eingereihter
  /// beantworteter Check-up gilt als gesendet.
  DailyCheckupDay? get dailyCheckup {
    final String? patientId = controller.state.account?.patientId;
    if (patientId == null) return null;
    final LocalDay today = controller.today;
    final DailyCheckupDay? stored = _daily;
    if (stored == null && !_started) return null;
    if (stored == null || stored.day != today) {
      return DailyCheckupDay.open(today);
    }
    if (stored.stage != DailyCheckupStage.sending &&
        stored.stage != DailyCheckupStage.waiting) {
      return stored;
    }
    final String id = dailyCheckupIdFor(patientId, today);
    final OutboxEntry? queued = _queuedDaily(id);
    final DailyCheckupStage stage;
    if (queued != null) {
      stage = queued.attempts > 0 || queued.deferred || queued.isBlocked
          ? DailyCheckupStage.waiting
          : DailyCheckupStage.sending;
    } else if (_dailyDiscarded.contains(id)) {
      // Dauerhaft nicht angekommen: keine Karte „Gesendet“; der Hinweis auf
      // Heute (`lostDailyCount`) sagt es.
      return DailyCheckupDay(
        day: stored.day,
        stage: DailyCheckupStage.dismissed,
        warningNotice: stored.warningNotice,
      );
    } else {
      stage = _dailySubmitting.contains(id)
          ? DailyCheckupStage.sending
          : DailyCheckupStage.done;
    }
    if (stage == stored.stage) return stored;
    return DailyCheckupDay(
      day: stored.day,
      stage: stage,
      answers: stored.answers,
      warningNotice: stored.warningNotice,
    );
  }

  /// Der feste Hinweis nach `warning_raised = true` steht auf Heute
  /// (bis Tagesende bzw. Quittung).
  bool get showsDailyWarning => dailyCheckup?.warningNotice ?? false;

  /// Schmerz des Tages-Check-ups für den Tag des Programms
  /// (`state.day.dayKey`, normalerweise heute) für die Kürzung (8.7, E8):
  /// `null` ohne Check-up, vor dem Senden des Sheets oder für einen anderen
  /// Tag. Ein Check-up von gestern kürzt heute nie.
  int? get todayPain {
    if (controller.state.account == null) return null;
    return _daily?.painFor(controller.state.day.dayKey);
  }

  /// Das Tagesprogramm ist heute gekürzt („Heute etwas kürzer“): Schmerz ab
  /// der Schwelle **und** die Liste ändert sich dadurch.
  bool get isTodayShortened {
    final Plan? plan = _framework?.plan;
    final int? pain = todayPain;
    if (plan == null || pain == null) return false;
    final AppState s = controller.state;
    return plan_training.isTodayShortened(
      plan: plan,
      day: s.day,
      timeChoice: s.prefs.timeChoice,
      pain: pain,
    );
  }

  OutboxEntry? _queuedDaily(String id) {
    for (final OutboxEntry e in sender.outbox.entries) {
      if (e.kind == OutboxKind.dailyCheckupSubmit && e.payload['id'] == id) {
        return e;
      }
    }
    return null;
  }

  /// „Fertig“ im Sheet: reiht genau einen `daily_checkup_submit` ein (ID aus
  /// Patient und Tag des Öffnens), offline gleich. Siehe Kopf des Abschnitts.
  ///
  /// [PlanWrite.blocked]: Tor zu (vorher oder vor dem Einreihen; der Zustand
  /// ist dann zurückgenommen). [PlanWrite.unchanged]: Entwurf unvollständig,
  /// Tag in der Zukunft, heute schon beantwortet (Doppeltipp reiht nichts
  /// doppelt ein). [PlanWrite.unavailable]: keine Bindung.
  Future<PlanWrite> submitDailyCheckup(DailyCheckupDraft draft) async {
    if (!canWrite) return PlanWrite.blocked;
    final RecordRepository? repo = records;
    final String? patientId = controller.state.account?.patientId;
    if (repo == null || patientId == null) return PlanWrite.unavailable;
    final DailyCheckupAnswers? answers = draft.answers;
    if (answers == null) return PlanWrite.unchanged;
    final LocalDay today = controller.today;
    final LocalDay day = draft.localDay;
    if (day.isAfter(today)) return PlanWrite.unchanged;
    final String id = dailyCheckupIdFor(patientId, day);
    DailyCheckupDay? before;
    DailyCheckupDay? after;
    if (day == today) {
      final DailyCheckupDay current = dailyCheckup ?? DailyCheckupDay.open(day);
      if (!current.canAnswer || _dailySubmitting.contains(id)) {
        return PlanWrite.unchanged;
      }
      before = _daily;
      after = current.answered(answers);
      _daily = after;
    } else if (_dailySubmitting.contains(id) ||
        _dailyLate.contains(id) ||
        _queuedDaily(id) != null) {
      // Sheet über Mitternacht offen: gilt für den Tag des Öffnens; die
      // heutige Karte bleibt unberührt.
      return PlanWrite.unchanged;
    }
    _dailySubmitting.add(id);
    _notify();
    bool queued;
    try {
      queued = await repo.submitDailyCheckup(draft);
    } on Object catch (e) {
      // Der Eintrag steht schon in der Warteschlange im Arbeitsspeicher.
      queued = true;
      debugPrint('Check-up nicht gespeichert (bleibt lokal): ${e.runtimeType}');
    } finally {
      _dailySubmitting.remove(id);
    }
    if (!queued) {
      if (after != null && identical(_daily, after)) {
        _daily = before;
        _notify();
      }
      return PlanWrite.blocked;
    }
    if (after == null) _dailyLate.add(id);
    _notify();
    if (after != null) await _persistDaily();
    return PlanWrite.applied;
  }

  /// „Heute nicht“: nur lokal bis zum nächsten Tag (B-22); nichts in der
  /// Warteschlange. Tor zuerst; [PlanWrite.unchanged], wenn die Karte nicht
  /// offen ist (Doppeltipp, schon beantwortet).
  Future<PlanWrite> dismissDailyCheckup() async {
    if (!canWrite) return PlanWrite.blocked;
    final DailyCheckupDay? current = dailyCheckup;
    if (current == null) return PlanWrite.unavailable;
    final DailyCheckupDay next = current.dismiss();
    if (identical(next, current)) return PlanWrite.unchanged;
    _daily = next;
    _notify();
    await _persistDaily();
    return PlanWrite.applied;
  }

  /// „Rückgängig“ nach „Heute nicht“ (Ergänzung 5, 2.3): die Karte steht
  /// wieder da. Nur lokal, nichts in der Warteschlange. Tor zuerst;
  /// [PlanWrite.unchanged], wenn die Karte nicht weggeklickt ist (inzwischen
  /// beantwortet, anderer Tag).
  Future<PlanWrite> reopenDailyCheckup() async {
    if (!canWrite) return PlanWrite.blocked;
    final DailyCheckupDay? current = dailyCheckup;
    if (current == null) return PlanWrite.unavailable;
    final DailyCheckupDay next = current.reopen();
    if (identical(next, current)) return PlanWrite.unchanged;
    _daily = next;
    _notify();
    await _persistDaily();
    return PlanWrite.applied;
  }

  /// Quittiert den festen Hinweis (nur lokal). Tor zuerst;
  /// [PlanWrite.unchanged] ohne offenen Hinweis.
  Future<PlanWrite> acknowledgeDailyWarning() async {
    if (!canWrite) return PlanWrite.blocked;
    final DailyCheckupDay? current = _daily;
    if (current == null ||
        current.day != controller.today ||
        !current.warningNotice) {
      return PlanWrite.unchanged;
    }
    _daily = current.acknowledgeNotice();
    _notify();
    await _persistDaily();
    return PlanWrite.applied;
  }

  /// Der Sender meldet einen gesendeten Tages-Check-up (synchron). Nur der
  /// Check-up des gespeicherten Tages dieser Bindung wechselt nach `done`;
  /// bei `warning_raised` steht der Hinweis (einmal je Check-up).
  void _onDailyCheckupDelivered(OutboxDelivery delivery) {
    if (!canWrite) return;
    final String? patientId = controller.state.account?.patientId;
    final DailyCheckupDay? current = _daily;
    if (patientId == null || current == null) return;
    final OutboxEntry entry = delivery.entry;
    if (entry.payload['id'] != dailyCheckupIdFor(patientId, current.day)) {
      return;
    }
    final DailyCheckupDay next = current.markSent(
      warningRaised: delivery.answer.warningRaised,
    );
    if (identical(next, current)) return;
    _daily = next;
    _notify();
    unawaited(_persistDaily());
  }

  /// Beim Start (nach dem Laden des Zustands, gebunden): Dokument des heutigen
  /// Tages lesen und mit der Warteschlange abgleichen. Steht der heutige
  /// Check-up in der Warteschlange, das Dokument aber nicht (Abbruch zwischen
  /// Einreihen und Speichern), gilt er als beantwortet (Antworten aus dem
  /// Eintrag); ist ein beantworteter nicht mehr eingereiht, gilt er als
  /// gesendet (ohne Hinweis, E4).
  Future<void> _restoreDailyCheckup() async {
    final String? patientId = controller.state.account?.patientId;
    if (patientId == null) return;
    final LocalDay today = controller.today;
    DailyCheckupDay? stored;
    try {
      stored = await checkupStore.load(today);
    } on Object catch (e) {
      debugPrint('Check-up nicht gelesen: ${e.runtimeType}');
    }
    DailyCheckupDay? day = stored;
    final OutboxEntry? queued = _queuedDaily(
      dailyCheckupIdFor(patientId, today),
    );
    if (queued != null && (day == null || day.canAnswer)) {
      try {
        day = (day ?? DailyCheckupDay.open(today)).answered(
          DailyCheckupAnswers.fromJson(queued.payload),
        );
      } on Object catch (e) {
        debugPrint('Check-up-Eintrag nicht lesbar: ${e.runtimeType}');
      }
    } else if (queued == null &&
        day != null &&
        (day.stage == DailyCheckupStage.sending ||
            day.stage == DailyCheckupStage.waiting)) {
      day = day.markSent();
    }
    _daily = day;
    if (!identical(day, stored)) await _persistDaily();
    _notify();
  }

  /// Speichert das Check-up-Dokument (ohne: entfernt es). Bei geschlossenem
  /// Tor wird nichts geschrieben, nur entfernt (wie das Session-Dokument).
  Future<void> _persistDaily() {
    final Future<void>? previous = _dailyWrites;
    Future<void> body() async {
      final DailyCheckupDay? d = _daily;
      try {
        if (d == null) {
          await checkupStore.clear();
        } else if (canWrite) {
          await checkupStore.save(d);
        }
      } on Object catch (e) {
        debugPrint('Check-up nicht gespeichert: ${e.runtimeType}');
      }
    }

    // Ohne laufenden Schreibvorgang sofort (in der Zone des Aufrufers), sonst
    // danach; die Kette endet mit dem letzten Vorgang.
    final Future<void> run = previous == null
        ? body()
        : previous.then((_) => body());
    _dailyWrites = run;
    unawaited(
      run.then<void>((_) {
        if (identical(_dailyWrites, run)) _dailyWrites = null;
      }),
    );
    return run;
  }

  /// Verwirft den Tages-Check-up im Arbeitsspeicher und im Speicher (Löschen,
  /// gelöste Bindung, Neubindung an einen anderen Patienten).
  Future<void> _dropDailyCheckup() {
    _daily = null;
    _dailySubmitting.clear();
    _dailyLate.clear();
    return _persistDaily();
  }

  // -------------------------------------------------------------------------
  // Frage an meinen Physio (Plan F2-6, 8.8; Brief-Ergänzung 5, Teil B)
  // -------------------------------------------------------------------------

  /// Eigene Fragen mit Status, neueste zuerst (Server, gesendet noch nicht
  /// neu geladen, Warteschlange; `question_view.dart`). Leer ohne Bindung.
  /// Aktualisieren über [refreshFramework] (Öffnen, „Aktualisieren“).
  List<qv.QuestionEntry> questionEntries() {
    final String? patientId = controller.state.account?.patientId;
    if (patientId == null) return const <qv.QuestionEntry>[];
    return qv.questionEntries(
      server: _framework?.questions ?? const <PatientQuestion>[],
      sent: <OutboxEntry>[
        for (final _SentEntry s in _sentQuestions)
          if (s.patientId == patientId) s.entry,
      ],
      outbox: sender.outbox,
    );
  }

  /// Zahl der Profil-Zeile: offene und nicht gesendete Fragen.
  int get openQuestionCount => qv.openQuestionCount(questionEntries());

  /// Stellt eine Frage an den Physio: reiht genau einen `question_submit`
  /// ein (neue ID je Frage), offline gleich; die Frage steht sofort in
  /// [questionEntries]. Tor zuerst ([PlanWrite.blocked], nichts eingereiht),
  /// dann `RecordRepository.submitQuestion` (Tor noch einmal unmittelbar vor
  /// dem Einreihen). [PlanWrite.unchanged]: leer oder länger als
  /// `kQuestionMaxLength` Zeichen (getrimmt gezählt, wie die Oberfläche sie
  /// sendet: [text] kommt dort schon ohne Leerraum am Rand an). Der Text geht
  /// unverändert an den Server und nie in Logs. Ein Doppeltipp stellt zwei
  /// Fragen (die Oberfläche leert das Feld nach dem ersten Senden).
  Future<QuestionWrite> askPhysio(String text) async {
    if (!canWrite) return const QuestionWrite(PlanWrite.blocked);
    final RecordRepository? repo = records;
    if (repo == null) return const QuestionWrite(PlanWrite.unavailable);
    if (!qv.isSendableQuestion(text)) {
      return const QuestionWrite(PlanWrite.unchanged);
    }
    final String id = newUuid();
    final Future<bool> queued = repo.submitQuestion(questionId: id, text: text);
    try {
      if (!await queued) return const QuestionWrite(PlanWrite.blocked);
    } on Object catch (e) {
      debugPrint('Frage nicht gespeichert (bleibt lokal): ${e.runtimeType}');
    }
    // Gesendet: der Entwurf mit genau diesem Text ist erledigt (ein
    // inzwischen neu getippter Text bleibt).
    if (_questionDraft?.trim() == text.trim()) {
      _questionDraft = '';
      unawaited(_persistQuestionDraft());
    }
    return QuestionWrite(PlanWrite.applied, questionId: id);
  }

  // Entwurf der Frage (UI-L5-36): im Arbeitsspeicher und in
  // `questionDraftStore`; er überlebt das Verlassen der Seite und den
  // Neustart, nicht „Alles löschen“, gelöste Bindung oder Neubindung.
  String? _questionDraft;
  Future<void>? _questionDraftWrites;

  /// Der gespeicherte Entwurf („" ohne). Liest den Speicher einmal; wirft nie.
  Future<String> loadQuestionDraft() async {
    final String? known = _questionDraft;
    if (known != null) return known;
    String? stored;
    try {
      stored = await questionDraftStore.load();
    } on Object catch (e) {
      debugPrint('Fragen-Entwurf nicht gelesen: ${e.runtimeType}');
    }
    // Ohne offenes Tor (nicht gebunden, Löschen) gibt es keinen Entwurf; er
    // wird dann nicht gemerkt, damit ihn ein späteres Laden noch findet.
    if (!canWrite) return '';
    // Hat die Oberfläche inzwischen getippt, gilt deren Stand.
    return _questionDraft ??= stored ?? '';
  }

  /// Hält den Entwurf fest (leer entfernt ihn). Bei geschlossenem Tor
  /// (Löschen, `dataGone`, gelöste Bindung) wird nichts geschrieben.
  void saveQuestionDraft(String text) {
    if (!canWrite) return;
    _questionDraft = text;
    unawaited(_persistQuestionDraft());
  }

  Future<void> _persistQuestionDraft() {
    final Future<void>? previous = _questionDraftWrites;
    Future<void> body() async {
      final String text = _questionDraft ?? '';
      try {
        if (text.trim().isEmpty || !canWrite) {
          await questionDraftStore.clear();
        } else {
          await questionDraftStore.save(text);
        }
      } on Object catch (e) {
        debugPrint('Fragen-Entwurf nicht gespeichert: ${e.runtimeType}');
      }
    }

    final Future<void> run = previous == null
        ? body()
        : previous.then((_) => body());
    _questionDraftWrites = run;
    unawaited(
      run.then<void>((_) {
        if (identical(_questionDraftWrites, run)) _questionDraftWrites = null;
      }),
    );
    return run;
  }

  /// Verwirft den Entwurf im Arbeitsspeicher und im Speicher (Löschen,
  /// gelöste Bindung, Neubindung).
  Future<void> _dropQuestionDraft() async {
    _questionDraft = null;
    try {
      await questionDraftStore.clear();
    } on Object catch (e) {
      debugPrint('Fragen-Entwurf nicht entfernt: ${e.runtimeType}');
    }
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
      for (final _SentEntry s in _sentAppointments)
        if (s.patientId == patientId) s.entry,
    ];
    if (sent.isEmpty) return fw;
    return fw.copyWith(
      appointments: <Appointment>[
        for (final rv.AppointmentEntry e in rv.appointmentEntries(
          fw,
          Outbox(sent),
          patientId,
        ))
          e.appointment,
      ],
    );
  }

  /// Der Sender meldet einen gesendeten Eintrag (synchron, er steht noch in
  /// der Warteschlange). Termin-Einträge der aktuellen Bindung werden bis zum
  /// nächsten frischen Laden überlagert; danach still neu laden.
  void _onDelivered(OutboxDelivery delivery) {
    final OutboxEntry entry = delivery.entry;
    if (entry.kind == OutboxKind.dailyCheckupSubmit) {
      _onDailyCheckupDelivered(delivery);
      return;
    }
    if (entry.kind != OutboxKind.appointmentUpsert &&
        entry.kind != OutboxKind.appointmentDelete &&
        entry.kind != OutboxKind.questionSubmit) {
      return;
    }
    if (_disposed || _redeeming || _bindingLost != null) return;
    final String? patientId = controller.state.account?.patientId;
    if (patientId == null) return;
    if (entry.kind == OutboxKind.questionSubmit) {
      // Bis zum nächsten frischen Laden als „offen“ (keine Lücke in der
      // Liste zwischen Senden und Laden).
      _sentQuestions.add(_SentEntry(entry, ++_deliverySeq, patientId));
      _refreshAfterSend();
      return;
    }
    if (entry.kind == OutboxKind.appointmentUpsert &&
        entry.payload['patient_id'] != patientId) {
      return;
    }
    _sentAppointments.add(_SentEntry(entry, ++_deliverySeq, patientId));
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
    final int? pain = todayPain;
    final List<PlanItem> listed = planItemsForDay(
      plan: plan,
      day: s.day,
      timeChoice: s.prefs.timeChoice,
      pain: pain,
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
      pain: pain,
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
        _sentAppointments.removeWhere((_SentEntry s) => s.seq <= sentMark);
        _sentQuestions.removeWhere((_SentEntry s) => s.seq <= sentMark);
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
    await endStaleSession();
    unawaited(_drainQuietly(retryDeferred: true));
    await _ensureFrameworkQuietlyRefresh();
  }

  /// Eine laufende oder pausierte Session vom Vortag (App über Nacht im
  /// Hintergrund) endet beim Zurückkehren wie nach einem Neustart (A6):
  /// Ende-Upsert `ended_early` zur Zeit der letzten Änderung, ohne Abschluss,
  /// Ergebnisse und Ende gelten für ihren Starttag; die Session wird
  /// verworfen. Ohne solche Session geschieht nichts.
  Future<void> endStaleSession() async {
    final SessionState? g = guided;
    if (g == null || !g.isActive || g.startDay == controller.today) return;
    if (!canWrite) return;
    final SessionState ended = reduceSession(g, SessionEvent.end, g.updatedAt);
    final bool started = g.phase != SessionPhase.packing;
    _guided = null;
    _notify();
    if (started) {
      await _tracked<void>(
        () => _queueEnd(
          _guidedHead(ended),
          ended,
          endedEarly: true,
          withStreak: false,
        ),
      );
    }
    await _persistSession();
  }

  Future<void> _ensureFrameworkQuietlyRefresh() async {
    try {
      await refreshFramework();
    } on Object catch (e) {
      debugPrint('Framework nicht aktualisiert: $e');
    }
  }

  /// Der Sender meldet eine gelöste Bindung ([OutboxSender.onBindingLost]).
  /// Ohne bestehende Bindung (verspätete Antwort nach einer Löschung) gibt es
  /// nichts aufzuräumen und nichts anzuzeigen (F2-10g).
  void onSenderBindingLost([BindingLostCause cause = BindingLostCause.other]) {
    if (!isBound) return;
    unawaited(handleBindingLost(cause: cause));
  }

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
        await _dropSession();
        await _dropDailyCheckup();
        await _dropQuestionDraft();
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
    await _dropSession();
    await _dropDailyCheckup();
    await _dropQuestionDraft();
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
  /// `true`: Der Server hat die Löschung bestätigt. `false`: Die Sitzung war
  /// verloren, nur das Gerät ist aufgeräumt; der Code-Start zeigt dann
  /// [BindingLostNotice.deletionUnconfirmed] statt „Alle Daten sind gelöscht“.
  ///
  /// Laufendes Framework-Laden wird vorher entwertet (es schreibt den
  /// Zwischenspeicher nicht mehr). Bei [DeletionOutcome.localFailure] ist das
  /// Konto gelöscht: Framework im Arbeitsspeicher verwerfen. Bei
  /// `notDeleted`/`unclear` bleibt alles; fehlt der Plan (Laden entwertet),
  /// wird er neu geladen (zeigt auch eine inzwischen gelöste Bindung).
  Future<bool> deleteEverything() async {
    _retryTimer?.cancel();
    _retryTimer = null;
    _invalidateLoads();
    await _settleCacheWrites();
    final DeletionOutcome outcome = await deleter.run();
    switch (outcome) {
      case DeletionOutcome.done:
      case DeletionOutcome.deviceDetached:
      case DeletionOutcome.localFailure:
      case DeletionOutcome.detachedLocalFailure:
        _clearMemory();
        await _dropSession();
        await _dropDailyCheckup();
        await _dropQuestionDraft();
      case DeletionOutcome.notDeleted:
      case DeletionOutcome.unclear:
        if (isBound && !isFrameworkReady) {
          unawaited(_ensureFrameworkQuietly());
        }
    }
    switch (outcome) {
      case DeletionOutcome.done:
        // Eine während der Löschung gemeldete gelöste Bindung ist überholt.
        _lostNotice = BindingLostNotice.none;
        return true;
      case DeletionOutcome.deviceDetached:
        _lostNotice = BindingLostNotice.deletionUnconfirmed;
        return false;
      default:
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
    _sentQuestions.clear();
    images.clear();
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
    unawaited(_discardedSub.cancel());
    images.dispose();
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
    required this.pain,
  }) : listedIds = <String>[for (final PlanItem i in listed) i.id];

  final Framework framework;
  final Plan plan;
  final LocalDay day;
  final List<PlanItem> listed;
  final List<String> listedIds;
  final String? unitToComplete;

  /// Schmerz des Tages-Check-ups für [day] (Kürzung); `null` ohne.
  final int? pain;
}
