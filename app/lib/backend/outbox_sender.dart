// Sender der Ausgangswarteschlange (Plan 8.11, 8.10): arbeitet die Einträge
// strikt in Einfügereihenfolge ab, ordnet Fehler nach `classifyFailure` ein und
// speichert nach jeder Änderung.
//
// Auslöser (Start, Fortsetzen, neuer Eintrag, neue Verbindung, Wartezeit
// abgelaufen) liegen bei der aufrufenden Stelle; der Sender hält keinen Timer.
// Zurückgestellte Einträge (`invalid_local_day`) werden nur bei
// `drain(retryDeferred: true)` erneut versucht (Start und neue Verbindung).
import 'dart:async';

import '../data/outbox_store.dart';
import '../logic/account.dart';
import '../logic/backend_failure.dart';
import '../logic/outbox.dart';
import 'patient_backend.dart';

/// Warum eine Runde endete.
enum DrainStop {
  /// Nichts mehr zu senden (außer zurückgestellten Einträgen).
  idle,

  /// Vorübergehender Fehler: später erneut ([DrainReport.retryAfter]).
  retryLater,

  /// `pauseAndDrain` ist aktiv.
  paused,

  /// Die Bindung besteht nicht mehr (Sitzungserneuerung scheitert, Konto weg).
  bindingLost,
}

class DrainReport {
  const DrainReport({
    required this.stop,
    this.sent = 0,
    this.discarded = 0,
    this.deferred = 0,
    this.blocked = 0,
    this.retryAfter,
  });

  final DrainStop stop;
  final int sent;
  final int discarded;

  /// In dieser Runde zurückgestellt.
  final int deferred;

  /// In dieser Runde neu gehaltene Einträge (abgelehnte Session und ihre
  /// abhängigen Einträge, F2-3K); stehen danach in [Outbox.blocked].
  final int blocked;

  /// Wartezeit bis zum nächsten Versuch bei [DrainStop.retryLater].
  final Duration? retryAfter;
}

class OutboxSender {
  OutboxSender({
    required this._store,
    required this._backend,
    this.onBindingLost,
    this.onUnreadable,
    this.onRetryLater,
  });

  final OutboxStore _store;
  final PatientBackend _backend;

  /// Wird aufgerufen, wenn sich zeigt, dass die Bindung nicht mehr besteht.
  final void Function(BindingLostCause cause)? onBindingLost;

  /// Wird beim Laden aufgerufen, wenn Einträge nicht lesbar waren.
  final void Function(int skipped)? onUnreadable;

  /// Wird aufgerufen, wenn eine Runde wegen eines vorübergehenden Fehlers
  /// endet; die aufrufende Stelle startet nach der Wartezeit eine neue Runde
  /// (der Sender hält selbst keinen Timer). Gilt für jede Runde, auch die vom
  /// `RecordRepository` angestoßenen.
  final void Function(Duration retryAfter)? onRetryLater;

  final StreamController<Outbox> _changes =
      StreamController<Outbox>.broadcast();

  /// Synchron: meldet jeden erfolgreich gesendeten Eintrag **bevor** er die
  /// Warteschlange verlässt (F2-4b3 B3-2). Wer ihn übernimmt (Überlagerung
  /// „gesendet, aber noch nicht neu geladen“ der Sitzung), hat ihn so schon,
  /// wenn ihn die Warteschlange nicht mehr zeigt: kein Zwischenstand ohne den
  /// Eintrag. Zuhörer dürfen hier nichts einreihen.
  final StreamController<OutboxEntry> _delivered =
      StreamController<OutboxEntry>.broadcast(sync: true);

  /// Wie [_delivered], zusätzlich mit der Antwort des Servers (Rückkanal
  /// `warning_raised`, F2-6b2). Synchron, vor dem Entfernen; Zuhörer dürfen
  /// hier nichts einreihen.
  final StreamController<OutboxDelivery> _deliveries =
      StreamController<OutboxDelivery>.broadcast(sync: true);

  /// Dauerhaft abgelehnte und verworfene Einträge (Urteil `discard`, auch
  /// `hold` ohne erkennbare Session), synchron vor dem Entfernen. Die Sitzung
  /// zeigt einen verworfenen Tages-Check-up nicht als „Gesendet“.
  final StreamController<OutboxEntry> _discarded =
      StreamController<OutboxEntry>.broadcast(sync: true);
  Outbox _outbox = Outbox();
  Future<void> _writeChain = Future<void>.value();
  Future<DrainReport>? _running;
  bool _paused = false;
  bool _rerun = false;
  bool _rerunDeferred = false;

  Outbox get outbox => _outbox;

  /// Zurückgestellte Einträge (NIT-2).
  int get deferredCount => _outbox.deferred.length;

  /// Gehaltene Einträge einer abgelehnten Session (F2-3K).
  ///
  /// Eine dauerhaft abgelehnte Frage gehört nicht dazu: sie steht als „Nicht
  /// gesendet“ in der Fragenliste, nicht im Sync-Hinweis auf Heute (gehalten
  /// bis „Alles löschen“, „Nochmal senden“ würde nie gelingen).
  int get blockedCount =>
      _outbox.blocked.where((OutboxEntry e) => !e.isHeldQuestion).length;

  bool get isPaused => _paused;

  /// Jede Änderung der Warteschlange.
  Stream<Outbox> get changes => _changes.stream;

  /// Erfolgreich gesendete Einträge (auch `23505`, gilt als Erfolg), synchron
  /// vor dem Entfernen aus der Warteschlange.
  Stream<OutboxEntry> get delivered => _delivered.stream;

  /// Verworfene Einträge (siehe [_discarded]).
  Stream<OutboxEntry> get discarded => _discarded.stream;

  /// Erfolgreich gesendete Einträge mit der Antwort des Servers (synchron,
  /// vor dem Entfernen aus der Warteschlange). Ein als Erfolg gewerteter
  /// Fehler (`23505`, `already_submitted`) trägt [SendAnswer.none]. Die
  /// Fehlerklassen sind dieselben wie ohne Rückkanal.
  Stream<OutboxDelivery> get deliveries => _deliveries.stream;

  /// Liest die gespeicherte Warteschlange (beim Start).
  Future<void> load() async {
    final LoadedOutbox loaded = await _store.load();
    _outbox = loaded.outbox;
    if (loaded.skipped > 0) onUnreadable?.call(loaded.skipped);
    _changes.add(_outbox);
  }

  /// Hängt einen Eintrag hinten an und speichert. Sendet nicht selbst: der
  /// Aufrufer ruft danach [drain] auf.
  Future<void> enqueue(OutboxEntry entry) async {
    _outbox = _outbox.enqueue(entry);
    _changes.add(_outbox);
    await _persist();
  }

  /// Arbeitet die Warteschlange ab. Läuft bereits eine Runde, wird sie
  /// fortgesetzt (keine zweite parallel) und danach einmal wiederholt.
  Future<DrainReport> drain({bool retryDeferred = false}) {
    final Future<DrainReport>? running = _running;
    if (running != null) {
      _rerun = true;
      _rerunDeferred = _rerunDeferred || retryDeferred;
      return running;
    }
    final Future<DrainReport> run = _runLoop(retryDeferred).whenComplete(() {
      _running = null;
      if (_rerun) {
        // Ein Aufruf kam, als die Runde schon am Ende war: einmal nachholen.
        final bool again = _rerunDeferred;
        _rerun = false;
        _rerunDeferred = false;
        unawaited(drain(retryDeferred: again));
      }
    });
    _running = run;
    return run;
  }

  /// Für „Alles löschen“ (Plan 8.10): startet nichts Neues und wartet auf die
  /// laufende Anfrage. `true`, wenn nichts mehr läuft; `false` nach [timeout]
  /// (die Anfrage gilt dann als unklar, der Server-Lock schützt trotzdem).
  Future<bool> pauseAndDrain({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    _paused = true;
    final Future<DrainReport>? running = _running;
    if (running == null) return true;
    try {
      await running.timeout(timeout);
      return true;
    } on TimeoutException {
      return false;
    }
  }

  /// Hebt die Pause auf (nach abgebrochener Löschung).
  void resume() => _paused = false;

  /// Verwirft die Warteschlange und löscht den Speicher (nach „Alles löschen“
  /// oder Neubindung, B-11). Hebt auch die Pause von [pauseAndDrain] auf: Wer
  /// die Warteschlange verwirft, beginnt mit einer neuen Bindung im selben
  /// Prozess von vorn (Review F2-3R MINOR); sonst bliebe der Sender nach
  /// „Alles löschen“ und Neubindung stumm.
  ///
  /// [resume] `false`: die Pause bleibt (Neubindung, B-11: erst nach dem
  /// Übernehmen der neuen Bindung wird wieder gesendet, [resume]).
  Future<void> discardAll({bool resume = true}) async {
    if (resume) _paused = false;
    _outbox = Outbox();
    _changes.add(_outbox);
    await _persist();
    await _store.eraseAll();
  }

  Future<void> dispose() async {
    await _changes.close();
    await _delivered.close();
    await _deliveries.close();
    await _discarded.close();
  }

  /// Speichert den aktuellen Stand nach allen vorherigen Schreibvorgängen.
  /// Ein Fehler geht an den Aufrufer dieses Schreibvorgangs; die Kette selbst
  /// bleibt intakt, damit spätere Aufträge (mit dem dann vollständigen Stand)
  /// wieder speichern (F2-3K, Review F2-3R MAJOR).
  Future<void> _persist() {
    final Outbox snapshot = _outbox;
    final Future<void> write = _writeChain.then((_) => _store.save(snapshot));
    _writeChain = write.then<void>((_) {}, onError: (Object _) {});
    return write;
  }

  Future<DrainReport> _runLoop(bool retryDeferred) async {
    int sent = 0;
    int discarded = 0;
    int deferred = 0;
    int blocked = 0;
    final bool includeDeferred = retryDeferred;
    DrainStop stop = DrainStop.idle;
    Duration? retryAfter;
    final Set<String> skip = <String>{};
    bool refreshedOnce = false;

    while (true) {
      if (_paused) {
        stop = DrainStop.paused;
        break;
      }
      final OutboxEntry? entry = _outbox.next(
        skip: skip,
        includeDeferred: includeDeferred,
      );
      if (entry == null) break;

      OutboxVerdict verdict;
      String? error;
      SendAnswer answer = SendAnswer.none;
      try {
        answer = await _backend.send(entry);
        verdict = OutboxVerdict.success;
      } on BackendFailure catch (failure) {
        final OutboxEntry? repaired = repairRejected(entry, failure);
        if (repaired != null) {
          // Behebbar (veraltete Phase): sofort ohne Phase erneut.
          _outbox = _outbox.replace(
            repaired.copyWith(
              attempts: entry.attempts + 1,
              lastError: failure.toString(),
            ),
          );
          _changes.add(_outbox);
          await _persist();
          continue;
        }
        verdict = classifyFailure(entry.kind, failure);
        error = failure.toString();
      } on BindingLostException catch (e) {
        stop = DrainStop.bindingLost;
        onBindingLost?.call(e.cause);
        break;
      } on Object catch (e) {
        // Unbekannter Fehler (kein Netzproblem, kein Serverfehler): nichts
        // verwerfen, später erneut.
        verdict = OutboxVerdict.retryLater;
        error = e.toString();
      }

      if (verdict == OutboxVerdict.refreshSession) {
        if (refreshedOnce) {
          verdict = OutboxVerdict.retryLater;
        } else {
          refreshedOnce = true;
          final SessionRefresh refresh = await _backend.refreshSession();
          if (refresh == SessionRefresh.refreshed) continue; // erneut versuchen
          if (refresh == SessionRefresh.accountGone) {
            stop = DrainStop.bindingLost;
            onBindingLost?.call(BindingLostCause.other);
            break;
          }
          verdict = OutboxVerdict.retryLater;
        }
      }

      switch (verdict) {
        case OutboxVerdict.success:
          sent++;
          if (!_delivered.isClosed) _delivered.add(entry);
          if (!_deliveries.isClosed) {
            _deliveries.add(OutboxDelivery(entry, answer));
          }
          _outbox = _outbox.remove(entry.id);
          final String? session = entry.upsertSessionId;
          if (session != null) _outbox = _outbox.releaseSession(session);
        case OutboxVerdict.hold:
          final Set<String> before = <String>{
            for (final OutboxEntry e in _outbox.blocked) e.id,
          };
          _outbox = _outbox.hold(entry.id, lastError: error);
          if (_outbox.byId(entry.id)?.isBlocked != true) {
            // Keine Session erkennbar: wie dauerhaft behandeln.
            discarded++;
            if (!_discarded.isClosed) _discarded.add(entry);
            _outbox = _outbox.remove(entry.id);
          } else {
            blocked += _outbox.blocked
                .where((OutboxEntry e) => !before.contains(e.id))
                .length;
          }
        case OutboxVerdict.discard:
          discarded++;
          if (!_discarded.isClosed) _discarded.add(entry);
          _outbox = _outbox.remove(entry.id);
        case OutboxVerdict.defer:
          deferred++;
          skip.add(entry.id);
          _outbox = _outbox.replace(
            entry.copyWith(
              attempts: entry.attempts + 1,
              deferred: true,
              lastError: error,
            ),
          );
        case OutboxVerdict.retryLater:
        case OutboxVerdict.refreshSession:
          final OutboxEntry updated = entry.copyWith(
            attempts: entry.attempts + 1,
            lastError: error,
          );
          _outbox = _outbox.replace(updated);
          retryAfter = backoffFor(updated.attempts);
          stop = DrainStop.retryLater;
      }
      _changes.add(_outbox);
      await _persist();
      if (stop == DrainStop.retryLater) break;
    }
    if (stop == DrainStop.retryLater && retryAfter != null) {
      onRetryLater?.call(retryAfter);
    }
    return DrainReport(
      stop: stop,
      sent: sent,
      discarded: discarded,
      deferred: deferred,
      blocked: blocked,
      retryAfter: retryAfter,
    );
  }
}
