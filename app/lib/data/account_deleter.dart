// „Alles löschen“ mit Backend (Plan 8.10, M-4, KI-Plan v1.2 Abschnitt 9).
// Kein `DataEraser`: Backend und lokal haben unterschiedliche Fehlerregeln.
//
// Ablauf von [AccountDeleter.run]:
// 1. `OutboxSender.pauseAndDrain()` (nichts Neues senden, laufende Anfrage abwarten);
// 2. Merkzeichen `requested`;
// 3. `delete_my_data()` (setzt auch `patients.manny_look` auf `null`);
//    `ok` und `already_deleted` sind Erfolg;
// 4. Merkzeichen `backendDeleted`, abmelden, Warteschlange verwerfen, alle
//    lokalen Löscher der Reihe nach (Zustand, Zwischenspeicher, Darstellung,
//    Session-Zustand, Manny-Look …);
// 5. Merkzeichen entfernen — als Letztes.
//
// Löschzusage (F2-10g): „Alle Daten sind gelöscht“ ([DeletionOutcome.done],
// [DeletionResume.completed]) gibt es nur nach `ok`/`already_deleted` von
// `delete_my_data` selbst. Eine verlorene Sitzung oder fehlende Bindung beweist
// das nicht (Neubindung auf einem anderen Gerät: die Daten liegen weiter beim
// Physio-Zugang). Das Gerät wird trotzdem aufgeräumt, das Ergebnis heißt dann
// [DeletionOutcome.deviceDetached] bzw. [DeletionResume.deviceDetached].
//
// `already_deleted` meldet der Server auch einem alten Gerät nach einer
// Neubindung, solange dessen Token noch gilt (kein eigener Patient mehr). Das
// zählt nach Planregel 8.10 weiter als Erfolg (entschieden: so lassen, dokumentiert).
//
// Fehlerregeln: [DeletionOutcome].
import '../backend/backend_errors.dart';
import '../backend/outbox_sender.dart';
import '../backend/patient_backend.dart';
import '../logic/account.dart';
import '../logic/backend_failure.dart';
import 'data_eraser.dart';
import 'key_value_store.dart';
import 'state_store.dart';

/// Stand der Löschung im Merkzeichen `curaone.deletion.v1`.
enum DeletionPhase {
  /// Löschung angefordert, Ergebnis im Backend noch nicht bekannt.
  requested,

  /// Backend gelöscht; es fehlt nur noch das lokale Aufräumen.
  backendDeleted,

  /// Sitzung bzw. Bindung verloren, Löschung im Backend nicht bestätigt; es
  /// fehlt nur noch das lokale Aufräumen. Eigener Wert, damit eine Wiederholung
  /// oder ein Neustart daraus nicht „gelöscht“ macht.
  deviceDetached,
}

abstract class DeletionMarkerStore {
  Future<DeletionPhase?> read();

  Future<void> write(DeletionPhase phase);

  Future<void> clear();
}

class StoreDeletionMarkerStore implements DeletionMarkerStore {
  StoreDeletionMarkerStore(this._store);

  final KeyValueStore _store;

  /// Unbekannter Inhalt gilt als `requested`: der Ablauf ist idempotent und
  /// wird dann sicher noch einmal durchlaufen.
  @override
  Future<DeletionPhase?> read() async {
    final String? raw = await _store.read(kDeletionStorageKey);
    if (raw == null) return null;
    return DeletionPhase.values.asNameMap()[raw] ?? DeletionPhase.requested;
  }

  @override
  Future<void> write(DeletionPhase phase) =>
      _store.write(kDeletionStorageKey, phase.name);

  @override
  Future<void> clear() => _store.remove(kDeletionStorageKey);
}

enum DeletionOutcome {
  /// Alles gelöscht (Backend und lokal), Merkzeichen entfernt.
  done,

  /// Die Sitzung ist verloren, das Gerät aufgeräumt, das Merkzeichen entfernt.
  /// Ob im Backend gelöscht wurde, ist **nicht** bestätigt: neutraler Hinweis,
  /// nie „gelöscht“.
  deviceDetached,

  /// Sicher **nicht** gelöscht (Netz vor dem Senden, Server hat die Anfrage
  /// abgelehnt): Merkzeichen entfernt, nichts geändert. Dialog mit „Nochmal
  /// versuchen“ und „Abbrechen“.
  notDeleted,

  /// Ergebnis unklar (Zeitüberschreitung nach dem Senden): Merkzeichen bleibt
  /// `requested`. Dialog wie bei [notDeleted]; die Wiederholung ist
  /// idempotent.
  unclear,

  /// Backend gelöscht, aber ein lokaler Löscher ist gescheitert. Rückkehr zum
  /// alten Zustand ist sinnlos: nur „Nochmal versuchen“ (setzt beim lokalen
  /// Aufräumen fort), RAM-Daten nicht mehr anzeigen.
  localFailure,

  /// Wie [localFailure], aber nach verlorener Sitzung: Die Löschung im Backend
  /// ist nicht bestätigt.
  detachedLocalFailure,
}

/// Ergebnis der Prüfung beim Start.
enum DeletionResume {
  /// Kein Merkzeichen.
  none,

  /// Unterbrochene Löschung wurde abgeschlossen.
  completed,

  /// Wie [DeletionOutcome.deviceDetached].
  deviceDetached,

  /// Wie [DeletionOutcome.localFailure] bzw.
  /// [DeletionOutcome.detachedLocalFailure].
  localFailure,

  /// Merkzeichen `requested`, das Konto existiert noch: Löschung ist nicht
  /// geschehen; die Entscheidung (Merkzeichen entfernen oder erneut anbieten)
  /// liegt bei der aufrufenden Stelle.
  accountStillExists,

  /// Prüfung nicht möglich (keine Verbindung): Merkzeichen bleibt.
  unknown,
}

class AccountDeleter {
  AccountDeleter({
    required this.backend,
    required this.sender,
    required this.marker,
    required List<DataEraser> localErasers,
  }) : _erasers = List<DataEraser>.unmodifiable(localErasers);

  final PatientBackend backend;
  final OutboxSender sender;
  final DeletionMarkerStore marker;
  final List<DataEraser> _erasers;

  /// Führt die Löschung aus oder setzt sie fort. Wirft nicht; jede Folge steht
  /// in [DeletionOutcome].
  Future<DeletionOutcome> run() async {
    final DeletionPhase? phase = await marker.read();
    if (phase == DeletionPhase.backendDeleted ||
        phase == DeletionPhase.deviceDetached) {
      return _finishLocally(phase!);
    }

    await sender.pauseAndDrain();
    await marker.write(DeletionPhase.requested);

    try {
      await withSessionRefresh<DeleteResult>(backend, backend.deleteMyData);
    } on BindingLostException {
      // Keine Sitzung mehr: `delete_my_data` hat nicht geantwortet.
      await marker.write(DeletionPhase.deviceDetached);
      return _finishLocally(DeletionPhase.deviceDetached);
    } on BackendFailure catch (failure) {
      // Ein früherer Versuch blieb unklar: Nur eine fachliche Ablehnung der
      // Funktion (`rejected` mit SQLSTATE) klärt ihn. Offline, Anmeldung, eine
      // Ablehnung davor (Gateway mit 403/404) und ein Abbruch oder eine
      // Überlast (`server` mit 57014, 57P01, 53300, 40P01: die Funktion kam
      // nicht zur Prüfung) sagen nichts über ihn.
      final bool earlierUnclear =
          phase == DeletionPhase.requested &&
          !(failure.kind == FailureKind.rejected && failure.sqlState != null);
      if (!earlierUnclear && _isCertainlyNotDeleted(failure)) {
        await marker.clear();
        sender.resume();
        return DeletionOutcome.notDeleted;
      }
      sender.resume();
      return DeletionOutcome.unclear;
    } on Object {
      // Unerwartet: Ergebnis unklar, nichts annehmen.
      sender.resume();
      return DeletionOutcome.unclear;
    }

    await marker.write(DeletionPhase.backendDeleted);
    return _finishLocally(DeletionPhase.backendDeleted);
  }

  /// Beim Start vor allem anderen aufrufen (Plan 8.10): schließt eine
  /// unterbrochene Löschung ab.
  Future<DeletionResume> resumeOnStart() async {
    DeletionPhase? phase = await marker.read();
    if (phase == null) return DeletionResume.none;
    if (phase == DeletionPhase.requested) {
      try {
        // Mit Erneuerung: Ist die Sitzung oder die Bindung weg, räumt das Gerät
        // auf, statt den Start dauerhaft zu sperren.
        await withSessionRefresh<AccountInfo>(backend, backend.fetchAccount);
        return DeletionResume.accountStillExists;
      } on BindingLostException {
        phase = DeletionPhase.deviceDetached;
        await marker.write(phase);
      } on Object {
        return DeletionResume.unknown;
      }
    }
    return switch (await _finishLocally(phase)) {
      DeletionOutcome.done => DeletionResume.completed,
      DeletionOutcome.deviceDetached => DeletionResume.deviceDetached,
      _ => DeletionResume.localFailure,
    };
  }

  /// Der Server hat geantwortet und die Funktion ist gescheitert (die
  /// Transaktion ist zurückgerollt), oder die Anfrage ging nie hinaus.
  /// Zeitüberschreitung und 5xx ohne Datenbankfehler sind unklar.
  bool _isCertainlyNotDeleted(BackendFailure f) {
    switch (f.kind) {
      case FailureKind.unreachable:
      case FailureKind.rejected:
      case FailureKind.auth:
        return true;
      case FailureKind.server:
        return f.sqlState != null;
      case FailureKind.timeout:
        return false;
    }
  }

  /// Räumt das Gerät auf. [phase] ([DeletionPhase.backendDeleted] oder
  /// [DeletionPhase.deviceDetached]) bestimmt nur, was das Ergebnis zusagt.
  Future<DeletionOutcome> _finishLocally(DeletionPhase phase) async {
    final bool confirmed = phase == DeletionPhase.backendDeleted;
    final DeletionOutcome failed = confirmed
        ? DeletionOutcome.localFailure
        : DeletionOutcome.detachedLocalFailure;
    try {
      await backend.signOut();
      await sender.discardAll();
      for (final DataEraser eraser in _erasers) {
        await eraser.eraseAll();
      }
    } on Object {
      return failed;
    }
    // Als Letztes: erst jetzt gilt die Löschung als abgeschlossen.
    try {
      await marker.clear();
    } on Object {
      return failed;
    }
    return confirmed ? DeletionOutcome.done : DeletionOutcome.deviceDetached;
  }
}
