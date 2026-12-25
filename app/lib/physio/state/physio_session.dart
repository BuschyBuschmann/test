// Sitzung des Physio-Bereichs (Plan F2-7, 2 unten; Brief E-V3-10, 3).
//
// Zustände: nicht eingerichtet, Wiederherstellen, abgemeldet, Anmeldung läuft,
// angemeldet, abgelaufen. Nur im Zustand „angemeldet“ gehen Aufrufe ans
// Backend ([run]); ein 401 erneuert die Sitzung einmal, scheitert das, gilt
// die Sitzung als abgelaufen.
//
// Abgelaufen (E14, Entscheidung 6): Profil und alle geladenen Daten bleiben im
// Arbeitsspeicher, insbesondere der Entwurf des Plan-Editors; die Anmeldung
// erscheint über der Seite. Meldet sich **derselbe** Physio wieder an, geht es
// weiter; ein **anderes** Konto verwirft vorher alles (geteilte Rechner).
// Abmelden verwirft alles (L6-A2). Nichts davon wird dauerhaft gespeichert;
// die E-Mail liegt nur im Arbeitsspeicher (Vorbelegung bei „abgelaufen“).
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../backend/physio_backend.dart';
import '../../logic/account.dart' show SessionRefresh;
import '../../logic/backend_failure.dart';
import '../../logic/clock.dart';
import '../../logic/physio_error_kind.dart';
import '../../logic/text_trim.dart';
import 'exercise_list_controller.dart';
import 'exercise_thumbnails.dart';
import 'patient_list_controller.dart';
import 'physio_errors.dart';

enum PhysioSessionStatus {
  /// Ohne Konfiguration: „Zugang nicht eingerichtet“ (A8).
  notConfigured,
  restoring,
  signedOut,
  signingIn,
  signedIn,

  /// Sitzung während der Arbeit verloren; Daten bleiben im Speicher.
  expired,
}

/// Hinweis auf der Anmeldung (Brief 3, Zustände).
enum SignInNotice {
  none,
  invalidCredentials,
  rateLimited,
  offline,
  notPhysio,
  sessionExpired,

  /// Server, Zeitüberschreitung, Unbekanntes.
  failed,
}

/// Eingabefehler der Anmeldung beim Senden (Brief 3).
enum SignInIssue { emailRequired, emailInvalid, passwordRequired }

final RegExp _emailShape = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Prüft die Eingaben der Anmeldung (E-Mail getrimmt, Passwort unverändert).
List<SignInIssue> signInIssues(String email, String password) {
  final String e = trimUnicode(email);
  return <SignInIssue>[
    if (e.isEmpty)
      SignInIssue.emailRequired
    else if (!_emailShape.hasMatch(e))
      SignInIssue.emailInvalid,
    if (password.isEmpty) SignInIssue.passwordRequired,
  ];
}

/// Ein Zustand, der an der Sitzung hängt und beim Abmelden bzw. beim
/// Kontowechsel verworfen wird.
abstract class SessionBound {
  /// Verwirft alle geladenen Daten und Entwürfe; laufende Antworten werden
  /// danach nicht mehr übernommen.
  void discard();
}

class PhysioSession extends ChangeNotifier {
  PhysioSession({
    required PhysioBackend backend,
    required this.clock,
    this.inviteLinkBase,
  }) : _backend = backend,
       _status = PhysioSessionStatus.restoring {
    _events = backend.authEvents.listen(_onAuthEvent);
    patients = PatientListController(this);
  }

  /// Ohne Konfiguration (kein Backend, kein Demo-Modus).
  PhysioSession.notConfigured({required this.clock})
    : _backend = null,
      inviteLinkBase = null,
      _status = PhysioSessionStatus.notConfigured {
    patients = PatientListController(this);
  }

  final PhysioBackend? _backend;
  final Clock clock;

  /// Basis der Einladungslinks (`INVITE_LINK_BASE`), optional.
  final String? inviteLinkBase;

  /// Patientenliste (lebt so lange wie die Sitzung).
  late final PatientListController patients;

  /// Übungsliste (Quelle, Suche und Filter bleiben innerhalb der Sitzung).
  late final ExerciseListController exercises = ExerciseListController(this);

  /// Titelbilder der Übungen für Liste und Plan-Katalog (nur Arbeitsspeicher).
  late final ExerciseThumbnails thumbnails = ExerciseThumbnails(this);

  StreamSubscription<PhysioAuthEvent>? _events;
  final Set<SessionBound> _bound = <SessionBound>{};

  PhysioSessionStatus _status;
  SignInNotice _notice = SignInNotice.none;
  PhysioProfile? _profile;
  String? _lastEmail;
  bool _signingOut = false;

  /// Zählt Abmeldungen und Kontowechsel; Antworten aus einer früheren
  /// Generation werden verworfen.
  int _generation = 0;
  bool _disposed = false;

  PhysioSessionStatus get status => _status;
  SignInNotice get notice => _notice;

  /// Angemeldeter Physio; bleibt bei „abgelaufen“ erhalten.
  PhysioProfile? get profile => _profile;

  /// Zuletzt benutzte E-Mail (nur Arbeitsspeicher).
  String? get lastEmail => _lastEmail;

  bool get isSignedIn => _status == PhysioSessionStatus.signedIn;
  int get generation => _generation;

  // -------------------------------------------------------------------------
  // Gebundene Zustände
  // -------------------------------------------------------------------------

  void register(SessionBound state) => _bound.add(state);

  void unregister(SessionBound state) => _bound.remove(state);

  void _discardAll() {
    _generation++;
    patients.discard();
    exercises.discard();
    for (final SessionBound s in List<SessionBound>.of(_bound)) {
      s.discard();
    }
  }

  void _set(PhysioSessionStatus status, [SignInNotice? notice]) {
    _status = status;
    if (notice != null) _notice = notice;
    if (!_disposed) notifyListeners();
  }

  // -------------------------------------------------------------------------
  // Start, Anmelden, Abmelden
  // -------------------------------------------------------------------------

  /// Prüft die gespeicherte Sitzung (Start, Neuladen der Seite).
  Future<void> restore() async {
    final PhysioBackend? b = _backend;
    if (b == null) return;
    final int gen = _generation;
    _set(PhysioSessionStatus.restoring, SignInNotice.none);
    try {
      final SessionRestore r = await b.restoreSession();
      if (gen != _generation || _status != PhysioSessionStatus.restoring) {
        return;
      }
      switch (r.kind) {
        case RestoreKind.physio:
          _profile = r.profile;
          _lastEmail = r.profile?.email;
          _set(PhysioSessionStatus.signedIn, SignInNotice.none);
          unawaited(patients.load());
        case RestoreKind.notPhysio:
          _set(PhysioSessionStatus.signedOut, SignInNotice.notPhysio);
        case RestoreKind.none:
        case RestoreKind.anonymous:
          _set(PhysioSessionStatus.signedOut, SignInNotice.none);
      }
    } on Object catch (e) {
      if (gen != _generation || _status != PhysioSessionStatus.restoring) {
        return;
      }
      _set(PhysioSessionStatus.signedOut, _noticeOf(physioErrorOf(e)));
    }
  }

  SignInNotice _noticeOf(PhysioErrorKind kind) => switch (kind) {
    PhysioErrorKind.offline => SignInNotice.offline,
    PhysioErrorKind.rateLimited => SignInNotice.rateLimited,
    PhysioErrorKind.invalidCredentials => SignInNotice.invalidCredentials,
    PhysioErrorKind.notPhysio => SignInNotice.notPhysio,
    PhysioErrorKind.sessionExpired => SignInNotice.sessionExpired,
    _ => SignInNotice.failed,
  };

  /// Meldet an. Liefert die Eingabefehler (dann kein Aufruf). Während einer
  /// laufenden Anmeldung ist ein zweiter Aufruf wirkungslos.
  Future<List<SignInIssue>> signIn(String email, String password) async {
    final PhysioBackend? b = _backend;
    if (b == null) return const <SignInIssue>[];
    if (_status == PhysioSessionStatus.signingIn ||
        _status == PhysioSessionStatus.signedIn ||
        _status == PhysioSessionStatus.restoring) {
      return const <SignInIssue>[];
    }
    final List<SignInIssue> issues = signInIssues(email, password);
    if (issues.isNotEmpty) return issues;
    final String trimmed = trimUnicode(email);
    final PhysioSessionStatus before = _status;
    final String? previousId = _profile?.id;
    final int gen = _generation;
    _lastEmail = trimmed;
    _set(PhysioSessionStatus.signingIn);
    try {
      final PhysioProfile p = await b.signIn(trimmed, password);
      if (gen != _generation) {
        // Inzwischen abgemeldet: die späte Anmeldung nicht übernehmen.
        await b.signOut();
        return const <SignInIssue>[];
      }
      final bool sameAccount = previousId == null || previousId == p.id;
      if (!sameAccount) _discardAll();
      _profile = p;
      _set(PhysioSessionStatus.signedIn, SignInNotice.none);
      unawaited(patients.load());
    } on Object catch (e) {
      if (gen != _generation) return const <SignInIssue>[];
      final PhysioErrorKind kind = physioErrorOf(
        e,
        operation: PhysioOperation.signIn,
      );
      if (kind == PhysioErrorKind.notPhysio) {
        // Kein Physio-Konto: was im Speicher lag, gehört einem anderen Konto.
        _discardAll();
        _profile = null;
        _set(PhysioSessionStatus.signedOut, SignInNotice.notPhysio);
      } else {
        _set(
          before == PhysioSessionStatus.expired
              ? PhysioSessionStatus.expired
              : PhysioSessionStatus.signedOut,
          _noticeOf(kind),
        );
      }
    }
    return const <SignInIssue>[];
  }

  /// Meldet ab und verwirft alle Daten im Speicher (ohne Rückfrage, Brief 4;
  /// offline gelingt es lokal).
  Future<void> signOut() async {
    final PhysioBackend? b = _backend;
    if (b == null) return;
    // Nur eine eigene Physio-Sitzung wird am Backend beendet; sonst (z. B.
    // anonyme Patientensitzung beim Wiederherstellen) nur lokal verwerfen.
    final bool ownSession =
        _status == PhysioSessionStatus.signedIn ||
        _status == PhysioSessionStatus.expired;
    _discardAll();
    _profile = null;
    _lastEmail = null;
    _set(PhysioSessionStatus.signedOut, SignInNotice.none);
    if (!ownSession) return;
    _signingOut = true;
    try {
      await b.signOut();
    } finally {
      _signingOut = false;
    }
  }

  void _onAuthEvent(PhysioAuthEvent event) {
    if (event == PhysioAuthEvent.signedOut &&
        !_signingOut &&
        _status == PhysioSessionStatus.signedIn) {
      _expire();
    }
  }

  void _expire() {
    if (_status != PhysioSessionStatus.signedIn) return;
    _set(PhysioSessionStatus.expired, SignInNotice.sessionExpired);
  }

  /// Beim Zurückkehren in den Tab bzw. die App: fehlt die Sitzung lokal,
  /// gilt sie als abgelaufen.
  void onResumed() {
    final PhysioBackend? b = _backend;
    if (b == null) return;
    if (_status == PhysioSessionStatus.signedIn && !b.hasSession) _expire();
  }

  // -------------------------------------------------------------------------
  // Aufrufe
  // -------------------------------------------------------------------------

  static const BackendFailure _noSession = BackendFailure(
    FailureKind.auth,
    message: 'no_session',
  );

  /// Führt [op] nur im Zustand „angemeldet“ aus. Ein 401 erneuert die
  /// Sitzung **einmal** und wiederholt [op]. Abgelaufen ist die Sitzung nur,
  /// wenn die Erneuerung das Konto nicht mehr kennt ([SessionRefresh.accountGone])
  /// oder nach erfolgreicher Erneuerung erneut 401 kommt. Ist die Erneuerung
  /// nur nicht möglich (offline, Server), wird der Fehler weitergereicht.
  Future<T> run<T>(Future<T> Function(PhysioBackend backend) op) async {
    final PhysioBackend? b = _backend;
    if (b == null || _status != PhysioSessionStatus.signedIn) throw _noSession;
    final int gen = _generation;
    try {
      return await op(b);
    } on BackendFailure catch (f) {
      if (f.kind != FailureKind.auth) rethrow;
      final SessionRefresh refreshed = await b.refreshSession();
      if (gen != _generation) rethrow;
      if (refreshed == SessionRefresh.accountGone) {
        _expire();
        rethrow;
      }
      if (refreshed != SessionRefresh.refreshed) rethrow;
      try {
        return await op(b);
      } on BackendFailure catch (again) {
        if (again.kind == FailureKind.auth && gen == _generation) _expire();
        rethrow;
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_events?.cancel());
    super.dispose();
  }
}
