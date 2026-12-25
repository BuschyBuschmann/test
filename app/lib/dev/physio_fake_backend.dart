// Physio-Backend ohne Netzwerk (Plan F2-7, 2 unten): bildet **nur** das
// beschriebene Serververhalten nach (Migrationen 03, 05, 07, 09, 10), kein
// zweites Sicherheitsmodell. Für Tests, Szenarien und die Rennenprüfung.
//
// Nachgebildet:
// * Anmeldung mit E-Mail und Passwort; danach Rollenprüfung wie
//   `SupabasePhysioBackend` (ohne `physios`-Zeile: abmelden,
//   [NotPhysioException]); anonyme Sitzung wird beim Wiederherstellen weder
//   übernommen noch beendet.
// * Sichtbarkeit wie RLS: nur Patienten der eigenen Praxis (sonst leere
//   Ergebnisse bzw. `not_allowed`); Übungen und Vorlagen aus Katalog und
//   eigener Praxis.
// * `v_patient_list` (Migration 10): aktive Verletzung, aktuelle Phase,
//   Phasenzahl, letzter vergangener Physio-Termin, offene Einladung,
//   ungesehene Warnzeichen (Stimmung je `trigger_checkup_id` einmal).
// * `create_patient` (Idempotenz über `p_id` und Fingerabdruck,
//   `idempotency_mismatch`, `foreign_template`, `invalid_local_day` ±1 Tag um
//   das UTC-Datum, Vorlage kopieren, neuer Code widerruft den alten),
//   `regenerate_invitation` (`patient_not_invitable`), `save_plan`
//   (`not_allowed`, `plan_closed`, `conflict`, `foreign_id`,
//   `invalid_payload`, `invalid_release`, `invalid_easier_variant`,
//   `current_phase_required`, Prüfungen der Spalten als `23514`),
//   `set_main_physio` (Ziel nur aus der eigenen Praxis, sonst `not_allowed`).
// * Akte direkt unter RLS: Einfügen mit Client-ID, doppelte ID = Ändern;
//   Termine ändert nur ihr Autor; Löschen ohne Treffer gilt als erledigt.
// * Übersicht (Migration 11): die neun Sichten (`v_wellbeing_overview`,
//   `v_warning_messages` mit Gruppierung der Stimmungszeichen, `v_pain_trend`,
//   `v_training_since_last_appointment` mit `counted_from`/Grund aus Termin,
//   erster Bindung oder Verletzungsbeginn, `v_training_days`,
//   `v_exercise_feedback` je Tag, `v_injury_history`, `v_practice_notes`,
//   `v_patient_questions`), `mark_warnings_seen` (nur übergebene Zeichen),
//   `mark_question_discussed` (gleicher Zustand = Erfolg), Notiz anlegen
//   (Text 1 bis 2000 Zeichen, doppelte ID = Erfolg, Verletzung wie der Server)
//   und `start_new_injury` (Prüfreihenfolge, Idempotenz über `p_id`,
//   `conflict`, `invalid_local_day`, Vorlage kopieren, Check-ups ab dem
//   Wechseltag umhängen, `pain_rise` über die Grenze entfällt; die Neubewertung
//   der Stimmungsketten ist **nicht** nachgebildet).
//
// Für Tests: [failNext] (vor oder nach der Wirkung, z. B. „Antwort verloren“),
// [hold] (Antwort zurückhalten, für Rennen), [setLatency] (Verzögerung je
// Operation, für Szenarien), [expireSession], [dropSessionLocally], [calls].
// Operationen der Übersicht: `loadWellbeing`, `loadWarningNotices`,
// `loadPainTrend`, `loadTrainingSince`, `loadTrainingDays`,
// `loadExerciseFeedback`, `loadPlanPhases`, `loadQuestions`, `loadNotes`,
// `loadInjuryHistory`, `loadInjuryDetail`, `markWarningsSeen`,
// `setQuestionDiscussed`, `addNote`, `startNewInjury`.
import 'dart:typed_data';
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../backend/physio_backend.dart';
import '../logic/account.dart' show SessionRefresh;
import '../logic/backend_failure.dart';
import '../logic/clock.dart';
import '../logic/daily_checkup_draft.dart' show DailyLimitation;
import '../logic/exercise_assignment.dart';
import '../logic/exercise_form.dart';
import '../logic/exercise_image.dart';
import '../logic/exercise_list.dart' hide kExerciseLocations;
import '../logic/framework.dart';
import '../logic/injury_history.dart';
import '../logic/json_support.dart';
import '../logic/new_injury_form.dart';
import '../logic/new_patient_form.dart';
import '../logic/note_form.dart';
import '../logic/pain_series.dart';
import '../logic/patient_board.dart';
import '../logic/physio_patient_list.dart';
import '../logic/physio_warnings.dart';
import '../logic/plan_draft.dart' show ExerciseDefaults;
import '../logic/session_checkup_draft.dart' show SkipReason;
import '../logic/text_trim.dart';

// ---------------------------------------------------------------------------
// Zeilen des „Servers“
// ---------------------------------------------------------------------------

class FakeAuthUser {
  FakeAuthUser({
    required this.id,
    this.email,
    this.password,
    this.anonymous = false,
  });

  final String id;
  final String? email;
  final String? password;
  final bool anonymous;
}

class FakePhysioRow {
  FakePhysioRow({
    required this.id,
    required this.practiceId,
    required this.displayName,
  });

  final String id;
  final String practiceId;
  final String displayName;
}

class FakePatientRow {
  FakePatientRow({
    required this.id,
    required this.practiceId,
    required this.firstName,
    this.lastName,
    this.mainPhysioId,
    this.status = PatientStatus.invited,
    this.boundAt,
    this.firstBoundAt,
    DateTime? createdAt,
    this.paramsHash,
  }) : createdAt = createdAt ?? DateTime.utc(2026, 1, 1);

  final String id;
  final String practiceId;
  String firstName;
  String? lastName;
  String? mainPhysioId;
  PatientStatus status;
  DateTime? boundAt;

  /// Erste Bindung (Spalte `first_bound_at`, Migration 11): ändert sich bei
  /// einer Neubindung nicht; ohne Wert gilt [boundAt].
  DateTime? firstBoundAt;
  final DateTime createdAt;
  String? paramsHash;
}

class FakeInjuryRow {
  FakeInjuryRow({
    required this.id,
    required this.patientId,
    required this.label,
    required this.referenceDate,
    required this.startedOn,
    this.closedOn,
  });

  final String id;
  final String patientId;
  String label;
  LocalDay referenceDate;
  final LocalDay startedOn;
  LocalDay? closedOn;
}

class FakePlanRow {
  FakePlanRow({
    required this.id,
    required this.patientId,
    required this.injuryId,
    this.version = 1,
    this.currentPhaseId,
    this.closed = false,
    List<Phase>? phases,
    List<PlanItem>? items,
  }) : phases = phases ?? <Phase>[],
       items = items ?? <PlanItem>[];

  final String id;
  final String patientId;
  final String injuryId;
  int version;
  String? currentPhaseId;
  bool closed;
  List<Phase> phases;
  List<PlanItem> items;

  Plan toPlan() => Plan(
    id: id,
    injuryId: injuryId,
    version: version,
    currentPhaseId: currentPhaseId,
    closed: closed,
    phases: phases,
    items: items,
  );
}

class FakeInvitationRow {
  FakeInvitationRow({
    required this.patientId,
    required this.code,
    required this.expiresAt,
    this.redeemedAt,
    this.revokedAt,
  });

  final String patientId;
  final String code;
  final DateTime expiresAt;
  DateTime? redeemedAt;
  DateTime? revokedAt;

  bool get isOpen => redeemedAt == null && revokedAt == null;
}

class FakeWarningRow {
  FakeWarningRow({
    required this.id,
    required this.patientId,
    required this.reasonCode,
    this.triggerCheckupId,
    this.seen = false,
    this.localDay,
    this.dailyCheckupId,
    this.createdAt,
  });

  final String id;
  final String patientId;
  final String reasonCode;
  final String? triggerCheckupId;
  bool seen;

  /// Tag und Check-up des Zeichens (Spalten `local_day`, `daily_checkup_id`).
  final LocalDay? localDay;
  final String? dailyCheckupId;

  /// Ohne Angabe gilt die Uhr des Servers.
  final DateTime? createdAt;
}

/// Zeile mit Besitzer: Patient und Verletzung (bei Check-ups, Trainingstagen,
/// Bewertungen). Der Inhalt ist das Modell der App.
class FakeScoped<T> {
  FakeScoped(this.patientId, this.injuryId, this.value);

  final String patientId;
  final String injuryId;
  final T value;
}

/// Zeile eines Tages-Check-ups (`daily_checkups`, Fake): [value] trägt Tag und
/// Werte.
class FakeCheckupRow extends FakeScoped<CheckupDay> {
  FakeCheckupRow({
    required this.id,
    required String patientId,
    required String injuryId,
    required CheckupDay value,
  }) : super(patientId, injuryId, value);

  final String id;
}

/// Vom Gerät gemeldeter Streak (`training_sessions.streak_after`).
class FakeStreakRow {
  FakeStreakRow(this.patientId, this.streakAfter, this.localDay);

  final String patientId;
  final int streakAfter;
  final LocalDay localDay;
}

class FakeQuestionRow {
  FakeQuestionRow({
    required this.id,
    required this.patientId,
    required this.injuryId,
    required this.text,
    required this.createdAt,
    this.discussedAt,
    this.discussedBy,
  });

  final String id;
  final String patientId;
  final String injuryId;
  final String text;
  final DateTime createdAt;
  DateTime? discussedAt;
  String? discussedBy;

  bool get discussed => discussedAt != null;
}

class FakeNoteRow {
  FakeNoteRow({
    required this.id,
    required this.patientId,
    required this.injuryId,
    required this.text,
    required this.createdAt,
    this.authorId,
  });

  final String id;
  final String patientId;
  final String injuryId;
  final String text;
  final DateTime createdAt;

  /// `null`: Physio gelöscht (`ON DELETE SET NULL`).
  final String? authorId;
}

/// Felder einer Übung, die `ExerciseOption` nicht trägt.
class FakeExerciseExtra {
  FakeExerciseExtra({
    required this.description,
    required this.updatedAt,
    this.shortInstruction,
  });

  String description;
  String? shortInstruction;
  DateTime updatedAt;
}

/// Datei im nachgebildeten Bucket `exercise-images`.
class FakeStoredFile {
  FakeStoredFile(this.bytes, this.createdAt);

  final Uint8List bytes;
  final DateTime createdAt;
}

/// Zeile von `exercise_images` (ohne Pfad).
class FakeImageRow {
  const FakeImageRow({
    required this.id,
    required this.exerciseId,
    required this.kind,
    required this.position,
    this.altText,
  });

  final String id;
  final String exerciseId;
  final ImageKind kind;
  final int position;
  final String? altText;

  ExerciseImageInfo get info => ExerciseImageInfo(
    id: id,
    position: position,
    kind: kind,
    altText: altText,
  );
}

class _Scripted {
  _Scripted(this.failure, this.afterEffect);

  final Object failure;
  final bool afterEffect;
}

// ---------------------------------------------------------------------------
// Fake
// ---------------------------------------------------------------------------

class PhysioFakeBackend implements PhysioBackend {
  PhysioFakeBackend({DateTime Function()? serverNow, int seed = 7})
    : _serverNow = serverNow ?? (() => DateTime.now().toUtc()),
      _random = Random(seed);

  final DateTime Function() _serverNow;
  final Random _random;
  int _idCounter = 0;

  DateTime get now => _serverNow().toUtc();

  // --- Zustand des „Servers“ -------------------------------------------------

  final Map<String, FakeAuthUser> users = <String, FakeAuthUser>{};
  final Map<String, String> practices = <String, String>{};
  final Map<String, FakePhysioRow> physios = <String, FakePhysioRow>{};
  final Map<String, FakePatientRow> patients = <String, FakePatientRow>{};
  final Map<String, FakeInjuryRow> injuries = <String, FakeInjuryRow>{};
  final Map<String, FakePlanRow> plans = <String, FakePlanRow>{};
  final List<ExerciseOption> exercises = <ExerciseOption>[];
  final List<PlanTemplateOption> templates = <PlanTemplateOption>[];
  final List<FakeInvitationRow> invitations = <FakeInvitationRow>[];
  final List<FakeWarningRow> warnings = <FakeWarningRow>[];
  final Map<String, (String, Treater)> treaters = <String, (String, Treater)>{};
  final Map<String, (String, PhysioAppointment)> appointments =
      <String, (String, PhysioAppointment)>{};
  final Map<String, (String, HistoryEntry)> history =
      <String, (String, HistoryEntry)>{};

  // Übersicht (Migration 11)
  final List<FakeCheckupRow> checkups = <FakeCheckupRow>[];
  final List<FakeScoped<TrainingDay>> trainingDays =
      <FakeScoped<TrainingDay>>[];
  final List<FakeScoped<SkippedExercise>> skipped =
      <FakeScoped<SkippedExercise>>[];

  /// Bewertungen je Tag und Übung; [ExerciseFeedback.exerciseId] ist der
  /// `exercise_key`, [ExerciseFeedback.lastLocalDay] der Tag.
  final List<FakeScoped<ExerciseFeedback>> feedback =
      <FakeScoped<ExerciseFeedback>>[];
  final List<FakeStreakRow> streaks = <FakeStreakRow>[];
  final Map<String, FakeQuestionRow> questions = <String, FakeQuestionRow>{};
  final Map<String, FakeNoteRow> notes = <String, FakeNoteRow>{};

  // --- Sitzung ---------------------------------------------------------------

  String? _userId;
  bool _expired = false;

  /// Erneuerung nach 401 gelingt (sonst kennt der Server die Sitzung nicht
  /// mehr: [SessionRefresh.accountGone]).
  bool refreshSucceeds = false;

  /// Erneuerung ist nicht möglich (offline, Server):
  /// [SessionRefresh.unavailable].
  bool refreshUnavailable = false;
  int signOutCalls = 0;

  final StreamController<PhysioAuthEvent> _events =
      StreamController<PhysioAuthEvent>.broadcast();

  /// Angemeldetes Konto (Test).
  String? get currentUserId => _userId;

  /// Meldet ein Konto ohne Passwort an (Start mit gespeicherter Sitzung).
  void signInAs(String userId) {
    _userId = userId;
    _expired = false;
  }

  /// Die Sitzung läuft ab: Aufrufe enden mit 401, die Erneuerung scheitert
  /// (außer [refreshSucceeds]). Mit [emitEvent] meldet der Client es sofort.
  void expireSession({bool emitEvent = true}) {
    _expired = true;
    if (emitEvent) _events.add(PhysioAuthEvent.signedOut);
  }

  /// Die Sitzung verschwindet lokal ohne Ereignis (z. B. in einem anderen
  /// Fenster abgemeldet).
  void dropSessionLocally() {
    _userId = null;
  }

  // --- Skripte für Tests -----------------------------------------------------

  final Map<String, List<_Scripted>> _scripted = <String, List<_Scripted>>{};
  final Map<String, List<Completer<void>>> _holds =
      <String, List<Completer<void>>>{};

  /// Aufrufe je Operation.
  final Map<String, int> calls = <String, int>{};

  final Map<String, Duration> _latency = <String, Duration>{};

  /// Verzögert jeden Aufruf von [op] um [delay] (Szenarien und Rennen);
  /// `Duration.zero` hebt es auf.
  void setLatency(String op, Duration delay) {
    if (delay == Duration.zero) {
      _latency.remove(op);
    } else {
      _latency[op] = delay;
    }
  }

  /// Der nächste Aufruf von [op] scheitert mit [failure]. Mit [afterEffect]
  /// wirkt er vorher (Antwort verloren, Zeitüberschreitung).
  void failNext(String op, Object failure, {bool afterEffect = false}) {
    (_scripted[op] ??= <_Scripted>[]).add(_Scripted(failure, afterEffect));
  }

  /// Hält die Antwort des nächsten Aufrufs von [op] zurück (nach der
  /// Wirkung), bis der Completer abgeschlossen ist.
  Completer<void> hold(String op) {
    final Completer<void> c = Completer<void>();
    (_holds[op] ??= <Completer<void>>[]).add(c);
    return c;
  }

  static const BackendFailure offline = BackendFailure(
    FailureKind.unreachable,
    message: 'offline',
  );
  static const BackendFailure timeout = BackendFailure(
    FailureKind.timeout,
    message: 'timeout',
  );
  static const BackendFailure rateLimited = BackendFailure(
    FailureKind.server,
    httpStatus: 429,
    message: 'over_request_rate_limit',
  );
  static const BackendFailure _jwtExpired = BackendFailure(
    FailureKind.auth,
    httpStatus: 401,
    message: 'jwt_expired',
  );

  static BackendFailure _rejected(String code, [String sqlState = 'P0001']) =>
      BackendFailure(FailureKind.rejected, sqlState: sqlState, message: code);

  static final BackendFailure _notAllowed = _rejected('not_allowed', '42501');

  Future<T> _serve<T>(
    String op,
    T Function() effect, {
    bool needsSession = true,
  }) async {
    calls[op] = (calls[op] ?? 0) + 1;
    await Future<void>.delayed(_latency[op] ?? Duration.zero);
    final List<_Scripted>? queue = _scripted[op];
    final _Scripted? s = (queue == null || queue.isEmpty)
        ? null
        : queue.removeAt(0);
    if (s != null && !s.afterEffect) throw s.failure;
    if (needsSession && (_userId == null || _expired)) throw _jwtExpired;
    final T result = effect();
    final List<Completer<void>>? holds = _holds[op];
    if (holds != null && holds.isNotEmpty) await holds.removeAt(0).future;
    if (s != null) throw s.failure;
    return result;
  }

  String _newId(String prefix) => '$prefix-${++_idCounter}';

  /// Praxis des Aufrufers, wenn er Physio ist (`app.current_physio_practice`).
  String? get _practice {
    final String? uid = _userId;
    if (uid == null || (users[uid]?.anonymous ?? false)) return null;
    return physios[uid]?.practiceId;
  }

  bool _canSee(String patientId) {
    final String? practice = _practice;
    return practice != null && patients[patientId]?.practiceId == practice;
  }

  PhysioProfile? _profileOf(String uid) {
    final FakeAuthUser? user = users[uid];
    final FakePhysioRow? row = physios[uid];
    if (user == null || user.anonymous || row == null) return null;
    final String? practice = practices[row.practiceId];
    if (practice == null) return null;
    return PhysioProfile(
      id: row.id,
      displayName: row.displayName,
      practiceId: row.practiceId,
      practiceName: practice,
      email: user.email,
    );
  }

  // -------------------------------------------------------------------------
  // Sitzung
  // -------------------------------------------------------------------------

  @override
  bool get hasSession => _userId != null;

  @override
  Stream<PhysioAuthEvent> get authEvents => _events.stream;

  @override
  Future<SessionRestore> restoreSession() => _serve('restoreSession', () {
    final String? uid = _userId;
    if (uid == null) return SessionRestore.none;
    if (_expired) throw _jwtExpired;
    if (users[uid]?.anonymous ?? false) {
      return const SessionRestore(RestoreKind.anonymous);
    }
    final PhysioProfile? p = _profileOf(uid);
    if (p == null) {
      _signOutNow();
      return const SessionRestore(RestoreKind.notPhysio);
    }
    return SessionRestore(RestoreKind.physio, p);
  }, needsSession: false);

  @override
  Future<PhysioProfile> signIn(String email, String password) async {
    final FakeAuthUser user;
    try {
      user = await _signInWithPassword(email, password);
    } on BackendFailure catch (f) {
      // wie SupabasePhysioBackend: unklares Ergebnis -> Passwort-Sitzung
      // beenden, anonyme Sitzung bleibt
      final bool unclear =
          f.kind == FailureKind.timeout ||
          f.kind == FailureKind.server ||
          f.kind == FailureKind.unreachable;
      final String? uid = _userId;
      if (unclear && uid != null && !(users[uid]?.anonymous ?? false)) {
        await signOut();
      }
      rethrow;
    }
    try {
      final PhysioProfile? p = await _serve(
        'roleCheck',
        () => _profileOf(user.id),
      );
      if (p == null) throw const NotPhysioException();
      return p;
    } on Object {
      await signOut();
      rethrow;
    }
  }

  Future<FakeAuthUser> _signInWithPassword(String email, String password) {
    return _serve('signIn', () {
      for (final FakeAuthUser u in users.values) {
        if (!u.anonymous &&
            u.email?.toLowerCase() == email.toLowerCase() &&
            u.password == password) {
          _userId = u.id;
          _expired = false;
          return u;
        }
      }
      throw const BackendFailure(
        FailureKind.rejected,
        httpStatus: 400,
        message: 'invalid_credentials',
      );
    }, needsSession: false);
  }

  void _signOutNow() {
    _userId = null;
    _expired = false;
    signOutCalls++;
    _events.add(PhysioAuthEvent.signedOut);
  }

  @override
  Future<void> signOut() async {
    _signOutNow();
  }

  @override
  Future<SessionRefresh> refreshSession() async {
    calls['refreshSession'] = (calls['refreshSession'] ?? 0) + 1;
    await Future<void>.delayed(Duration.zero);
    if (refreshUnavailable) return SessionRefresh.unavailable;
    if (_userId == null) return SessionRefresh.accountGone;
    if (!_expired) return SessionRefresh.refreshed;
    if (refreshSucceeds) {
      _expired = false;
      return SessionRefresh.refreshed;
    }
    return SessionRefresh.accountGone;
  }

  // -------------------------------------------------------------------------
  // Liste (wie `v_patient_list`)
  // -------------------------------------------------------------------------

  FakeInjuryRow? _activeInjury(String patientId) {
    FakeInjuryRow? best;
    for (final FakeInjuryRow i in injuries.values) {
      if (i.patientId != patientId || i.closedOn != null) continue;
      if (best == null || i.startedOn.isAfter(best.startedOn)) best = i;
    }
    return best;
  }

  FakePlanRow? _planOf(String injuryId) {
    for (final FakePlanRow p in plans.values) {
      if (p.injuryId == injuryId) return p;
    }
    return null;
  }

  PatientListRow _rowOf(FakePatientRow p) {
    final FakeInjuryRow? inj = _activeInjury(p.id);
    final FakePlanRow? plan = inj == null ? null : _planOf(inj.id);
    Phase? phase;
    for (final Phase ph in plan?.phases ?? const <Phase>[]) {
      if (ph.id == plan!.currentPhaseId) phase = ph;
    }
    DateTime? last;
    for (final (String pid, PhysioAppointment a) in appointments.values) {
      if (pid != p.id || a.author != AppointmentAuthor.physio) continue;
      if (a.startsAt.isAfter(now)) continue;
      if (last == null || a.startsAt.isAfter(last)) last = a.startsAt;
    }
    DateTime? expires;
    for (final FakeInvitationRow i in invitations) {
      if (i.patientId != p.id || !i.isOpen) continue;
      if (expires == null || i.expiresAt.isBefore(expires)) {
        expires = i.expiresAt;
      }
    }
    final Set<String> notices = <String>{};
    final Set<String> reasons = <String>{};
    for (final FakeWarningRow w in warnings) {
      if (w.patientId != p.id || w.seen) continue;
      notices.add(
        w.reasonCode == WarningReason.moodLowStreak.code
            ? (w.triggerCheckupId ?? w.id)
            : w.id,
      );
      reasons.add(w.reasonCode);
    }
    return PatientListRow(
      patientId: p.id,
      practiceId: p.practiceId,
      firstName: p.firstName,
      lastName: p.lastName,
      status: p.status,
      mainPhysioId: p.mainPhysioId,
      boundAt: p.boundAt,
      createdAt: p.createdAt,
      injuryId: inj?.id,
      injuryLabel: inj?.label,
      injuryStartedOn: inj?.startedOn,
      phaseTitle: phase?.title,
      phasePosition: phase?.position,
      phaseCount: plan?.phases.length,
      lastAppointmentAt: last,
      invitationExpiresAt: expires,
      warnings: summarizeWarnings(notices.length, reasons.toList()..sort()),
    );
  }

  @override
  Future<List<PatientListRow>> loadPatientList() =>
      _serve('loadPatientList', () {
        final String? practice = _practice;
        if (practice == null) return const <PatientListRow>[];
        return <PatientListRow>[
          for (final FakePatientRow p in patients.values)
            if (p.practiceId == practice) _rowOf(p),
        ];
      });

  @override
  Future<List<PracticePhysio>> loadPracticePhysios() =>
      _serve('loadPracticePhysios', () {
        final String? practice = _practice;
        final List<PracticePhysio> out = <PracticePhysio>[
          for (final FakePhysioRow r in physios.values)
            if (r.practiceId == practice)
              PracticePhysio(id: r.id, displayName: r.displayName),
        ];
        out.sort(
          (PracticePhysio a, PracticePhysio b) =>
              a.displayName.compareTo(b.displayName),
        );
        return out;
      });

  @override
  Future<PatientOverview?> loadPatient(String patientId) =>
      _serve('loadPatient', () {
        if (!_canSee(patientId)) return null;
        final PatientListRow row = _rowOf(patients[patientId]!);
        final FakeInjuryRow? inj = _activeInjury(patientId);
        final FakePlanRow? plan = inj == null ? null : _planOf(inj.id);
        int count<T>(Map<String, (String, T)> m) =>
            m.values.where(((String, T) e) => e.$1 == patientId).length;
        return PatientOverview(
          row: row,
          referenceDate: inj?.referenceDate,
          phaseCount: plan?.phases.length ?? 0,
          itemCount: plan?.items.length ?? 0,
          treaterCount: count(treaters),
          appointmentCount: count(appointments),
          historyCount: count(history),
        );
      });

  @override
  Future<void> setMainPhysio(String patientId, String physioId) =>
      _serve('setMainPhysio', () {
        if (!_canSee(patientId)) throw _notAllowed;
        final FakePhysioRow? target = physios[physioId];
        if (target == null || target.practiceId != _practice) throw _notAllowed;
        patients[patientId]!.mainPhysioId = physioId;
      });

  @override
  Future<void> updatePatientData(String patientId, PatientDataChange change) =>
      _serve('updatePatientData', () {
        if (!_canSee(patientId)) throw _notAllowed;
        final FakeInjuryRow? inj = injuries[change.injuryId];
        if (inj == null || inj.patientId != patientId) throw _notAllowed;
        final String? last = change.lastName;
        if ((last != null && last.trim().isEmpty) ||
            change.injuryLabel.trim().isEmpty) {
          throw _rejected('check_violation', '23514');
        }
        patients[patientId]!.lastName = last;
        inj
          ..label = change.injuryLabel
          ..referenceDate = change.referenceDate;
      });

  // -------------------------------------------------------------------------
  // Neuer Patient, Einladung
  // -------------------------------------------------------------------------

  /// Gültigkeit neuer Codes (Server: 14 Tage). Ein negativer Wert bildet eine
  /// Uhrenabweichung nach: der Code gilt auf dem Gerät schon als abgelaufen
  /// (Szenario `ph-new-expired`).
  Duration invitationValidity = const Duration(days: 14);

  static const String _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

  InvitationCode _newInvitation(String patientId) {
    for (final FakeInvitationRow i in invitations) {
      if (i.patientId == patientId && i.isOpen) i.revokedAt = now;
    }
    final String code = <String>[
      for (int k = 0; k < 10; k++) _alphabet[_random.nextInt(32)],
    ].join();
    final DateTime expires = now.add(invitationValidity);
    invitations.add(
      FakeInvitationRow(patientId: patientId, code: code, expiresAt: expires),
    );
    return InvitationCode(code: code, expiresAt: expires);
  }

  /// Offener Code eines Patienten (Test; am Server liegt nur ein Hash).
  String? openCodeOf(String patientId) {
    for (final FakeInvitationRow i in invitations) {
      if (i.patientId == patientId && i.isOpen) return i.code;
    }
    return null;
  }

  @override
  Future<NewPatientResult> createPatient(NewPatientRequest r) =>
      _serve('createPatient', () {
        final String? practice = _practice;
        if (practice == null) throw _notAllowed;
        final String? first = _blankToNull(r.firstName);
        final String? last = _blankToNull(r.lastName);
        final String? labelIn = _blankToNull(r.injuryLabel);
        if (r.id.isEmpty) throw _rejected('id_required', '22023');
        if (first == null) throw _rejected('first_name_required', '22023');
        if (labelIn == null && r.templateId == null) {
          throw _rejected('injury_or_template_required', '22023');
        }
        final LocalDay today = LocalDay.from(now);
        if (r.localDay.isBefore(today.addDays(-1)) ||
            r.localDay.isAfter(today.addDays(1))) {
          throw _rejected('invalid_local_day', '22023');
        }
        PlanTemplateOption? template;
        if (r.templateId != null) {
          for (final PlanTemplateOption t in templates) {
            if (t.id == r.templateId &&
                (t.practiceId == null || t.practiceId == practice)) {
              template = t;
            }
          }
          if (template == null) throw _rejected('foreign_template', '42501');
        }
        final String? label = labelIn ?? _blankToNull(template?.injuryLabel);
        if (label == null) {
          throw _rejected('injury_or_template_required', '22023');
        }
        final String hash = jsonEncode(<Object?>[
          first,
          last,
          labelIn,
          r.templateId,
          r.referenceDate?.toString(),
        ]);
        final FakePatientRow? existing = patients[r.id];
        if (existing != null) {
          if (existing.practiceId != practice ||
              existing.status != PatientStatus.invited) {
            throw _notAllowed;
          }
          if (existing.paramsHash != hash) {
            throw _rejected('idempotency_mismatch');
          }
          return NewPatientResult(
            patientId: r.id,
            invitation: _newInvitation(r.id),
          );
        }
        patients[r.id] = FakePatientRow(
          id: r.id,
          practiceId: practice,
          firstName: first,
          lastName: last,
          mainPhysioId: _userId,
          createdAt: now,
          paramsHash: hash,
        );
        final String injuryId = _newId('injury');
        injuries[injuryId] = FakeInjuryRow(
          id: injuryId,
          patientId: r.id,
          label: label,
          referenceDate: r.referenceDate ?? r.localDay,
          startedOn: r.localDay,
        );
        final String planId = _newId('plan');
        final FakePlanRow plan = FakePlanRow(
          id: planId,
          patientId: r.id,
          injuryId: injuryId,
        );
        plans[planId] = plan;
        if (template != null) _copyTemplate(plan, template.payload);
        return NewPatientResult(
          patientId: r.id,
          invitation: _newInvitation(r.id),
        );
      });

  static String? _blankToNull(String? s) {
    if (s == null) return null;
    final String t = s.trim();
    return t.isEmpty ? null : t;
  }

  void _copyTemplate(FakePlanRow plan, Json payload) {
    final List<Json> phaseJson = optJsonList(payload, 'phases');
    final List<String> phaseIds = <String>[
      for (final _ in phaseJson) _newId('phase'),
    ];
    for (int p = 0; p < phaseJson.length; p++) {
      plan.phases.add(
        Phase(
          id: phaseIds[p],
          position: p,
          title: reqString(phaseJson[p], 'title'),
          plannedWeeks: reqInt(phaseJson[p], 'planned_weeks'),
        ),
      );
      final List<Json> itemJson = optJsonList(phaseJson[p], 'items');
      final List<String> itemIds = <String>[
        for (final _ in itemJson) _newId('item'),
      ];
      for (int k = 0; k < itemJson.length; k++) {
        final Json ij = itemJson[k];
        final int? rwp = optIntOrNull(ij, 'release_with_phase');
        final int? variant = optIntOrNull(ij, 'easier_variant_of');
        plan.items.add(
          PlanItem(
            id: itemIds[k],
            phaseId: phaseIds[p],
            exerciseId: reqString(ij, 'exercise_id'),
            position: k,
            sets: optIntOrNull(ij, 'sets'),
            reps: optIntOrNull(ij, 'reps'),
            durationSec: optIntOrNull(ij, 'duration_sec'),
            weightKg: optDoubleOrNull(ij, 'weight_kg'),
            pauseSec: optIntOrNull(ij, 'pause_sec'),
            loadNote: optStringOrNull(ij, 'load_note'),
            release:
                Release.fromDb(optString(ij, 'release', 'active')) ??
                Release.active,
            releaseOn: optDay(ij, 'release_on'),
            releaseWithPhaseId: rwp == null ? null : phaseIds[rwp],
            easierVariantOf: variant == null ? null : itemIds[variant],
          ),
        );
      }
    }
    plan.currentPhaseId = phaseIds.isEmpty ? null : phaseIds.first;
  }

  @override
  Future<InvitationCode> regenerateInvitation(String patientId) =>
      _serve('regenerateInvitation', () {
        if (!_canSee(patientId)) throw _notAllowed;
        final PatientStatus status = patients[patientId]!.status;
        if (status != PatientStatus.invited && status != PatientStatus.active) {
          throw _rejected('patient_not_invitable', '42501');
        }
        return _newInvitation(patientId);
      });

  @override
  Future<List<PlanTemplateOption>> loadTemplates() =>
      _serve('loadTemplates', () {
        final String? practice = _practice;
        if (practice == null) return const <PlanTemplateOption>[];
        final List<PlanTemplateOption> out = <PlanTemplateOption>[
          for (final PlanTemplateOption t in templates)
            if (t.practiceId == null || t.practiceId == practice) t,
        ];
        out.sort(
          (PlanTemplateOption a, PlanTemplateOption b) =>
              a.name.compareTo(b.name),
        );
        return out;
      });

  // -------------------------------------------------------------------------
  // Plan-Editor
  // -------------------------------------------------------------------------

  List<ExerciseOption> _visibleExercises() {
    final String? practice = _practice;
    if (practice == null) return const <ExerciseOption>[];
    return <ExerciseOption>[
      for (final ExerciseOption e in exercises)
        if (e.practiceId == null || e.practiceId == practice) e,
    ]..sort((ExerciseOption a, ExerciseOption b) => a.name.compareTo(b.name));
  }

  @override
  Future<PlanEditData?> loadPlanForEdit(String patientId) =>
      _serve('loadPlanForEdit', () {
        if (!_canSee(patientId)) return null;
        final FakePatientRow p = patients[patientId]!;
        final FakeInjuryRow? inj = _activeInjury(patientId);
        final FakePlanRow? plan = inj == null ? null : _planOf(inj.id);
        return PlanEditData(
          patientId: patientId,
          firstName: p.firstName,
          lastName: p.lastName,
          injury: inj == null
              ? null
              : Injury(
                  id: inj.id,
                  label: inj.label,
                  referenceDate: inj.referenceDate,
                  startedOn: inj.startedOn,
                  closedOn: inj.closedOn,
                ),
          plan: plan?.toPlan(),
          exercises: _visibleExercises(),
        );
      });

  @override
  Future<int> savePlan(
    String patientId,
    int expectedVersion,
    Json payload,
  ) => _serve('savePlan', () {
    if (!_canSee(patientId)) throw _notAllowed;
    final FakeInjuryRow? inj = _activeInjury(patientId);
    final FakePlanRow? plan = inj == null ? null : _planOf(inj.id);
    if (payload['phases'] is! List || payload['items'] is! List) {
      throw _rejected('invalid_payload', '22023');
    }
    final List<Json> phases = reqJsonList(payload, 'phases');
    final List<Json> items = reqJsonList(payload, 'items');
    if (payload.containsKey('plan_id')) {
      final Object? given = payload['plan_id'];
      if (given != plan?.id) {
        final FakePlanRow? other = plans[given];
        if (other != null && other.patientId == patientId && other.closed) {
          throw _rejected('plan_closed');
        }
        throw _rejected('foreign_id');
      }
    }
    if (plan == null || plan.closed) throw _rejected('plan_closed');
    if (plan.version != expectedVersion) throw _rejected('conflict');

    final List<String?> phaseIds = <String?>[
      for (final Json p in phases) optStringOrNull(p, 'id'),
    ];
    final List<String?> itemIds = <String?>[
      for (final Json i in items) optStringOrNull(i, 'id'),
    ];
    if (phaseIds.contains(null) ||
        itemIds.contains(null) ||
        items.any(
          (Json i) =>
              optStringOrNull(i, 'phase_id') == null ||
              optStringOrNull(i, 'exercise_id') == null,
        ) ||
        phaseIds.toSet().length != phaseIds.length ||
        itemIds.toSet().length != itemIds.length) {
      throw _rejected('invalid_payload', '22023');
    }
    for (final FakePlanRow other in plans.values) {
      if (other.id == plan.id) continue;
      if (other.phases.any((Phase p) => phaseIds.contains(p.id)) ||
          other.items.any((PlanItem i) => itemIds.contains(i.id))) {
        throw _rejected('foreign_id');
      }
    }
    final Set<String?> phaseSet = phaseIds.toSet();
    final String? practice = _practice;
    for (final Json i in items) {
      final String? rwp = optStringOrNull(i, 'release_with_phase_id');
      if (!phaseSet.contains(optStringOrNull(i, 'phase_id')) ||
          (rwp != null && !phaseSet.contains(rwp))) {
        throw _rejected('foreign_id');
      }
      final String ex = reqString(i, 'exercise_id');
      if (!exercises.any(
        (ExerciseOption e) =>
            e.id == ex && (e.practiceId == null || e.practiceId == practice),
      )) {
        throw _rejected('foreign_id');
      }
    }
    for (final Json i in items) {
      final String release = optString(i, 'release', 'active');
      final bool hasDay = optStringOrNull(i, 'release_on') != null;
      final bool hasPhase = optStringOrNull(i, 'release_with_phase_id') != null;
      final bool ok =
          (release == 'active' && !hasDay && !hasPhase) ||
          (release == 'prepared' && (hasDay != hasPhase));
      if (!ok) throw _rejected('invalid_release', '22023');
    }
    final Map<String, Json> byId = <String, Json>{
      for (final Json i in items) reqString(i, 'id'): i,
    };
    for (final Json i in items) {
      final String? v = optStringOrNull(i, 'easier_variant_of');
      if (v == null) continue;
      final Json? target = byId[v];
      if (v == i['id'] ||
          target == null ||
          target['phase_id'] != i['phase_id'] ||
          optStringOrNull(target, 'easier_variant_of') != null) {
        throw _rejected('invalid_easier_variant', '22023');
      }
    }
    final String? current = optStringOrNull(payload, 'current_phase_id');
    if (phases.isNotEmpty && (current == null || !phaseSet.contains(current))) {
      throw _rejected('current_phase_required');
    }
    // Spaltenprüfungen (CHECK, numeric(6,2)) wie beim Einfügen.
    final List<Phase> newPhases = <Phase>[];
    for (final Json p in phases) {
      final int weeks = reqInt(p, 'planned_weeks');
      final String title = reqString(p, 'title');
      if (title.trim().isEmpty || weeks < 1 || weeks > 52) {
        throw _rejected('check_violation', '23514');
      }
      newPhases.add(
        Phase(
          id: reqString(p, 'id'),
          position: reqInt(p, 'position'),
          title: title,
          plannedWeeks: weeks,
        ),
      );
    }
    final List<PlanItem> newItems = <PlanItem>[];
    for (final Json i in items) {
      for (final String k in <String>[
        'sets',
        'reps',
        'duration_sec',
        'pause_sec',
      ]) {
        final int? v = optIntOrNull(i, k);
        if (v != null && v <= 0) {
          throw _rejected('check_violation', '23514');
        }
      }
      final double? w = optDoubleOrNull(i, 'weight_kg');
      if (w != null && w <= 0) throw _rejected('check_violation', '23514');
      if (w != null && w > 9999.99) {
        throw _rejected('numeric_value_out_of_range', '22003');
      }
      newItems.add(
        PlanItem(
          id: reqString(i, 'id'),
          phaseId: reqString(i, 'phase_id'),
          exerciseId: reqString(i, 'exercise_id'),
          position: reqInt(i, 'position'),
          sets: optIntOrNull(i, 'sets'),
          reps: optIntOrNull(i, 'reps'),
          durationSec: optIntOrNull(i, 'duration_sec'),
          weightKg: w,
          pauseSec: optIntOrNull(i, 'pause_sec'),
          loadNote: optStringOrNull(i, 'load_note'),
          release:
              Release.fromDb(optString(i, 'release', 'active')) ??
              Release.active,
          releaseOn: optDay(i, 'release_on'),
          releaseWithPhaseId: optStringOrNull(i, 'release_with_phase_id'),
          easierVariantOf: optStringOrNull(i, 'easier_variant_of'),
        ),
      );
    }
    plan
      ..phases = newPhases
      ..items = newItems
      ..currentPhaseId = phases.isEmpty ? null : current
      ..version = plan.version + 1;
    return plan.version;
  });

  // -------------------------------------------------------------------------
  // Akte
  // -------------------------------------------------------------------------

  @override
  Future<PhysioRecord> loadRecord(String patientId) => _serve('loadRecord', () {
    if (!_canSee(patientId)) return const PhysioRecord();
    return PhysioRecord(
      treaters: <Treater>[
        for (final (String pid, Treater t) in treaters.values)
          if (pid == patientId) t,
      ],
      appointments: <PhysioAppointment>[
        for (final (String pid, PhysioAppointment a) in appointments.values)
          if (pid == patientId) a,
      ],
      history: <HistoryEntry>[
        for (final (String pid, HistoryEntry h) in history.values)
          if (pid == patientId) h,
      ],
    );
  });

  @override
  Future<void> saveTreater(String patientId, TreaterInput input) =>
      _serve('saveTreater', () {
        final (String, Treater)? existing = treaters[input.id];
        final String owner = existing?.$1 ?? patientId;
        if (!_canSee(owner)) throw _notAllowed;
        treaters[input.id] = (owner, input.toTreater());
      });

  @override
  Future<void> deleteTreater(String id) => _serve('deleteTreater', () {
    final (String, Treater)? existing = treaters[id];
    if (existing == null || !_canSee(existing.$1)) return;
    treaters.remove(id);
    for (final MapEntry<String, (String, PhysioAppointment)> e
        in appointments.entries.toList()) {
      if (e.value.$2.treaterId == id) {
        appointments[e.key] = (e.value.$1, e.value.$2.withoutTreater());
      }
    }
  });

  bool _mayEditAppointment(String patientId, PhysioAppointment a) =>
      _canSee(patientId) &&
      a.author == AppointmentAuthor.physio &&
      a.createdBy == _userId;

  @override
  Future<void> saveAppointment(String patientId, AppointmentInput input) =>
      _serve('saveAppointment', () {
        final (String, PhysioAppointment)? existing = appointments[input.id];
        if (existing == null) {
          if (!_canSee(patientId)) throw _notAllowed;
        } else if (!_mayEditAppointment(existing.$1, existing.$2)) {
          throw _notAllowed;
        }
        final String? treater = input.treaterId;
        final String owner = existing?.$1 ?? patientId;
        if (treater != null && treaters[treater]?.$1 != owner) {
          throw _rejected('foreign_key_violation', '23503');
        }
        appointments[input.id] = (
          owner,
          PhysioAppointment(
            id: input.id,
            startsAt: input.startsAt.toUtc(),
            title: input.title,
            author: existing?.$2.author ?? AppointmentAuthor.physio,
            createdBy: existing?.$2.createdBy ?? _userId,
            treaterId: treater,
            location: input.location,
          ),
        );
      });

  @override
  Future<void> deleteAppointment(String id) => _serve('deleteAppointment', () {
    final (String, PhysioAppointment)? existing = appointments[id];
    if (existing == null || !_mayEditAppointment(existing.$1, existing.$2)) {
      return;
    }
    appointments.remove(id);
  });

  @override
  Future<void> saveHistoryEntry(String patientId, HistoryInput input) =>
      _serve('saveHistoryEntry', () {
        final (String, HistoryEntry)? existing = history[input.id];
        final String owner = existing?.$1 ?? patientId;
        if (!_canSee(owner)) throw _notAllowed;
        history[input.id] = (owner, input.toEntry());
      });

  @override
  Future<void> deleteHistoryEntry(String id) =>
      _serve('deleteHistoryEntry', () {
        final (String, HistoryEntry)? existing = history[id];
        if (existing == null || !_canSee(existing.$1)) return;
        history.remove(id);
      });

  // -------------------------------------------------------------------------
  // Übersicht (Migration 11)
  // -------------------------------------------------------------------------

  /// Verletzung eines Tages wie `app.injury_for_patient_day`: die zuletzt
  /// gestartete mit `started_on <= local_day`, sonst die früheste.
  FakeInjuryRow? _injuryForDay(String patientId, LocalDay day) {
    FakeInjuryRow? best;
    FakeInjuryRow? earliest;
    for (final FakeInjuryRow i in injuries.values) {
      if (i.patientId != patientId) continue;
      if (earliest == null || i.startedOn.isBefore(earliest.startedOn)) {
        earliest = i;
      }
      if (i.startedOn.isAfter(day)) continue;
      if (best == null || !i.startedOn.isBefore(best.startedOn)) best = i;
    }
    return best ?? earliest;
  }

  /// Gruppierung der Warnzeichen wie `v_warning_messages`: Stimmungszeichen
  /// mit gleichem `trigger_checkup_id` sind eine Meldung, alle anderen je
  /// eine.
  List<WarningNotice> _noticesOf(String patientId) {
    final Map<String, List<FakeWarningRow>> groups =
        <String, List<FakeWarningRow>>{};
    for (final FakeWarningRow w in warnings) {
      if (w.patientId != patientId) continue;
      final bool mood = w.reasonCode == WarningReason.moodLowStreak.code;
      final String key =
          '${w.reasonCode}|${mood ? (w.triggerCheckupId ?? w.id) : w.id}';
      (groups[key] ??= <FakeWarningRow>[]).add(w);
    }
    CheckupDay? checkupById(String? id) {
      if (id == null) return null;
      for (final FakeCheckupRow c in checkups) {
        if (c.patientId == patientId && c.id == id) return c.value;
      }
      return null;
    }

    final List<WarningNotice> out = <WarningNotice>[];
    for (final List<FakeWarningRow> rows in groups.values) {
      rows.sort((FakeWarningRow a, FakeWarningRow b) {
        final LocalDay? x = a.localDay;
        final LocalDay? y = b.localDay;
        if (x != null && y != null) {
          final int c = x.compareTo(y);
          if (c != 0) return c;
        } else if (x != null || y != null) {
          return x == null ? 1 : -1;
        }
        return a.id.compareTo(b.id);
      });
      final FakeWarningRow first = rows.first;
      final bool mood = first.reasonCode == WarningReason.moodLowStreak.code;
      final CheckupDay? cu = checkupById(first.dailyCheckupId);
      FakeCheckupRow? scoped;
      for (final FakeCheckupRow c in checkups) {
        if (c.patientId == patientId && c.id == first.dailyCheckupId) {
          scoped = c;
        }
      }
      int? previous;
      if (!mood && cu != null && scoped != null) {
        for (final FakeCheckupRow c in checkups) {
          if (c.patientId == patientId &&
              c.injuryId == scoped.injuryId &&
              c.value.day == cu.day.addDays(-1)) {
            previous = c.value.pain;
          }
        }
      }
      out.add(
        WarningNotice(
          reasonCode: first.reasonCode,
          createdAt: rows
              .map((FakeWarningRow w) => w.createdAt ?? now)
              .reduce((DateTime a, DateTime b) => a.isAfter(b) ? a : b),
          injuryId: scoped?.injuryId,
          localDays: <LocalDay>[
            for (final FakeWarningRow w in rows)
              if (w.localDay != null) w.localDay!,
          ],
          signIds: <String>[for (final FakeWarningRow w in rows) w.id],
          checkupIds: <String>[
            for (final FakeWarningRow w in rows)
              if (w.dailyCheckupId != null) w.dailyCheckupId!,
          ],
          unseen: rows.any((FakeWarningRow w) => !w.seen),
          pain: mood ? null : cu?.pain,
          previousPain: previous,
        ),
      );
    }
    return out;
  }

  @override
  Future<WellbeingSnapshot> loadWellbeing(String patientId) =>
      _serve('loadWellbeing', () {
        if (!_canSee(patientId)) return const WellbeingSnapshot();
        final FakeInjuryRow? inj = _activeInjury(patientId);
        CheckupDay? last;
        for (final FakeCheckupRow c in checkups) {
          if (c.patientId != patientId || c.injuryId != inj?.id) continue;
          if (last == null || c.value.day.isAfter(last.day)) last = c.value;
        }
        return WellbeingSnapshot(
          lastLocalDay: last?.day,
          pain: last?.pain,
          wellbeing: last?.wellbeing,
          motivation: last?.motivation,
          swelling: last?.swelling,
          limitations: last?.limitations,
          mood: last?.mood,
          unseenWarningCount: unseenNoticeCount(_noticesOf(patientId)),
        );
      });

  @override
  Future<List<WarningNotice>> loadWarningNotices(String patientId) =>
      _serve('loadWarningNotices', () {
        if (!_canSee(patientId)) return const <WarningNotice>[];
        return _noticesOf(patientId);
      });

  @override
  Future<List<CheckupDay>> loadPainTrend(
    String patientId,
    String injuryId,
    LocalDay from,
  ) => _serve('loadPainTrend', () {
    if (!_canSee(patientId)) return const <CheckupDay>[];
    final List<CheckupDay> out = <CheckupDay>[
      for (final FakeCheckupRow c in checkups)
        if (c.patientId == patientId &&
            c.injuryId == injuryId &&
            !c.value.day.isBefore(from))
          c.value,
    ]..sort((CheckupDay a, CheckupDay b) => a.day.compareTo(b.day));
    return out;
  });

  /// `v_training_since_last_appointment` (eine Zeile mit aktiver Verletzung).
  TrainingSince? _trainingSinceOf(String patientId) {
    final FakeInjuryRow? inj = _activeInjury(patientId);
    if (inj == null) return null;
    DateTime? appt;
    for (final (String pid, PhysioAppointment a) in appointments.values) {
      if (pid != patientId || a.author != AppointmentAuthor.physio) continue;
      if (a.startsAt.isAfter(now)) continue;
      if (appt == null || a.startsAt.isAfter(appt)) appt = a.startsAt;
    }
    final FakePatientRow p = patients[patientId]!;
    final DateTime? bound = p.firstBoundAt ?? p.boundAt;
    LocalDay base;
    TrainingBasis reason;
    if (appt != null) {
      base = utcDayOf(appt).addDays(1);
      reason = TrainingBasis.appointment;
    } else if (bound != null) {
      base = utcDayOf(bound);
      reason = TrainingBasis.binding;
    } else {
      base = inj.startedOn;
      reason = TrainingBasis.injuryStart;
    }
    if (base.isBefore(inj.startedOn)) {
      base = inj.startedOn;
      reason = TrainingBasis.injuryStart;
    }
    final Set<LocalDay> days = <LocalDay>{
      for (final FakeScoped<TrainingDay> t in trainingDays)
        if (t.patientId == patientId &&
            t.injuryId == inj.id &&
            !t.value.day.isBefore(base))
          t.value.day,
    };
    FakeStreakRow? streak;
    for (final FakeStreakRow s in streaks) {
      if (s.patientId != patientId) continue;
      if (streak == null || !s.localDay.isBefore(streak.localDay)) streak = s;
    }
    final List<SkippedExercise> skip = <SkippedExercise>[
      for (final FakeScoped<SkippedExercise> k in skipped)
        if (k.patientId == patientId &&
            k.injuryId == inj.id &&
            !k.value.localDay.isBefore(base))
          k.value,
    ];
    return TrainingSince(
      lastAppointmentAt: appt,
      countedFrom: base,
      countedFromReason: reason,
      trainingDays: days.length,
      streakAfter: streak?.streakAfter,
      streakLocalDay: streak?.localDay,
      skipped: skippedNewestFirst(skip),
    );
  }

  @override
  Future<TrainingSince?> loadTrainingSince(String patientId) =>
      _serve('loadTrainingSince', () {
        if (!_canSee(patientId)) return null;
        return _trainingSinceOf(patientId);
      });

  @override
  Future<List<TrainingDay>> loadTrainingDays(
    String patientId,
    String injuryId,
    LocalDay from,
  ) => _serve('loadTrainingDays', () {
    if (!_canSee(patientId)) return const <TrainingDay>[];
    final List<TrainingDay> out = <TrainingDay>[
      for (final FakeScoped<TrainingDay> t in trainingDays)
        if (t.patientId == patientId &&
            t.injuryId == injuryId &&
            !t.value.day.isBefore(from))
          t.value,
    ]..sort((TrainingDay a, TrainingDay b) => a.day.compareTo(b.day));
    return out;
  });

  @override
  Future<List<ExerciseFeedback>> loadExerciseFeedback(
    String patientId,
    String injuryId,
    LocalDay from,
  ) => _serve('loadExerciseFeedback', () {
    if (!_canSee(patientId)) return const <ExerciseFeedback>[];
    final List<ExerciseFeedback> out =
        <ExerciseFeedback>[
          for (final FakeScoped<ExerciseFeedback> f in feedback)
            if (f.patientId == patientId &&
                f.injuryId == injuryId &&
                f.value.lastLocalDay != null &&
                !f.value.lastLocalDay!.isBefore(from))
              f.value,
        ]..sort(
          (ExerciseFeedback a, ExerciseFeedback b) =>
              a.lastLocalDay!.compareTo(b.lastLocalDay!),
        );
    return out;
  });

  /// Eine Zeile von `v_injury_history`.
  InjuryRecord _recordOf(FakeInjuryRow inj) {
    final FakePlanRow? plan = _planOf(inj.id);
    final List<Phase> phases = List<Phase>.of(plan?.phases ?? const <Phase>[])
      ..sort((Phase a, Phase b) => a.position.compareTo(b.position));
    final Set<LocalDay> days = <LocalDay>{
      for (final FakeScoped<TrainingDay> t in trainingDays)
        if (t.patientId == inj.patientId &&
            t.injuryId == inj.id &&
            !t.value.day.isBefore(inj.startedOn) &&
            (inj.closedOn == null || !t.value.day.isAfter(inj.closedOn!)))
          t.value.day,
    };
    return InjuryRecord(
      injuryId: inj.id,
      label: inj.label,
      startedOn: inj.startedOn,
      closedOn: inj.closedOn,
      referenceDate: inj.referenceDate,
      planId: plan?.id,
      currentPhaseId: plan?.currentPhaseId,
      phases: phases,
      itemCounts: <String, int>{
        for (final Phase ph in phases)
          ph.id: (plan?.items ?? const <PlanItem>[])
              .where((PlanItem i) => i.phaseId == ph.id)
              .length,
      },
      trainingDays: days.length,
      noteCount: notes.values
          .where(
            (FakeNoteRow n) =>
                n.patientId == inj.patientId && n.injuryId == inj.id,
          )
          .length,
    );
  }

  @override
  Future<InjuryRecord?> loadPlanPhases(String patientId, String injuryId) =>
      _serve('loadPlanPhases', () {
        if (!_canSee(patientId)) return null;
        final FakeInjuryRow? inj = injuries[injuryId];
        if (inj == null || inj.patientId != patientId) return null;
        return _recordOf(inj);
      });

  String? _injuryLabel(String injuryId) => injuries[injuryId]?.label;

  PracticeQuestion _questionOf(FakeQuestionRow q) => PracticeQuestion(
    id: q.id,
    text: q.text,
    status: q.discussed ? QuestionStatus.discussed : QuestionStatus.open,
    createdAt: q.createdAt,
    discussedAt: q.discussedAt,
    discussedByName: q.discussedBy == null
        ? null
        : physios[q.discussedBy]?.displayName,
    injuryId: q.injuryId,
    injuryLabel: _injuryLabel(q.injuryId),
  );

  PracticeNote _noteOf(FakeNoteRow n) => PracticeNote(
    id: n.id,
    text: n.text,
    createdAt: n.createdAt,
    authorName: n.authorId == null ? null : physios[n.authorId]?.displayName,
    injuryId: n.injuryId,
    injuryLabel: _injuryLabel(n.injuryId),
  );

  @override
  Future<List<PracticeQuestion>> loadQuestions(String patientId) =>
      _serve('loadQuestions', () {
        if (!_canSee(patientId)) return const <PracticeQuestion>[];
        final List<FakeQuestionRow> rows =
            <FakeQuestionRow>[
              for (final FakeQuestionRow q in questions.values)
                if (q.patientId == patientId) q,
            ]..sort(
              (FakeQuestionRow a, FakeQuestionRow b) =>
                  a.createdAt.compareTo(b.createdAt),
            );
        return <PracticeQuestion>[
          for (final FakeQuestionRow q in rows) _questionOf(q),
        ];
      });

  @override
  Future<List<PracticeNote>> loadNotes(String patientId) =>
      _serve('loadNotes', () {
        if (!_canSee(patientId)) return const <PracticeNote>[];
        final List<FakeNoteRow> rows =
            <FakeNoteRow>[
              for (final FakeNoteRow n in notes.values)
                if (n.patientId == patientId) n,
            ]..sort(
              (FakeNoteRow a, FakeNoteRow b) =>
                  b.createdAt.compareTo(a.createdAt),
            );
        return <PracticeNote>[for (final FakeNoteRow n in rows) _noteOf(n)];
      });

  @override
  Future<List<InjuryRecord>> loadInjuryHistory(String patientId) =>
      _serve('loadInjuryHistory', () {
        if (!_canSee(patientId)) return const <InjuryRecord>[];
        return <InjuryRecord>[
          for (final FakeInjuryRow i in injuries.values)
            if (i.patientId == patientId) _recordOf(i),
        ];
      });

  @override
  Future<InjuryDetail> loadInjuryDetail(String patientId, String injuryId) =>
      _serve('loadInjuryDetail', () {
        final FakeInjuryRow? inj = injuries[injuryId];
        if (!_canSee(patientId) || inj == null || inj.patientId != patientId) {
          return InjuryDetail(injuryId: injuryId);
        }
        final List<PainPoint> pain = <PainPoint>[
          for (final FakeCheckupRow c in checkups)
            if (c.patientId == patientId && c.injuryId == injuryId)
              c.value.painPoint,
        ]..sort((PainPoint a, PainPoint b) => a.day.compareTo(b.day));
        final List<FakeNoteRow> rows =
            <FakeNoteRow>[
              for (final FakeNoteRow n in notes.values)
                if (n.patientId == patientId && n.injuryId == injuryId) n,
            ]..sort(
              (FakeNoteRow a, FakeNoteRow b) =>
                  b.createdAt.compareTo(a.createdAt),
            );
        return InjuryDetail(
          injuryId: injuryId,
          pain: pain,
          notes: <PracticeNote>[for (final FakeNoteRow n in rows) _noteOf(n)],
        );
      });

  @override
  Future<void> markWarningsSeen(String patientId, List<String> signIds) =>
      _serve('markWarningsSeen', () {
        if (!_canSee(patientId)) throw _notAllowed;
        final Set<String> ids = signIds.toSet();
        for (final FakeWarningRow w in warnings) {
          if (w.patientId == patientId && ids.contains(w.id)) w.seen = true;
        }
      });

  @override
  Future<void> setQuestionDiscussed(String questionId, bool discussed) =>
      _serve('setQuestionDiscussed', () {
        final FakeQuestionRow? q = questions[questionId];
        if (q == null || !_canSee(q.patientId)) throw _notAllowed;
        if (q.discussed == discussed) return;
        q.discussedAt = discussed ? now : null;
        q.discussedBy = discussed ? _userId : null;
      });

  @override
  Future<void> addNote(String patientId, NoteRequest request) =>
      _serve('addNote', () {
        if (!_canSee(patientId)) throw _notAllowed;
        if (isBlankText(request.text)) {
          throw _rejected('invalid_text', '22023');
        }
        if (request.text.runes.length > kNoteMaxLength) {
          throw _rejected('text_too_long', '22023');
        }
        if (notes.containsKey(request.id)) return; // 23505 = Wiederholung
        FakeInjuryRow? target = _activeInjury(patientId);
        if (target == null) {
          for (final FakeInjuryRow i in injuries.values) {
            if (i.patientId != patientId) continue;
            if (target == null || i.startedOn.isAfter(target.startedOn)) {
              target = i;
            }
          }
        }
        if (target == null) throw _rejected('no_active_injury', '42501');
        notes[request.id] = FakeNoteRow(
          id: request.id,
          patientId: patientId,
          injuryId: target.id,
          text: request.text,
          createdAt: now,
          authorId: _userId,
        );
      });

  @override
  Future<void> startNewInjury(NewInjuryRequest r) =>
      _serve('startNewInjury', () {
        final String? practice = _practice;
        if (!_canSee(r.patientId) || practice == null) throw _notAllowed;
        if (r.id.isEmpty) throw _rejected('id_required', '22023');
        final FakeInjuryRow? existing = injuries[r.id];
        if (existing != null) {
          if (existing.patientId == r.patientId) return;
          throw _rejected('idempotency_mismatch');
        }
        final String? labelIn = trimmedOrNull(r.label);
        if (labelIn == null && r.templateId == null) {
          throw _rejected('injury_or_template_required', '22023');
        }
        final LocalDay today = LocalDay.from(now);
        if (r.localDay.isBefore(today.addDays(-1)) ||
            r.localDay.isAfter(today.addDays(1))) {
          throw _rejected('invalid_local_day', '22023');
        }
        PlanTemplateOption? template;
        if (r.templateId != null) {
          for (final PlanTemplateOption t in templates) {
            if (t.id == r.templateId &&
                (t.practiceId == null || t.practiceId == practice)) {
              template = t;
            }
          }
          if (template == null) throw _rejected('foreign_template', '42501');
        }
        final String? label = labelIn ?? trimmedOrNull(template?.injuryLabel);
        if (label == null) {
          throw _rejected('injury_or_template_required', '22023');
        }
        final FakeInjuryRow? active = _activeInjury(r.patientId);
        if (active?.id != r.expectedInjuryId) throw _rejected('conflict');
        for (final FakeInjuryRow i in injuries.values) {
          if (i.patientId != r.patientId) continue;
          if (r.localDay.isBefore(i.startedOn) ||
              (i.closedOn != null && r.localDay.isBefore(i.closedOn!))) {
            throw _rejected('invalid_local_day', '22023');
          }
        }
        if (active != null) {
          active.closedOn = r.localDay;
          final FakePlanRow? old = _planOf(active.id);
          if (old != null) old.closed = true;
        }
        injuries[r.id] = FakeInjuryRow(
          id: r.id,
          patientId: r.patientId,
          label: label,
          referenceDate: r.referenceDate ?? r.localDay,
          startedOn: r.localDay,
        );
        final String planId = _newId('plan');
        final FakePlanRow plan = FakePlanRow(
          id: planId,
          patientId: r.patientId,
          injuryId: r.id,
        );
        plans[planId] = plan;
        if (template != null) _copyTemplate(plan, template.payload);
        _reassignCheckups(r.patientId);
      });

  /// `app.reassign_checkups_after_injury_change`: Check-ups folgen der
  /// Verletzung ihres Tages; `pain_rise` entfällt, wenn der Vortag jetzt zu
  /// einer anderen Verletzung gehört.
  void _reassignCheckups(String patientId) {
    for (int k = 0; k < checkups.length; k++) {
      final FakeCheckupRow c = checkups[k];
      if (c.patientId != patientId) continue;
      final FakeInjuryRow? target = _injuryForDay(patientId, c.value.day);
      if (target != null && target.id != c.injuryId) {
        checkups[k] = FakeCheckupRow(
          id: c.id,
          patientId: patientId,
          injuryId: target.id,
          value: c.value,
        );
      }
    }
    warnings.removeWhere((FakeWarningRow w) {
      if (w.patientId != patientId ||
          w.reasonCode != WarningReason.painRise.code ||
          w.dailyCheckupId == null) {
        return false;
      }
      FakeCheckupRow? cu;
      for (final FakeCheckupRow c in checkups) {
        if (c.patientId == patientId && c.id == w.dailyCheckupId) cu = c;
      }
      if (cu == null) return false;
      for (final FakeCheckupRow c in checkups) {
        if (c.patientId == patientId &&
            c.value.day == cu.value.day.addDays(-1)) {
          return c.injuryId != cu.injuryId;
        }
      }
      return false;
    });
  }

  // -------------------------------------------------------------------------
  // Übungen, Baukasten, Zuweisung (Migration 12, Plan F2-9, 2)
  // -------------------------------------------------------------------------

  /// Felder der Übung, die `ExerciseOption` nicht kennt (nur Fake).
  final Map<String, FakeExerciseExtra> exerciseExtras =
      <String, FakeExerciseExtra>{};

  /// Zeilen von `exercise_images`.
  final Map<String, FakeImageRow> exerciseImages = <String, FakeImageRow>{};

  /// Dateien im Bucket `exercise-images` (Pfad → Datei). Der Fake bildet die
  /// Policies nach: nur eigene Praxis, Übung gehört der Praxis (Schreiben),
  /// `image/jpeg`, höchstens 5 MiB, kein Überschreiben.
  final Map<String, FakeStoredFile> files = <String, FakeStoredFile>{};

  static final RegExp _pathShape = RegExp(r"^([^/]+)/([^/]+)/([^/]+)\.jpg$");

  /// Zerlegt einen Pfad; `null` bei falscher Form. Die Praxis muss die des
  /// Aufrufers sein.
  (String, String, String)? _ownPath(String path) {
    final RegExpMatch? m = _pathShape.firstMatch(path);
    final String? practice = _practice;
    if (m == null || practice == null || m.group(1) != practice) return null;
    return (m.group(1)!, m.group(2)!, m.group(3)!);
  }

  FakeExerciseExtra _extraOf(String id) => exerciseExtras.putIfAbsent(
    id,
    () => FakeExerciseExtra(
      description: 'Ruhig und kontrolliert ausführen.',
      updatedAt: DateTime.utc(2026),
    ),
  );

  ExerciseOption? _exerciseOption(String id) {
    for (final ExerciseOption e in exercises) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// Sichtbar wie unter RLS: Katalog und eigene Praxis.
  ExerciseOption? _visibleExercise(String id) {
    final String? practice = _practice;
    final ExerciseOption? e = _exerciseOption(id);
    if (practice == null || e == null) return null;
    return e.practiceId == null || e.practiceId == practice ? e : null;
  }

  ExerciseRecord _recordOfExercise(ExerciseOption e, {bool detail = true}) {
    final FakeExerciseExtra x = _extraOf(e.id);
    return ExerciseRecord(
      id: e.id,
      name: e.name,
      practiceId: e.practiceId,
      description: detail ? x.description : '',
      shortInstruction: x.shortInstruction,
      isExample: e.isExample,
      sets: e.defaults.sets,
      reps: e.defaults.reps,
      durationSec: e.defaults.durationSec,
      weightKg: e.defaults.weightKg,
      pauseSec: e.defaults.pauseSec,
      materials: e.materials,
      locations: e.locations,
      images: sortedImages(<ExerciseImageInfo>[
        for (final FakeImageRow i in exerciseImages.values)
          if (i.exerciseId == e.id) i.info,
      ]),
      updatedAt: x.updatedAt.toIso8601String(),
    );
  }

  static BackendFailure _check(String code) => _rejected(code, '23514');

  /// Die Trigger `t20_check_exercise` und die `CHECK`s der Tabelle.
  void _checkExerciseValues(Json v) {
    void text(String key, int max, {bool required = true}) {
      final String? t = v[key] as String?;
      if (t == null) {
        if (required) throw _rejected('not_null_violation', '23502');
        return;
      }
      if (isBlankText(t)) throw _check('invalid_text');
      if (t.runes.length > max) throw _check('text_too_long');
    }

    text('name', 100);
    text('description', 2000);
    text('short_instruction', 300, required: false);
    final List<Object?> materials = (v['materials'] as List<Object?>?) ?? [];
    if (materials.length > 10) throw _check('too_many_materials');
    for (final Object? m in materials) {
      if (m is! String) throw _check('check_violation');
      if (isBlankText(m)) throw _check('invalid_text');
      if (m.runes.length > 40) throw _check('text_too_long');
    }
    for (final Object? l in (v['locations'] as List<Object?>?) ?? <Object?>[]) {
      if (!kExerciseLocations.contains(l)) throw _check('check_violation');
    }
    for (final String key in <String>[
      'default_sets',
      'default_reps',
      'default_duration_sec',
      'pause_sec',
    ]) {
      final Object? n = v[key];
      if (n != null && (n is! int || n <= 0 || n > 2147483647)) {
        throw _check('check_violation');
      }
    }
    final Object? w = v['default_weight_kg'];
    if (w != null) {
      if (w is! num) throw _check('check_violation');
      final double r = (w * 100).round() / 100;
      if (r >= 10000) throw _rejected('numeric_value_out_of_range', '22003');
      if (r <= 0) throw _check('check_violation');
    }
  }

  void _applyExerciseValues(String id, String? practiceId, Json v) {
    final double? weight = v['default_weight_kg'] == null
        ? null
        : ((v['default_weight_kg']! as num) * 100).round() / 100;
    final ExerciseOption option = ExerciseOption(
      id: id,
      name: v['name']! as String,
      practiceId: practiceId,
      materials: <String>[...((v['materials']! as List<Object?>).cast())],
      locations: <String>[...((v['locations']! as List<Object?>).cast())],
      defaults: ExerciseDefaults(
        exerciseId: id,
        sets: v['default_sets'] as int?,
        reps: v['default_reps'] as int?,
        durationSec: v['default_duration_sec'] as int?,
        weightKg: weight,
        pauseSec: v['pause_sec'] as int?,
      ),
    );
    final int at = exercises.indexWhere((ExerciseOption e) => e.id == id);
    if (at < 0) {
      exercises.add(option);
    } else {
      exercises[at] = option;
    }
    final FakeExerciseExtra x = _extraOf(id);
    x.description = v['description']! as String;
    x.shortInstruction = v['short_instruction'] as String?;
  }

  /// `updated_at` wächst immer: mindestens eine Mikrosekunde über dem alten
  /// Wert (Trigger `t40_touch_updated_at`).
  void _touchExercise(String id) {
    final FakeExerciseExtra x = _extraOf(id);
    final DateTime bumped = x.updatedAt.add(const Duration(microseconds: 1));
    final DateTime n = now;
    x.updatedAt = n.isAfter(bumped) ? n : bumped;
  }

  @override
  Future<List<ExerciseRecord>> loadExercises() => _serve('loadExercises', () {
    return <ExerciseRecord>[
      for (final ExerciseOption e in _visibleExercises())
        _recordOfExercise(e, detail: false),
    ];
  });

  @override
  Future<ExerciseRecord?> loadExercise(String id) => _serve('loadExercise', () {
    final ExerciseOption? e = _visibleExercise(id);
    return e == null ? null : _recordOfExercise(e);
  });

  @override
  Future<ExerciseRecord> createExercise(ExerciseForm form, String practiceId) =>
      _serve('createExercise', () {
        final Json values = form.toInsertPayload(practiceId);
        if (_practice == null || practiceId != _practice) {
          throw _rejected('row_level_security', '42501');
        }
        _checkExerciseValues(values);
        final ExerciseOption? existing = _exerciseOption(form.id);
        if (existing != null) {
          // 23505: nachlesen, bei gleichem Inhalt Erfolg.
          final ExerciseOption? seen = _visibleExercise(form.id);
          if (seen == null || seen.practiceId != practiceId) throw _notAllowed;
          final ExerciseRecord record = _recordOfExercise(seen);
          if (form.sameContentAs(record)) return record;
          throw _rejected('conflict');
        }
        _applyExerciseValues(form.id, practiceId, values);
        _extraOf(form.id).updatedAt = now;
        return _recordOfExercise(_exerciseOption(form.id)!);
      });

  @override
  Future<ExerciseRecord> updateExercise(
    ExerciseForm form,
    String expectedUpdatedAt,
  ) => _serve('updateExercise', () {
    final ExerciseOption? e = _visibleExercise(form.id);
    if (e == null || e.practiceId == null) throw _notAllowed;
    final FakeExerciseExtra x = _extraOf(form.id);
    if (x.updatedAt.toIso8601String() == expectedUpdatedAt) {
      final Json values = form.toUpdatePayload();
      _checkExerciseValues(values);
      _applyExerciseValues(form.id, e.practiceId, values);
      _touchExercise(form.id);
      return _recordOfExercise(_exerciseOption(form.id)!);
    }
    final ExerciseRecord current = _recordOfExercise(e);
    if (form.sameContentAs(current)) return current;
    throw _rejected('conflict');
  });

  @override
  Future<List<AssignTarget>> loadAssignTargets(String exerciseId) =>
      _serve('loadAssignTargets', () {
        final String? practice = _practice;
        if (practice == null) return const <AssignTarget>[];
        final List<AssignTarget> out = <AssignTarget>[];
        for (final FakePatientRow p in patients.values) {
          if (p.practiceId != practice) continue;
          final FakeInjuryRow? inj = _activeInjury(p.id);
          final FakePlanRow? plan = inj == null ? null : _planOf(inj.id);
          final bool open = plan != null && !plan.closed;
          out.add(
            AssignTarget(
              patientId: p.id,
              displayName: _rowOf(p).displayName,
              status: p.status,
              hasActivePlan: open,
              phases: open
                  ? <AssignPhase>[
                      for (final Phase ph in plan.phases)
                        AssignPhase(
                          id: ph.id,
                          title: ph.title,
                          position: ph.position,
                        ),
                    ]
                  : const <AssignPhase>[],
              currentPhaseId: open ? plan.currentPhaseId : null,
              alreadyInPlan:
                  open &&
                  plan.items.any((PlanItem i) => i.exerciseId == exerciseId),
              injuryLabel: inj?.label,
            ),
          );
        }
        return out;
      });

  @override
  Future<void> assignExercise(AssignRequest request) => _serve(
    'assignExercise',
    () {
      final String? practice = _practice;
      if (practice == null) throw _notAllowed;
      final ExerciseOption? ex = _visibleExercise(request.exerciseId);
      if (ex == null) throw _rejected('foreign_id');
      final List<Json> list = request.assignments;
      if (list.isEmpty || list.length > kMaxAssignments) {
        throw _rejected('invalid_payload', '22023');
      }
      const Set<String> known = <String>{
        'item_id',
        'patient_id',
        'phase_id',
        'release',
        'release_on',
        'release_with_phase_id',
        'sets',
        'reps',
        'duration_sec',
        'weight_kg',
        'pause_sec',
      };
      final Set<String> items = <String>{};
      final Set<String> patientIds = <String>{};
      for (final Json el in list) {
        if (!el.keys.every(known.contains)) {
          throw _rejected('invalid_payload', '22023');
        }
        for (final String k in <String>['item_id', 'patient_id', 'phase_id']) {
          if (el[k] is! String) throw _rejected('invalid_payload', '22023');
        }
        if (!items.add(el['item_id']! as String) ||
            !patientIds.add(el['patient_id']! as String)) {
          throw _rejected('invalid_payload', '22023');
        }
      }
      for (final String id in patientIds) {
        if (patients[id]?.practiceId != practice) throw _notAllowed;
      }
      // Wiederholung je Element: die item_id gibt es schon.
      final Set<String> skip = <String>{};
      for (final Json el in list) {
        final String itemId = el['item_id']! as String;
        for (final FakePlanRow plan in plans.values) {
          for (final PlanItem i in plan.items) {
            if (i.id != itemId) continue;
            if (plan.patientId != el['patient_id'] ||
                i.exerciseId != request.exerciseId) {
              throw _rejected('foreign_id');
            }
            skip.add(itemId);
          }
        }
      }
      // Prüfung je Patient (alle Fehler sammeln, nichts schreiben).
      final List<AssignPatientError> errors = <AssignPatientError>[];
      final Map<String, FakePlanRow> planOf = <String, FakePlanRow>{};
      for (final Json el in list) {
        if (skip.contains(el['item_id'])) continue;
        final String pid = el['patient_id']! as String;
        final FakeInjuryRow? inj = _activeInjury(pid);
        final FakePlanRow? plan = inj == null ? null : _planOf(inj.id);
        final String? reason = _assignReason(el, plan);
        if (reason != null) {
          errors.add(AssignPatientError(pid, reason));
        } else {
          planOf[pid] = plan!;
        }
      }
      if (errors.isNotEmpty) {
        final bool dataError =
            errors.first.code == 'invalid_release' ||
            errors.first.code == 'invalid_value';
        throw AssignFailure(
          FailureKind.rejected,
          sqlState: dataError ? '22023' : 'P0001',
          message: errors.first.code,
          patientErrors: List<AssignPatientError>.unmodifiable(errors),
        );
      }
      final Set<String> touched = <String>{};
      for (final Json el in list) {
        if (skip.contains(el['item_id'])) continue;
        final FakePlanRow plan = planOf[el['patient_id']]!;
        final String phaseId = el['phase_id']! as String;
        int pos = -1;
        for (final PlanItem i in plan.items) {
          if (i.phaseId == phaseId && i.position > pos) pos = i.position;
        }
        T? pick<T>(String key, T? fallback, T? Function(num) conv) =>
            el.containsKey(key)
            ? (el[key] == null ? null : conv(el[key]! as num))
            : fallback;
        final double? weight = pick<double>(
          'weight_kg',
          ex.defaults.weightKg,
          (num n) => (n * 100).round() / 100,
        );
        plan.items = <PlanItem>[
          ...plan.items,
          PlanItem(
            id: el['item_id']! as String,
            phaseId: phaseId,
            exerciseId: request.exerciseId,
            position: pos + 1,
            sets: pick<int>('sets', ex.defaults.sets, (num n) => n.toInt()),
            reps: pick<int>('reps', ex.defaults.reps, (num n) => n.toInt()),
            durationSec: pick<int>(
              'duration_sec',
              ex.defaults.durationSec,
              (num n) => n.toInt(),
            ),
            weightKg: weight,
            pauseSec: pick<int>(
              'pause_sec',
              ex.defaults.pauseSec,
              (num n) => n.toInt(),
            ),
            release: el['release'] == 'prepared'
                ? Release.prepared
                : Release.active,
            releaseOn: el['release_on'] == null
                ? null
                : LocalDay.tryParse(el['release_on']! as String),
            releaseWithPhaseId: el['release_with_phase_id'] as String?,
          ),
        ];
        touched.add(plan.id);
      }
      for (final String id in touched) {
        plans[id]!.version++;
      }
    },
  );

  /// Grund, warum die Zuweisung für diesen Patienten scheitert (Priorität wie
  /// `assign_exercise`); `null` = gültig.
  String? _assignReason(Json el, FakePlanRow? plan) {
    if (plan == null || plan.closed) return 'plan_closed';
    if (plan.phases.isEmpty) return 'no_phase';
    final String phase = el['phase_id']! as String;
    final String? withPhase = el['release_with_phase_id'] as String?;
    bool inPlan(String id) => plan.phases.any((Phase p) => p.id == id);
    if (!inPlan(phase) || (withPhase != null && !inPlan(withPhase))) {
      return 'foreign_id';
    }
    final Object? releaseRaw = el['release'];
    final String release = releaseRaw is String ? releaseRaw : 'active';
    final bool hasOn = el['release_on'] != null;
    final bool hasWith = withPhase != null;
    final bool ok = release == 'active'
        ? !hasOn && !hasWith
        : release == 'prepared' && hasOn != hasWith;
    if (!ok) return 'invalid_release';
    for (final String key in <String>[
      'sets',
      'reps',
      'duration_sec',
      'weight_kg',
      'pause_sec',
    ]) {
      final Object? n = el[key];
      if (n == null) continue;
      if (n is! num) return 'invalid_value';
      if (key == 'weight_kg') {
        final double r = (n * 100).round() / 100;
        if (r <= 0 || r > 9999.99) return 'invalid_value';
      } else if (n != n.truncate() || n < 1 || n > 2147483647) {
        return 'invalid_value';
      }
    }
    return null;
  }

  /// Bildzeilen: nur eigene Übungen, höchstens vier, Beschreibung geprüft.
  void _checkImageValues(String? alt) {
    if (alt == null) return;
    if (isBlankText(alt)) throw _check('invalid_text');
    if (alt.runes.length > kImageAltMaxLength) throw _check('text_too_long');
  }

  @override
  Future<void> addExerciseImage(String exerciseId, ExerciseImageInfo image) =>
      _serve('addExerciseImage', () {
        final ExerciseOption? e = _visibleExercise(exerciseId);
        if (e == null || e.practiceId == null) throw _notAllowed;
        final int others = exerciseImages.values
            .where((FakeImageRow i) => i.exerciseId == exerciseId)
            .where((FakeImageRow i) => i.id != image.id)
            .length;
        if (others >= kExerciseMaxImages) throw _rejected('image_limit');
        _checkImageValues(image.altText);
        final FakeImageRow? old = exerciseImages[image.id];
        if (old != null) {
          // 23505: gehört die Zeile zu dieser Übung, bekommt sie die Werte.
          if (old.exerciseId != exerciseId) throw _notAllowed;
        }
        exerciseImages[image.id] = FakeImageRow(
          id: image.id,
          exerciseId: exerciseId,
          kind: image.kind,
          position: image.position,
          altText: image.altText,
        );
      });

  @override
  Future<void> updateExerciseImage(ExerciseImageInfo image) =>
      _serve('updateExerciseImage', () {
        final FakeImageRow? old = exerciseImages[image.id];
        final ExerciseOption? e = old == null
            ? null
            : _visibleExercise(old.exerciseId);
        if (old == null || e == null || e.practiceId == null) {
          throw _notAllowed;
        }
        _checkImageValues(image.altText);
        exerciseImages[image.id] = FakeImageRow(
          id: old.id,
          exerciseId: old.exerciseId,
          kind: image.kind,
          position: image.position,
          altText: image.altText,
        );
      });

  @override
  Future<bool> removeExerciseImage(String imageId) =>
      _serve('removeExerciseImage', () {
        final FakeImageRow? old = exerciseImages[imageId];
        final ExerciseOption? e = old == null
            ? null
            : _visibleExercise(old.exerciseId);
        if (old != null && e != null && e.practiceId != null) {
          exerciseImages.remove(imageId);
          return true;
        }
        return false;
      });

  @override
  Future<String> replaceExerciseImage({
    required String oldId,
    required String newId,
    ImageKind? kind,
    int? position,
    String? altText,
  }) => _serve('replaceExerciseImage', () {
    final String? practice = _practice;
    if (practice == null) throw _notAllowed;
    if (oldId == newId) throw _rejected('invalid_payload', '22023');
    if (position != null && position < 0) {
      throw _rejected('invalid_value', '22023');
    }
    // Übung der Zeilen, nur eigene Praxis (alte Zeile hat Vorrang).
    String? exerciseOf(String imageId) {
      final FakeImageRow? r = exerciseImages[imageId];
      if (r == null) return null;
      return _exerciseOption(r.exerciseId)?.practiceId == practice
          ? r.exerciseId
          : null;
    }

    final String? ex = exerciseOf(oldId) ?? exerciseOf(newId);
    if (ex == null) throw _notAllowed;
    final FakeImageRow? old = exerciseImages[oldId];
    final bool oldHere = old != null && old.exerciseId == ex;
    final FakeImageRow? neu = exerciseImages[newId];
    if (neu != null && neu.exerciseId != ex) throw _notAllowed;
    if (!oldHere) {
      if (neu != null) return exerciseImagePath(practice, ex, oldId);
      throw _notAllowed;
    }
    if (neu != null) throw _rejected('id_in_use', '23505');
    final String? alt = altText == null
        ? old.altText
        : (altText.isEmpty ? null : altText);
    _checkImageValues(alt);
    exerciseImages.remove(oldId);
    exerciseImages[newId] = FakeImageRow(
      id: newId,
      exerciseId: ex,
      kind: kind ?? old.kind,
      position: position ?? old.position,
      altText: alt,
    );
    return exerciseImagePath(practice, ex, oldId);
  });

  @override
  Future<void> uploadExerciseImageFile(String path, Uint8List bytes) =>
      _serve('uploadExerciseImageFile', () {
        final (String, String, String)? p = _ownPath(path);
        final ExerciseOption? e = p == null ? null : _exerciseOption(p.$2);
        if (p == null || e == null || e.practiceId != p.$1) {
          throw const BackendFailure(
            FailureKind.rejected,
            httpStatus: 403,
            message: 'not_allowed',
          );
        }
        if (bytes.length > kImageMaxUploadBytes) {
          throw const BackendFailure(
            FailureKind.rejected,
            httpStatus: 413,
            message: 'storage_too_large',
          );
        }
        if (detectImageFormat(bytes) != ImageFormat.jpeg) {
          throw const BackendFailure(
            FailureKind.rejected,
            httpStatus: 415,
            message: 'storage_type',
          );
        }
        if (files.containsKey(path)) {
          throw const BackendFailure(
            FailureKind.rejected,
            httpStatus: 409,
            message: 'storage_exists',
          );
        }
        files[path] = FakeStoredFile(Uint8List.fromList(bytes), now);
      });

  @override
  Future<void> removeExerciseImageFile(String path) =>
      _serve('removeExerciseImageFile', () {
        if (_ownPath(path) == null) {
          throw const BackendFailure(
            FailureKind.rejected,
            httpStatus: 403,
            message: 'not_allowed',
          );
        }
        files.remove(path);
      });

  @override
  Future<Uint8List> downloadExerciseImageFile(String path) =>
      _serve('downloadExerciseImageFile', () {
        final FakeStoredFile? f = _ownPath(path) == null ? null : files[path];
        if (f == null) {
          throw const BackendFailure(
            FailureKind.rejected,
            httpStatus: 404,
            message: 'storage_not_found',
          );
        }
        return Uint8List.fromList(f.bytes);
      });

  @override
  Future<List<StoredImageFile>> listExerciseImageFiles(String folder) =>
      _serve('listExerciseImageFiles', () {
        final String? practice = _practice;
        if (practice == null || !folder.startsWith('$practice/')) {
          return <StoredImageFile>[];
        }
        return <StoredImageFile>[
          for (final MapEntry<String, FakeStoredFile> f in files.entries)
            if (f.key.startsWith('$folder/') &&
                !f.key.substring(folder.length + 1).contains('/'))
              StoredImageFile(
                name: f.key.substring(folder.length + 1),
                createdAt: f.value.createdAt,
              ),
        ];
      });

  // -------------------------------------------------------------------------
  // Beispielbestand für Szenarien und Tests
  // -------------------------------------------------------------------------

  /// Konten der Szenarien (Passwort überall gleich, nur im Fake).
  static const String demoPassword = 'richtig';
  static const String annaEmail = 'anna@praxis.test';
  static const String benEmail = 'ben@praxis.test';
  static const String otherPracticeEmail = 'clara@nord.test';
  static const String noPhysioEmail = 'kein@konto.test';

  /// Eine Praxis mit zwei Physios und Patienten in allen Einladungs- und
  /// Warnzuständen, eine fremde Praxis, ein Konto ohne Physio-Zeile und eine
  /// anonyme Patientensitzung. Alle Namen sind erfunden.
  factory PhysioFakeBackend.standard({DateTime Function()? serverNow}) {
    final PhysioFakeBackend f = PhysioFakeBackend(serverNow: serverNow);
    f._seedStandard();
    return f;
  }

  void _seedStandard() {
    final DateTime t = now;
    final LocalDay today = LocalDay.from(t);
    practices['practice-1'] = 'Physio am Markt';
    practices['practice-2'] = 'Praxis Nord';
    for (final FakeAuthUser u in <FakeAuthUser>[
      FakeAuthUser(id: 'ph-anna', email: annaEmail, password: demoPassword),
      FakeAuthUser(id: 'ph-ben', email: benEmail, password: demoPassword),
      FakeAuthUser(
        id: 'ph-clara',
        email: otherPracticeEmail,
        password: demoPassword,
      ),
      FakeAuthUser(id: 'user-x', email: noPhysioEmail, password: demoPassword),
      FakeAuthUser(id: 'anon-1', anonymous: true),
    ]) {
      users[u.id] = u;
    }
    physios['ph-anna'] = FakePhysioRow(
      id: 'ph-anna',
      practiceId: 'practice-1',
      displayName: 'Anna Meyer',
    );
    physios['ph-ben'] = FakePhysioRow(
      id: 'ph-ben',
      practiceId: 'practice-1',
      displayName: 'Ben Ott',
    );
    physios['ph-clara'] = FakePhysioRow(
      id: 'ph-clara',
      practiceId: 'practice-2',
      displayName: 'Clara Nord',
    );

    exercises.addAll(<ExerciseOption>[
      const ExerciseOption(
        id: 'ex-kniebeuge',
        name: 'Kniebeuge am Stuhl',
        isExample: true,
        materials: <String>['Stuhl'],
        locations: <String>['home'],
        defaults: ExerciseDefaults(
          exerciseId: 'ex-kniebeuge',
          sets: 3,
          reps: 12,
          pauseSec: 60,
        ),
      ),
      const ExerciseOption(
        id: 'ex-wadenheben',
        name: 'Wadenheben',
        isExample: true,
        defaults: ExerciseDefaults(
          exerciseId: 'ex-wadenheben',
          sets: 3,
          reps: 15,
        ),
      ),
      const ExerciseOption(
        id: 'ex-bruecke',
        name: 'Brücke',
        defaults: ExerciseDefaults(
          exerciseId: 'ex-bruecke',
          sets: 3,
          durationSec: 30,
          pauseSec: 45,
        ),
      ),
      const ExerciseOption(
        id: 'ex-band',
        name: 'Seitschritt mit Band',
        practiceId: 'practice-1',
        materials: <String>['Band'],
        locations: <String>['practice'],
        defaults: ExerciseDefaults(exerciseId: 'ex-band', sets: 2, reps: 10),
      ),
      const ExerciseOption(
        id: 'ex-nord',
        name: 'Übung der Praxis Nord',
        practiceId: 'practice-2',
        defaults: ExerciseDefaults(exerciseId: 'ex-nord'),
      ),
    ]);

    templates.addAll(<PlanTemplateOption>[
      const PlanTemplateOption(
        id: 'tpl-kreuzband',
        name: 'Kreuzband Basis',
        injuryLabel: 'Kreuzband',
        isExample: true,
        payload: <String, Object?>{
          'phases': <Object?>[
            <String, Object?>{
              'title': 'Aufbau',
              'planned_weeks': 4,
              'items': <Object?>[
                <String, Object?>{
                  'exercise_id': 'ex-kniebeuge',
                  'sets': 3,
                  'reps': 12,
                },
                <String, Object?>{
                  'exercise_id': 'ex-wadenheben',
                  'sets': 2,
                  'reps': 10,
                  'easier_variant_of': 0,
                },
              ],
            },
            <String, Object?>{
              'title': 'Belastung',
              'planned_weeks': 6,
              'items': <Object?>[
                <String, Object?>{
                  'exercise_id': 'ex-bruecke',
                  'sets': 3,
                  'duration_sec': 30,
                  'release': 'prepared',
                  'release_with_phase': 1,
                },
              ],
            },
          ],
        },
      ),
      const PlanTemplateOption(
        id: 'tpl-schulter',
        name: 'Schulter Praxis',
        injuryLabel: 'Schulter',
        practiceId: 'practice-1',
        payload: <String, Object?>{
          'phases': <Object?>[
            <String, Object?>{
              'title': 'Mobilisation',
              'planned_weeks': 3,
              'items': <Object?>[
                <String, Object?>{'exercise_id': 'ex-band', 'sets': 2},
              ],
            },
          ],
        },
      ),
      const PlanTemplateOption(
        id: 'tpl-nord',
        name: 'Vorlage Praxis Nord',
        injuryLabel: 'Hüfte',
        practiceId: 'practice-2',
        payload: <String, Object?>{'phases': <Object?>[]},
      ),
    ]);

    void patient(
      String id,
      String first,
      String? last, {
      required String practice,
      String? main,
      PatientStatus status = PatientStatus.active,
      String? injury,
      bool closedInjury = false,
    }) {
      patients[id] = FakePatientRow(
        id: id,
        practiceId: practice,
        firstName: first,
        lastName: last,
        mainPhysioId: main,
        status: status,
        boundAt: status == PatientStatus.active
            ? t.subtract(const Duration(days: 30))
            : null,
        createdAt: t.subtract(const Duration(days: 40)),
      );
      if (injury != null) {
        final String injuryId = 'inj-$id';
        injuries[injuryId] = FakeInjuryRow(
          id: injuryId,
          patientId: id,
          label: injury,
          referenceDate: today.addDays(-35),
          startedOn: today.addDays(-35),
          closedOn: closedInjury ? today.addDays(-2) : null,
        );
        plans['plan-$id'] = FakePlanRow(
          id: 'plan-$id',
          patientId: id,
          injuryId: injuryId,
          closed: closedInjury,
        );
      }
    }

    patient(
      'pat-jonas',
      'Jonas',
      'Keller',
      practice: 'practice-1',
      main: 'ph-anna',
      injury: 'Kreuzband',
    );
    _copyTemplate(plans['plan-pat-jonas']!, templates.first.payload);
    final FakePlanRow jonasPlan = plans['plan-pat-jonas']!;
    jonasPlan.currentPhaseId = jonasPlan.phases.last.id;
    patient(
      'pat-mia',
      'Mia',
      'Brandt',
      practice: 'practice-1',
      main: 'ph-ben',
      injury: 'Sprunggelenk',
    );
    patient(
      'pat-lea',
      'Lea',
      null,
      practice: 'practice-1',
      main: 'ph-anna',
      status: PatientStatus.invited,
      injury: 'Schulter',
    );
    invitations.add(
      FakeInvitationRow(
        patientId: 'pat-lea',
        code: 'K7M2Q9XH4T',
        expiresAt: t.add(const Duration(days: 10)),
      ),
    );
    patient(
      'pat-tom',
      'Tom',
      'Özdemir',
      practice: 'practice-1',
      main: 'ph-ben',
      status: PatientStatus.invited,
      injury: 'Rücken',
    );
    invitations.add(
      FakeInvitationRow(
        patientId: 'pat-tom',
        code: 'Q3W8E5R2T7',
        expiresAt: t.subtract(const Duration(days: 1)),
      ),
    );
    patient(
      'pat-eva',
      'Eva',
      'Schröder',
      practice: 'practice-1',
      main: 'ph-anna',
      status: PatientStatus.accessDeleted,
      injury: 'Hüfte',
    );
    patient(
      'pat-ida',
      'Ida',
      'Lang',
      practice: 'practice-1',
      main: 'ph-anna',
      injury: 'Ellenbogen',
      closedInjury: true,
    );
    patient(
      'pat-nord',
      'Nils',
      'Nord',
      practice: 'practice-2',
      main: 'ph-clara',
      injury: 'Knie',
    );

    warnings.addAll(<FakeWarningRow>[
      FakeWarningRow(
        id: 'w-1',
        patientId: 'pat-jonas',
        reasonCode: 'pain_high',
        triggerCheckupId: 'dc-1',
        localDay: today.addDays(-1),
        dailyCheckupId: 'dc-pat-jonas-1',
      ),
      for (int k = 0; k < 3; k++)
        FakeWarningRow(
          id: 'w-mood-$k',
          patientId: 'pat-mia',
          reasonCode: 'mood_low_streak',
          triggerCheckupId: 'dc-mia',
          localDay: today.addDays(k - 2),
          dailyCheckupId: 'dc-pat-mia-${2 - k}',
        ),
      FakeWarningRow(
        id: 'w-seen',
        patientId: 'pat-mia',
        reasonCode: 'swelling_severe',
        seen: true,
        localDay: today.addDays(-9),
        dailyCheckupId: 'dc-pat-mia-9',
      ),
    ]);
    _seedOverview(today);

    treaters['tr-1'] = (
      'pat-jonas',
      const Treater(id: 'tr-1', role: 'Arzt', name: 'Dr. Sommer'),
    );
    appointments['ap-own'] = (
      'pat-jonas',
      PhysioAppointment(
        id: 'ap-own',
        startsAt: t.subtract(const Duration(days: 3)),
        title: 'Kontrolle',
        author: AppointmentAuthor.physio,
        createdBy: 'ph-anna',
        treaterId: 'tr-1',
      ),
    );
    appointments['ap-ben'] = (
      'pat-jonas',
      PhysioAppointment(
        id: 'ap-ben',
        startsAt: t.add(const Duration(days: 4)),
        title: 'Krafttest',
        author: AppointmentAuthor.physio,
        createdBy: 'ph-ben',
      ),
    );
    appointments['ap-patient'] = (
      'pat-jonas',
      PhysioAppointment(
        id: 'ap-patient',
        startsAt: t.subtract(const Duration(days: 1)),
        title: 'Hausarzt',
        author: AppointmentAuthor.patient,
        createdBy: 'anon-1',
      ),
    );
    history['h-1'] = (
      'pat-jonas',
      HistoryEntry(
        id: 'h-1',
        kind: 'OP',
        title: 'Kreuzbandplastik',
        occurredOn: today.addDays(-40),
      ),
    );
  }

  /// Daten für Kacheln, Details und Historie (Szenarien und Tests): Jonas mit
  /// Check-ups, Training, Bewertungen, Fragen und Notizen; Mia mit
  /// Stimmungsmeldung und einer früheren, abgeschlossenen Verletzung.
  void _seedOverview(LocalDay today) {
    void checkup(
      String patient,
      String injury,
      int daysAgo,
      int pain, {
      int wellbeing = 4,
      int motivation = 3,
      int swelling = 1,
      DailyLimitation limitations = DailyLimitation.mild,
      int mood = 4,
    }) {
      checkups.add(
        FakeCheckupRow(
          id: 'dc-$patient-$daysAgo',
          patientId: patient,
          injuryId: injury,
          value: CheckupDay(
            day: today.addDays(-daysAgo),
            pain: pain,
            wellbeing: wellbeing,
            motivation: motivation,
            swelling: swelling,
            limitations: limitations,
            mood: mood,
          ),
        ),
      );
    }

    const List<int> jonasPain = <int>[
      3, 8, 5, 4, 4, 5, 6, 5, 4, 3, 5, 6, 7, 6, 5, 4, 3, 2, 4, 5, 6, 5, 4, 3, //
      4, 5, 6,
    ];
    for (int d = 0; d < jonasPain.length; d++) {
      if (d % 6 == 4) continue; // Tage ohne Check-up
      checkup(
        'pat-jonas',
        'inj-pat-jonas',
        d,
        jonasPain[d],
        swelling: d == 0 ? 0 : 1,
        limitations: d < 3 ? DailyLimitation.none : DailyLimitation.mild,
      );
    }
    for (int d = 0; d < 3; d++) {
      checkup('pat-mia', 'inj-pat-mia', d, 4, mood: 1, wellbeing: 2);
    }
    checkup('pat-mia', 'inj-pat-mia', 9, 6, swelling: 3);

    const List<int> trained = <int>[1, 2, 3, 5, 6, 7, 9, 10, 11, 13, 14];
    for (final int d in trained) {
      trainingDays.add(
        FakeScoped<TrainingDay>(
          'pat-jonas',
          'inj-pat-jonas',
          TrainingDay(
            day: today.addDays(-d),
            doneCount: 3,
            plannedCount: 4,
            rating: d.isEven ? 4 : null,
          ),
        ),
      );
    }
    for (final (int d, String name, String? reason) in <(int, String, String?)>[
      (1, 'Wadenheben', 'material'),
      (2, 'Brücke', null),
      (6, 'Kniebeuge am Stuhl', 'pain'),
    ]) {
      skipped.add(
        FakeScoped<SkippedExercise>(
          'pat-jonas',
          'inj-pat-jonas',
          SkippedExercise(
            exerciseName: name,
            localDay: today.addDays(-d),
            reason: reason == null
                ? null
                : SkipReason.values.firstWhere(
                    (SkipReason r) => r.wire == reason,
                  ),
          ),
        ),
      );
    }
    streaks.add(FakeStreakRow('pat-jonas', 12, today.addDays(-1)));

    void rated(
      int daysAgo,
      String key,
      String name, {
      int easy = 0,
      int right = 0,
      int hard = 0,
      int pain = 0,
      int weight = 0,
    }) {
      feedback.add(
        FakeScoped<ExerciseFeedback>(
          'pat-jonas',
          'inj-pat-jonas',
          ExerciseFeedback(
            exerciseId: key,
            exerciseName: name,
            easyCount: easy,
            rightCount: right,
            hardCount: hard,
            painCount: pain,
            weightIncreasedCount: weight,
            lastLocalDay: today.addDays(-daysAgo),
          ),
        ),
      );
    }

    rated(2, 'ex-kniebeuge', 'Kniebeuge am Stuhl', pain: 1);
    rated(4, 'ex-kniebeuge', 'Kniebeuge am Stuhl', hard: 1);
    rated(9, 'ex-kniebeuge', 'Kniebeuge am Stuhl', right: 2, weight: 1);
    rated(3, 'ex-wadenheben', 'Wadenheben', right: 1);
    rated(8, 'ex-wadenheben', 'Wadenheben', easy: 2);
    rated(5, 'ex-bruecke', 'Brücke', hard: 1);
    rated(40, 'ex-bruecke', 'Brücke', pain: 3);
    rated(6, 'item-geloescht', 'Gelöschte Übung', right: 1);

    DateTime ago(int days) => now.subtract(Duration(days: days));
    for (final FakeQuestionRow q in <FakeQuestionRow>[
      FakeQuestionRow(
        id: 'q-1',
        patientId: 'pat-jonas',
        injuryId: 'inj-pat-jonas',
        text: 'Darf ich wieder joggen?',
        createdAt: ago(12),
      ),
      FakeQuestionRow(
        id: 'q-2',
        patientId: 'pat-jonas',
        injuryId: 'inj-pat-jonas',
        text: 'Wie lange brauche ich die Schiene noch?',
        createdAt: ago(5),
      ),
      FakeQuestionRow(
        id: 'q-3',
        patientId: 'pat-jonas',
        injuryId: 'inj-pat-jonas',
        text: 'Ist das Ziehen im Knie normal?',
        createdAt: ago(20),
        discussedAt: ago(15),
        discussedBy: 'ph-anna',
      ),
    ]) {
      questions[q.id] = q;
    }
    for (final FakeNoteRow n in <FakeNoteRow>[
      FakeNoteRow(
        id: 'n-1',
        patientId: 'pat-jonas',
        injuryId: 'inj-pat-jonas',
        text: 'Kniebeuge sauber. Treppe abwärts noch unsicher.',
        createdAt: ago(6),
        authorId: 'ph-anna',
      ),
      FakeNoteRow(
        id: 'n-2',
        patientId: 'pat-jonas',
        injuryId: 'inj-pat-jonas',
        text: 'Belastung steigern.\nNächste Woche Krafttest.',
        createdAt: ago(2),
        authorId: 'ph-ben',
      ),
    ]) {
      notes[n.id] = n;
    }

    // Mia: frühere, abgeschlossene Verletzung mit Plan, Training und Notiz.
    injuries['inj-pat-mia-alt'] = FakeInjuryRow(
      id: 'inj-pat-mia-alt',
      patientId: 'pat-mia',
      label: 'Schulter',
      referenceDate: today.addDays(-300),
      startedOn: today.addDays(-300),
      closedOn: today.addDays(-36),
    );
    plans['plan-pat-mia-alt'] = FakePlanRow(
      id: 'plan-pat-mia-alt',
      patientId: 'pat-mia',
      injuryId: 'inj-pat-mia-alt',
      closed: true,
      currentPhaseId: 'ph-alt-2',
      phases: <Phase>[
        const Phase(
          id: 'ph-alt-1',
          position: 0,
          title: 'Mobilisation',
          plannedWeeks: 3,
        ),
        const Phase(
          id: 'ph-alt-2',
          position: 1,
          title: 'Kräftigung',
          plannedWeeks: 6,
        ),
      ],
    );
    for (final (int d, int pain) in <(int, int)>[
      (299, 7),
      (298, 6),
      (290, 5),
      (270, 3),
      (250, 2),
    ]) {
      checkup('pat-mia', 'inj-pat-mia-alt', d, pain);
    }
    for (final int d in <int>[295, 280, 260, 255]) {
      trainingDays.add(
        FakeScoped<TrainingDay>(
          'pat-mia',
          'inj-pat-mia-alt',
          TrainingDay(day: today.addDays(-d), doneCount: 2),
        ),
      );
    }
    notes['n-mia-alt'] = FakeNoteRow(
      id: 'n-mia-alt',
      patientId: 'pat-mia',
      injuryId: 'inj-pat-mia-alt',
      text: 'Beweglichkeit wieder frei.',
      createdAt: ago(40),
      authorId: 'ph-ben',
    );
  }
}
