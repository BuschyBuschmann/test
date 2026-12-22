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
//
// Für Tests: [failNext] (vor oder nach der Wirkung, z. B. „Antwort verloren“),
// [hold] (Antwort zurückhalten, für Rennen), [expireSession],
// [dropSessionLocally], [calls].
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../backend/physio_backend.dart';
import '../logic/account.dart' show SessionRefresh;
import '../logic/backend_failure.dart';
import '../logic/clock.dart';
import '../logic/framework.dart';
import '../logic/json_support.dart';
import '../logic/new_patient_form.dart';
import '../logic/physio_patient_list.dart';
import '../logic/physio_warnings.dart';
import '../logic/plan_draft.dart' show ExerciseDefaults;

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
  });

  final String id;
  final String patientId;
  final String reasonCode;
  final String? triggerCheckupId;
  bool seen;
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
    await Future<void>.delayed(Duration.zero);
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
      ),
      for (int k = 0; k < 3; k++)
        FakeWarningRow(
          id: 'w-mood-$k',
          patientId: 'pat-mia',
          reasonCode: 'mood_low_streak',
          triggerCheckupId: 'dc-mia',
        ),
      FakeWarningRow(
        id: 'w-seen',
        patientId: 'pat-mia',
        reasonCode: 'swelling_severe',
        seen: true,
      ),
    ]);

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
}
