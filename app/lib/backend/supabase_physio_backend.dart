// Supabase-Anbindung des Physio-Bereichs hinter [PhysioBackend] (Plan F2-7, 2
// unten). Nur hier, in den Nachbardateien und in den Einstiegen wird
// `supabase_flutter` importiert. Gegen den lokalen Mini-Stack (GoTrue,
// PostgREST, Storage; L9) geprüft, nicht gegen ein echtes Supabase-Projekt
// (X2-L6): Formen der `TABLE`-Antworten und Auth-Fehlercodes dort bestätigt,
// Laufzeitverhalten im echten Projekt offen; die Abbildung der Zeilen ist
// unit-getestet.
//
// Sicherheit (L6-A2, Risiko 4): Anmelden gelingt für jedes Auth-Konto; erst die
// `physios`-Zeile entscheidet. Fehlt sie oder scheitert die Prüfung, wird die
// Sitzung sofort lokal beendet. RLS bleibt die eigentliche Grenze.
import 'dart:async';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../logic/account.dart' show SessionRefresh;
import '../logic/backend_failure.dart';
import '../logic/clock.dart' show LocalDay;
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
import 'physio_backend.dart';
import 'physio_row_mapping.dart';
import 'row_mapping.dart'
    show
        kHistoryColumns,
        kInjuryColumns,
        kPhaseColumns,
        kPlanColumns,
        kPlanItemColumns,
        kTreaterColumns,
        historyFromRow,
        injuryFromRow,
        planFromRows,
        treaterFromRow;
import 'supabase_errors.dart';

class SupabasePhysioBackend implements PhysioBackend {
  SupabasePhysioBackend(
    this._client, {
    this.requestTimeout = const Duration(seconds: 20),
    this.fileTimeout = const Duration(seconds: 90),
    this.exercisePageSize = 500,
  });

  final SupabaseClient _client;

  /// Zeitlimit je Anfrage (technischer Richtwert wie in der Patienten-App).
  final Duration requestTimeout;

  /// Zeitgrenze für Dateien (Hochladen, Laden, Löschen, Auflisten).
  final Duration fileTimeout;

  /// Zeilen je Seite beim Laden der Übungen (PostgREST kappt bei `max_rows`,
  /// 1000; die Liste lädt nach, bis die Gesamtzahl erreicht ist).
  final int exercisePageSize;

  Future<T> _guard<T>(Future<T> Function() op) =>
      guardBackend<T>(op, timeout: requestTimeout);

  List<Json> _rows(Object? r) {
    if (r is! List) unreadable('Liste erwartet');
    return <Json>[for (final Object? item in r) asJson(item, 'Zeile')];
  }

  static const BackendFailure _notAllowed = BackendFailure(
    FailureKind.rejected,
    sqlState: '42501',
    message: 'not_allowed',
  );

  /// Die Übung wurde inzwischen anders geändert (gleiche ID, anderer Inhalt).
  static const BackendFailure _conflict = BackendFailure(
    FailureKind.rejected,
    sqlState: 'P0001',
    message: 'conflict',
  );

  // -------------------------------------------------------------------------
  // Sitzung
  // -------------------------------------------------------------------------

  @override
  bool get hasSession => _client.auth.currentSession != null;

  @override
  Stream<PhysioAuthEvent> get authEvents => _client.auth.onAuthStateChange
      .where((AuthState s) => s.event == AuthChangeEvent.signedOut)
      .map((_) => PhysioAuthEvent.signedOut);

  @override
  Future<SessionRestore> restoreSession() => _guard(() async {
    final User? user = _client.auth.currentSession?.user;
    if (user == null) return SessionRestore.none;
    if (user.isAnonymous) return const SessionRestore(RestoreKind.anonymous);
    final PhysioProfile? profile = await _profileOf(user);
    if (profile == null) {
      await signOut();
      return const SessionRestore(RestoreKind.notPhysio);
    }
    _acceptedUserId = user.id;
    return SessionRestore(RestoreKind.physio, profile);
  });

  @override
  Future<PhysioProfile> signIn(String email, String password) async {
    final AuthResponse response;
    // Die Anfrage läuft nach dem Zeitlimit weiter; deshalb merken.
    Future<AuthResponse>? attempt;
    try {
      response = await _guard(
        () => attempt = _client.auth.signInWithPassword(
          email: email,
          password: password,
        ),
      );
    } on BackendFailure catch (f) {
      if (f.kind == FailureKind.timeout && attempt != null) {
        unawaited(_dropLateSignIn(attempt!));
      }
      // Ergebnis unklar (Zeitüberschreitung, Server, Netz): eine dabei doch
      // entstandene Passwort-Sitzung nie ungeprüft zurücklassen. Eine
      // anonyme Patientensitzung bleibt unberührt.
      if (_unclear(f) && _hasPasswordSession) await signOut();
      rethrow;
    }
    final User? user = response.user;
    _acceptedUserId = user?.id;
    try {
      if (user == null || user.isAnonymous) throw const NotPhysioException();
      final PhysioProfile? profile = await _guard(() => _profileOf(user));
      if (profile == null) throw const NotPhysioException();
      return profile;
    } on Object {
      // Nie ungeprüft angemeldet bleiben (L6-A2).
      await signOut();
      rethrow;
    }
  }

  /// Konto der übernommenen Sitzung (in Prüfung oder geprüft).
  String? _acceptedUserId;

  /// Eine Anmeldung, deren Zeitlimit schon ablief: Kommt ihre Antwort doch
  /// noch, hat `supabase_flutter` die Sitzung bereits gespeichert, ohne dass
  /// die Rolle geprüft wäre. Sie wird sofort wieder abgemeldet (L6-A2), außer
  /// dasselbe Konto ist inzwischen durch einen neuen Versuch angemeldet.
  ///
  /// Bewusst so: `supabase_flutter` kennt nur eine Sitzung. Überschreibt die
  /// späte Antwort eines anderen Kontos die inzwischen geprüfte neue Sitzung,
  /// bleibt danach keine Sitzung (weder gemischt noch ungeprüft); die App
  /// erhält das Abmelde-Ereignis und die Person meldet sich neu an. Das
  /// Wiederherstellen der überschriebenen Sitzung aus ihrem Refresh-Token
  /// wäre Komfort auf Kosten eines weiteren ungeprüften Zustands.
  Future<void> _dropLateSignIn(Future<AuthResponse> attempt) async {
    final AuthResponse late;
    try {
      late = await attempt;
    } on Object {
      return; // Gescheitert: keine Sitzung entstanden.
    }
    final String? token = late.session?.accessToken;
    if (token == null || late.user?.id == _acceptedUserId) return;
    if (_client.auth.currentSession?.accessToken != token) return;
    await signOut();
  }

  static bool _unclear(BackendFailure f) =>
      f.kind == FailureKind.timeout ||
      f.kind == FailureKind.server ||
      f.kind == FailureKind.unreachable;

  bool get _hasPasswordSession {
    final User? u = _client.auth.currentUser;
    return u != null && !u.isAnonymous;
  }

  /// `physios`-Zeile des Kontos plus Praxisname; `null` ohne Zeile.
  Future<PhysioProfile?> _profileOf(User user) async {
    final List<Json> physios = _rows(
      await _client
          .from('physios')
          .select(kPhysioColumns)
          .eq('id', user.id)
          .limit(1),
    );
    if (physios.isEmpty) return null;
    final List<Json> practices = _rows(
      await _client
          .from('practices')
          .select(kPracticeColumns)
          .eq('id', reqString(physios.first, 'practice_id'))
          .limit(1),
    );
    if (practices.isEmpty) return null;
    return physioProfileFromRows(
      physios.first,
      practices.first,
      email: user.email,
    );
  }

  @override
  Future<void> signOut() async {
    _acceptedUserId = null;
    try {
      await _client.auth.signOut(scope: SignOutScope.local);
    } on Exception {
      // Offline schlägt die Abmeldung am Server fehl; lokal ist die Sitzung
      // trotzdem verworfen.
    }
  }

  @override
  Future<SessionRefresh> refreshSession() async {
    try {
      await _client.auth.refreshSession().timeout(requestTimeout);
      return SessionRefresh.refreshed;
    } on AuthSessionMissingException {
      return SessionRefresh.accountGone;
    } on AuthRetryableFetchException {
      return SessionRefresh.unavailable;
    } on AuthException catch (e) {
      return kAccountGoneAuthCodes.contains(e.code)
          ? SessionRefresh.accountGone
          : SessionRefresh.unavailable;
    } on Exception {
      return SessionRefresh.unavailable;
    }
  }

  // -------------------------------------------------------------------------
  // Liste, Patientenseite
  // -------------------------------------------------------------------------

  @override
  Future<List<PatientListRow>> loadPatientList() => _guard(() async {
    return <PatientListRow>[
      for (final Json r in _rows(
        await _client.from('v_patient_list').select(kPatientListColumns),
      ))
        PatientListRow.fromViewRow(r),
    ];
  });

  @override
  Future<List<PracticePhysio>> loadPracticePhysios() => _guard(() async {
    return <PracticePhysio>[
      for (final Json r in _rows(
        await _client
            .from('physios')
            .select(kPhysioColumns)
            .order('display_name', ascending: true),
      ))
        practicePhysioFromRow(r),
    ];
  });

  @override
  Future<PatientOverview?> loadPatient(String patientId) => _guard(() async {
    final List<Json> rows = _rows(
      await _client
          .from('v_patient_list')
          .select(kPatientListColumns)
          .eq('patient_id', patientId)
          .limit(1),
    );
    if (rows.isEmpty) return null;
    final PatientListRow row = PatientListRow.fromViewRow(rows.first);
    Injury? injury;
    int phases = 0;
    int items = 0;
    final String? injuryId = row.injuryId;
    if (injuryId != null) {
      final List<Json> injuries = _rows(
        await _client
            .from('injuries')
            .select(kInjuryColumns)
            .eq('id', injuryId)
            .limit(1),
      );
      if (injuries.isNotEmpty) injury = injuryFromRow(injuries.first);
      final List<Json> plans = _rows(
        await _client
            .from('plans')
            .select('id')
            .eq('injury_id', injuryId)
            .limit(1),
      );
      if (plans.isNotEmpty) {
        final String planId = reqString(plans.first, 'id');
        phases = _rows(
          await _client.from('phases').select('id').eq('plan_id', planId),
        ).length;
        items = _rows(
          await _client.from('plan_items').select('id').eq('plan_id', planId),
        ).length;
      }
    }
    Future<int> count(String table) async => _rows(
      await _client.from(table).select('id').eq('patient_id', patientId),
    ).length;
    return PatientOverview(
      row: row,
      referenceDate: injury?.referenceDate,
      phaseCount: phases,
      itemCount: items,
      treaterCount: await count('treaters'),
      appointmentCount: await count('appointments'),
      historyCount: await count('history_entries'),
    );
  });

  @override
  Future<void> setMainPhysio(String patientId, String physioId) =>
      _guard(() async {
        await _client.rpc(
          'set_main_physio',
          params: <String, Object?>{
            'p_patient_id': patientId,
            'p_physio_id': physioId,
          },
        );
      });

  /// Zwei Schreibvorgänge nacheinander (Patient, Verletzung), **nicht atomar**:
  /// Scheitert der zweite, steht der neue Nachname schon. Das Formular behält
  /// seine Eingaben, „Speichern“ schreibt beide noch einmal mit festen Werten;
  /// die Wiederholung ist deshalb gefahrlos und endet vollständig.
  @override
  Future<void> updatePatientData(String patientId, PatientDataChange change) =>
      _guard(() async {
        final List<Json> patients = _rows(
          await _client
              .from('patients')
              .update(<String, Object?>{'last_name': change.lastName})
              .eq('id', patientId)
              .select('id'),
        );
        if (patients.isEmpty) throw _notAllowed;
        final List<Json> injuries = _rows(
          await _client
              .from('injuries')
              .update(<String, Object?>{
                'label': change.injuryLabel,
                'reference_date': change.referenceDate.toString(),
              })
              .eq('id', change.injuryId)
              .eq('patient_id', patientId)
              .select('id'),
        );
        if (injuries.isEmpty) throw _notAllowed;
      });

  // -------------------------------------------------------------------------
  // Neuer Patient, Einladung
  // -------------------------------------------------------------------------

  @override
  Future<NewPatientResult> createPatient(NewPatientRequest request) =>
      _guard(() async {
        final Object? answer = await _client.rpc(
          'create_patient',
          params: request.toRpcParams(),
        );
        try {
          return newPatientFromRpc(answer);
        } on UnreadableDataException {
          // Unbekannte Antwortform: Ergebnis unklar (der Patient kann
          // angelegt sein); die Wiederholung mit derselben ID ist sicher.
          throw const BackendFailure(
            FailureKind.timeout,
            message: 'unknown_create_patient_result',
          );
        }
      });

  @override
  Future<InvitationCode> regenerateInvitation(String patientId) =>
      _guard(() async {
        final Object? answer = await _client.rpc(
          'regenerate_invitation',
          params: <String, Object?>{'p_patient_id': patientId},
        );
        try {
          return invitationFromRpc(answer, 'regenerate_invitation');
        } on UnreadableDataException {
          throw const BackendFailure(
            FailureKind.timeout,
            message: 'unknown_regenerate_result',
          );
        }
      });

  @override
  Future<List<PlanTemplateOption>> loadTemplates() => _guard(() async {
    return <PlanTemplateOption>[
      for (final Json r in _rows(
        await _client
            .from('plan_templates')
            .select(kTemplateColumns)
            .order('name', ascending: true),
      ))
        templateFromRow(r),
    ];
  });

  // -------------------------------------------------------------------------
  // Plan-Editor
  // -------------------------------------------------------------------------

  @override
  Future<PlanEditData?> loadPlanForEdit(String patientId) => _guard(() async {
    final List<Json> patients = _rows(
      await _client
          .from('patients')
          .select(kPatientNameColumns)
          .eq('id', patientId)
          .limit(1),
    );
    if (patients.isEmpty) return null;
    final Json patient = patients.first;
    final List<ExerciseOption> exercises = <ExerciseOption>[
      for (final Json r in _rows(
        await _client
            .from('exercises')
            .select(kExerciseOptionColumns)
            .order('name', ascending: true),
      ))
        exerciseOptionFromRow(r),
    ];
    final List<Json> injuryRows = _rows(
      await _client
          .from('injuries')
          .select(kInjuryColumns)
          .eq('patient_id', patientId)
          .isFilter('closed_on', null)
          .limit(1),
    );
    final Injury? injury = injuryRows.isEmpty
        ? null
        : injuryFromRow(injuryRows.first);
    Plan? plan;
    if (injury != null) {
      // Ändert jemand den Plan während des Ladens, passen Phasen und
      // Positionen evtl. nicht zusammen: bis zu drei Versuche, bis die
      // Version vor und nach dem Lesen übereinstimmt.
      for (int attempt = 0; attempt < 3; attempt++) {
        final List<Json> planRows = _rows(
          await _client
              .from('plans')
              .select(kPlanColumns)
              .eq('injury_id', injury.id)
              .limit(1),
        );
        if (planRows.isEmpty) break;
        final String planId = reqString(planRows.first, 'id');
        final List<Json> phaseRows = _rows(
          await _client
              .from('phases')
              .select(kPhaseColumns)
              .eq('plan_id', planId)
              .order('position', ascending: true),
        );
        final List<Json> itemRows = _rows(
          await _client
              .from('plan_items')
              .select(kPlanItemColumns)
              .eq('plan_id', planId)
              .order('position', ascending: true),
        );
        plan = planFromRows(planRows.first, phaseRows, itemRows);
        final List<Json> after = _rows(
          await _client.from('plans').select('version').eq('id', planId),
        );
        if (after.isNotEmpty &&
            reqInt(after.first, 'version') == plan.version) {
          break;
        }
      }
    }
    return PlanEditData(
      patientId: patientId,
      firstName: reqString(patient, 'first_name'),
      lastName: optStringOrNull(patient, 'last_name'),
      injury: injury,
      plan: plan,
      exercises: exercises,
    );
  });

  @override
  Future<int> savePlan(String patientId, int expectedVersion, Json payload) =>
      _guard(() async {
        final Object? answer = await _client.rpc(
          'save_plan',
          params: <String, Object?>{
            'p_patient_id': patientId,
            'p_expected_version': expectedVersion,
            'p_plan': payload,
          },
        );
        try {
          return intFromRpc(answer, 'save_plan');
        } on UnreadableDataException {
          // Gespeichert ist evtl. schon: der Editor klärt das beim nächsten
          // Versuch über den Konflikt-Abgleich.
          throw const BackendFailure(
            FailureKind.timeout,
            message: 'unknown_save_plan_result',
          );
        }
      });

  // -------------------------------------------------------------------------
  // Akte (direkt unter RLS, Client-IDs, A10)
  // -------------------------------------------------------------------------

  @override
  Future<PhysioRecord> loadRecord(String patientId) => _guard(() async {
    final List<Treater> treaters = <Treater>[
      for (final Json r in _rows(
        await _client
            .from('treaters')
            .select(kTreaterColumns)
            .eq('patient_id', patientId)
            .order('name', ascending: true),
      ))
        treaterFromRow(r),
    ];
    final List<PhysioAppointment> appointments = <PhysioAppointment>[
      for (final Json r in _rows(
        await _client
            .from('appointments')
            .select(kPhysioAppointmentColumns)
            .eq('patient_id', patientId)
            .order('starts_at', ascending: true),
      ))
        physioAppointmentFromRow(r),
    ];
    final List<HistoryEntry> history = <HistoryEntry>[
      for (final Json r in _rows(
        await _client
            .from('history_entries')
            .select(kHistoryColumns)
            .eq('patient_id', patientId)
            .order('occurred_on', ascending: false),
      ))
        historyFromRow(r),
    ];
    return PhysioRecord(
      treaters: treaters,
      appointments: appointments,
      history: history,
    );
  });

  /// Einfügen mit Client-ID; existiert die Zeile schon (`23505`, z. B. weil
  /// eine frühere Antwort verloren ging), werden die Werte gesetzt. Das
  /// Ändern muss eine Zeile treffen, sonst fehlt das Recht (RLS).
  Future<void> _save(
    String table,
    String id,
    String patientId,
    Json values,
  ) async {
    try {
      await _client.from(table).insert(<String, Object?>{
        'id': id,
        'patient_id': patientId,
        ...values,
      });
      return;
    } on PostgrestException catch (e) {
      if (e.code != '23505') rethrow;
    }
    await _update(table, id, values);
  }

  Future<void> _update(String table, String id, Json values) async {
    final List<Json> rows = _rows(
      await _client.from(table).update(values).eq('id', id).select('id'),
    );
    if (rows.isEmpty) throw _notAllowed;
  }

  /// Löschen ist idempotent: trifft es keine Zeile (schon gelöscht), gilt es
  /// als erledigt.
  Future<void> _delete(String table, String id) async {
    await _client.from(table).delete().eq('id', id);
  }

  @override
  Future<void> saveTreater(String patientId, TreaterInput input) =>
      _guard(() => _save('treaters', input.id, patientId, input.toValues()));

  @override
  Future<void> deleteTreater(String id) =>
      _guard(() => _delete('treaters', id));

  @override
  Future<void> saveAppointment(String patientId, AppointmentInput input) =>
      _guard(
        () => _save('appointments', input.id, patientId, input.toValues()),
      );

  @override
  Future<void> deleteAppointment(String id) =>
      _guard(() => _delete('appointments', id));

  @override
  Future<void> saveHistoryEntry(String patientId, HistoryInput input) => _guard(
    () => _save('history_entries', input.id, patientId, input.toValues()),
  );

  @override
  Future<void> deleteHistoryEntry(String id) =>
      _guard(() => _delete('history_entries', id));

  // -------------------------------------------------------------------------
  // Übersicht (Sichten und RPCs aus Migration 11)
  // -------------------------------------------------------------------------

  /// Alle Zeilen einer Sicht für einen Patienten; [refine] ergänzt Filter und
  /// Sortierung. Spalten stehen einzeln (nie `select=*`).
  Future<List<Json>> _viewRows(
    String view,
    String columns,
    String patientId, {
    PostgrestTransformBuilder<PostgrestList> Function(
      PostgrestFilterBuilder<PostgrestList> q,
    )?
    refine,
  }) async {
    final PostgrestFilterBuilder<PostgrestList> q = _client
        .from(view)
        .select(columns)
        .eq('patient_id', patientId);
    return _rows(await (refine == null ? q : refine(q)));
  }

  @override
  Future<WellbeingSnapshot> loadWellbeing(String patientId) => _guard(() async {
    final List<Json> rows = await _viewRows(
      'v_wellbeing_overview',
      kWellbeingColumns,
      patientId,
    );
    return rows.isEmpty
        ? const WellbeingSnapshot()
        : WellbeingSnapshot.fromViewRow(rows.first);
  });

  @override
  Future<List<WarningNotice>> loadWarningNotices(String patientId) =>
      _guard(() async {
        return <WarningNotice>[
          for (final Json r in await _viewRows(
            'v_warning_messages',
            kWarningMessageColumns,
            patientId,
          ))
            WarningNotice.fromViewRow(r),
        ];
      });

  @override
  Future<List<CheckupDay>> loadPainTrend(
    String patientId,
    String injuryId,
    LocalDay from,
  ) => _guard(() async {
    return <CheckupDay>[
      for (final Json r in await _viewRows(
        'v_pain_trend',
        kPainTrendColumns,
        patientId,
        refine: (q) => q
            .eq('injury_id', injuryId)
            .gte('local_day', from.toString())
            .order('local_day', ascending: true),
      ))
        CheckupDay.fromViewRow(r),
    ];
  });

  @override
  Future<TrainingSince?> loadTrainingSince(String patientId) =>
      _guard(() async {
        final List<Json> rows = await _viewRows(
          'v_training_since_last_appointment',
          kTrainingSinceColumns,
          patientId,
          refine: (q) => q.limit(1),
        );
        return rows.isEmpty ? null : TrainingSince.fromViewRow(rows.first);
      });

  @override
  Future<List<TrainingDay>> loadTrainingDays(
    String patientId,
    String injuryId,
    LocalDay from,
  ) => _guard(() async {
    return <TrainingDay>[
      for (final Json r in await _viewRows(
        'v_training_days',
        kTrainingDayColumns,
        patientId,
        refine: (q) => q
            .eq('injury_id', injuryId)
            .gte('local_day', from.toString())
            .order('local_day', ascending: true),
      ))
        TrainingDay.fromViewRow(r),
    ];
  });

  @override
  Future<List<ExerciseFeedback>> loadExerciseFeedback(
    String patientId,
    String injuryId,
    LocalDay from,
  ) => _guard(() async {
    return <ExerciseFeedback>[
      for (final Json r in await _viewRows(
        'v_exercise_feedback',
        kExerciseFeedbackColumns,
        patientId,
        refine: (q) => q
            .eq('injury_id', injuryId)
            .gte('local_day', from.toString())
            .order('local_day', ascending: true),
      ))
        ExerciseFeedback.fromViewRow(r),
    ];
  });

  @override
  Future<InjuryRecord?> loadPlanPhases(String patientId, String injuryId) =>
      _guard(() async {
        final List<Json> rows = await _viewRows(
          'v_injury_history',
          kInjuryHistoryColumns,
          patientId,
          refine: (q) => q.eq('injury_id', injuryId).limit(1),
        );
        return rows.isEmpty ? null : InjuryRecord.fromViewRow(rows.first);
      });

  @override
  Future<List<PracticeQuestion>> loadQuestions(String patientId) =>
      _guard(() async {
        return <PracticeQuestion>[
          for (final Json r in await _viewRows(
            'v_patient_questions',
            kPatientQuestionColumns,
            patientId,
            refine: (q) => q.order('created_at', ascending: true),
          ))
            PracticeQuestion.fromViewRow(r),
        ];
      });

  @override
  Future<List<PracticeNote>> loadNotes(String patientId) => _guard(() async {
    return <PracticeNote>[
      for (final Json r in await _viewRows(
        'v_practice_notes',
        kPracticeNoteColumns,
        patientId,
        refine: (q) => q.order('created_at', ascending: false),
      ))
        PracticeNote.fromViewRow(r),
    ];
  });

  @override
  Future<List<InjuryRecord>> loadInjuryHistory(String patientId) =>
      _guard(() async {
        return <InjuryRecord>[
          for (final Json r in await _viewRows(
            'v_injury_history',
            kInjuryHistoryColumns,
            patientId,
            refine: (q) => q.order('started_on', ascending: false),
          ))
            InjuryRecord.fromViewRow(r),
        ];
      });

  @override
  Future<InjuryDetail> loadInjuryDetail(String patientId, String injuryId) =>
      _guard(() async {
        final List<PainPoint> pain = <PainPoint>[
          for (final Json r in await _viewRows(
            'v_pain_trend',
            kPainTrendColumns,
            patientId,
            refine: (q) =>
                q.eq('injury_id', injuryId).order('local_day', ascending: true),
          ))
            CheckupDay.fromViewRow(r).painPoint,
        ];
        final List<PracticeNote> notes = <PracticeNote>[
          for (final Json r in await _viewRows(
            'v_practice_notes',
            kPracticeNoteColumns,
            patientId,
            refine: (q) => q
                .eq('injury_id', injuryId)
                .order('created_at', ascending: false),
          ))
            PracticeNote.fromViewRow(r),
        ];
        return InjuryDetail(injuryId: injuryId, pain: pain, notes: notes);
      });

  @override
  Future<void> markWarningsSeen(String patientId, List<String> signIds) =>
      _guard(() async {
        await _client.rpc(
          'mark_warnings_seen',
          params: <String, Object?>{
            'p_patient_id': patientId,
            'p_sign_ids': signIds,
          },
        );
      });

  @override
  Future<void> setQuestionDiscussed(String questionId, bool discussed) =>
      _guard(() async {
        await _client.rpc(
          'mark_question_discussed',
          params: <String, Object?>{
            'p_question_id': questionId,
            'p_discussed': discussed,
          },
        );
      });

  /// Einfügen mit Client-ID unter RLS; `author_id`, `created_at` und
  /// `injury_id` setzt der Server. Eine doppelte ID heißt: eine frühere
  /// Antwort ging verloren, die Notiz steht schon (Erfolg).
  @override
  Future<void> addNote(String patientId, NoteRequest request) =>
      _guard(() async {
        try {
          await _client.from('practice_notes').insert(<String, Object?>{
            'id': request.id,
            'patient_id': patientId,
            'text': request.text,
          });
        } on PostgrestException catch (e) {
          if (e.code != '23505') rethrow;
        }
      });

  @override
  Future<void> startNewInjury(NewInjuryRequest request) => _guard(() async {
    await _client.rpc('start_new_injury', params: request.toRpcParams());
  });

  // -------------------------------------------------------------------------
  // Übungen, Baukasten, Zuweisung (Migration 12, Plan F2-9, 2)
  // -------------------------------------------------------------------------

  @override
  Future<List<ExerciseRecord>> loadExercises() => _guard(() async {
    final Map<String, ExerciseRecord> out = <String, ExerciseRecord>{};
    int from = 0;
    while (true) {
      final PostgrestResponse<PostgrestList> page = await _client
          .from('exercises')
          .select(kExerciseListColumns)
          .order('name', ascending: true)
          .order('id', ascending: true)
          .range(from, from + exercisePageSize - 1)
          .count(CountOption.exact);
      final List<Json> rows = _rows(page.data);
      for (final Json r in rows) {
        final ExerciseRecord e = exerciseRecordFromRow(r);
        out[e.id] = e;
      }
      from += rows.length;
      // Weiter, bis die Gesamtzahl erreicht ist (nie still gekürzt); eine
      // leere Seite beendet die Schleife, falls inzwischen Zeilen fehlen.
      if (rows.isEmpty || from >= page.count) break;
    }
    return List<ExerciseRecord>.unmodifiable(out.values);
  });

  Future<ExerciseRecord?> _exerciseById(String id) async {
    final List<Json> rows = _rows(
      await _client
          .from('exercises')
          .select(kExerciseDetailColumns)
          .eq('id', id)
          .limit(1),
    );
    return rows.isEmpty ? null : exerciseRecordFromRow(rows.first);
  }

  @override
  Future<ExerciseRecord?> loadExercise(String id) =>
      _guard(() => _exerciseById(id));

  @override
  Future<ExerciseRecord> createExercise(ExerciseForm form, String practiceId) =>
      _guard(() async {
        try {
          final List<Json> rows = _rows(
            await _client
                .from('exercises')
                .insert(form.toInsertPayload(practiceId))
                .select(kExerciseDetailColumns),
          );
          if (rows.isEmpty) {
            // Angelegt wird ohne Antwortzeile nicht: Ergebnis unklar, die
            // Wiederholung mit derselben ID ist sicher.
            throw const BackendFailure(
              FailureKind.timeout,
              message: 'unknown_create_exercise_result',
            );
          }
          return exerciseRecordFromRow(rows.first);
        } on PostgrestException catch (e) {
          if (e.code != '23505') rethrow;
        }
        // Die ID gibt es schon: eine frühere Antwort ging verloren (gleicher
        // Inhalt = Erfolg), oder die ID gehört woanders hin.
        final ExerciseRecord? existing = await _exerciseById(form.id);
        if (existing == null || existing.practiceId != practiceId) {
          throw _notAllowed;
        }
        if (form.sameContentAs(existing)) return existing;
        throw _conflict;
      });

  @override
  Future<ExerciseRecord> updateExercise(
    ExerciseForm form,
    String expectedUpdatedAt,
  ) => _guard(() async {
    final List<Json> rows = _rows(
      await _client
          .from('exercises')
          .update(form.toUpdatePayload())
          .eq('id', form.id)
          .eq('updated_at', expectedUpdatedAt)
          .select(kExerciseDetailColumns),
    );
    if (rows.isNotEmpty) return exerciseRecordFromRow(rows.first);
    // Keine Zeile: inzwischen geändert (Konflikt), gelöscht, nicht erlaubt
    // oder die Antwort eines erfolgreichen Speicherns ging verloren.
    final ExerciseRecord? current = await _exerciseById(form.id);
    if (current == null || current.isCatalog) throw _notAllowed;
    if (form.sameContentAs(current)) return current;
    throw _conflict;
  });

  static List<List<String>> _chunks(List<String> ids, [int size = 40]) =>
      <List<String>>[
        for (int i = 0; i < ids.length; i += size)
          ids.sublist(i, i + size > ids.length ? ids.length : i + size),
      ];

  @override
  Future<List<AssignTarget>> loadAssignTargets(String exerciseId) =>
      _guard(() async {
        final List<PatientListRow> patients = <PatientListRow>[
          for (final Json r in _rows(
            await _client.from('v_patient_list').select(kPatientListColumns),
          ))
            PatientListRow.fromViewRow(r),
        ];
        final List<String> injuryIds = <String>[
          for (final PatientListRow p in patients)
            if (p.injuryId != null) p.injuryId!,
        ];
        final Map<String, Json> planByInjury = <String, Json>{};
        for (final List<String> chunk in _chunks(injuryIds)) {
          for (final Json r in _rows(
            await _client
                .from('plans')
                .select(kAssignPlanColumns)
                .inFilter('injury_id', chunk),
          )) {
            planByInjury[reqString(r, 'injury_id')] = r;
          }
        }
        final List<String> planIds = <String>[
          for (final Json p in planByInjury.values) reqString(p, 'id'),
        ];
        final Map<String, List<AssignPhase>> phasesByPlan =
            <String, List<AssignPhase>>{};
        final Set<String> plansWithExercise = <String>{};
        for (final List<String> chunk in _chunks(planIds)) {
          for (final Json r in _rows(
            await _client
                .from('phases')
                .select(kAssignPhaseColumns)
                .inFilter('plan_id', chunk)
                .order('position', ascending: true),
          )) {
            (phasesByPlan[reqString(r, 'plan_id')] ??= <AssignPhase>[]).add(
              AssignPhase(
                id: reqString(r, 'id'),
                title: reqString(r, 'title'),
                position: reqInt(r, 'position'),
              ),
            );
          }
          for (final Json r in _rows(
            await _client
                .from('plan_items')
                .select('plan_id')
                .eq('exercise_id', exerciseId)
                .inFilter('plan_id', chunk),
          )) {
            plansWithExercise.add(reqString(r, 'plan_id'));
          }
        }
        return <AssignTarget>[
          for (final PatientListRow p in patients)
            _assignTargetOf(p, planByInjury, phasesByPlan, plansWithExercise),
        ];
      });

  AssignTarget _assignTargetOf(
    PatientListRow p,
    Map<String, Json> planByInjury,
    Map<String, List<AssignPhase>> phasesByPlan,
    Set<String> plansWithExercise,
  ) {
    final Json? plan = p.injuryId == null ? null : planByInjury[p.injuryId];
    final bool open = plan != null && !optBool(plan, 'closed', false);
    final String? planId = plan == null ? null : reqString(plan, 'id');
    return AssignTarget(
      patientId: p.patientId,
      displayName: p.displayName,
      status: p.status,
      hasActivePlan: open,
      phases: open
          ? phasesByPlan[planId] ?? const <AssignPhase>[]
          : const <AssignPhase>[],
      currentPhaseId: open ? optStringOrNull(plan, 'current_phase_id') : null,
      alreadyInPlan: open && plansWithExercise.contains(planId),
      injuryLabel: p.injuryLabel,
    );
  }

  @override
  Future<void> assignExercise(AssignRequest request) => _guard(() async {
    try {
      await _client.rpc(
        'assign_exercise',
        params: <String, Object?>{
          'p_exercise_id': request.exerciseId,
          'p_assignments': request.assignments,
        },
      );
    } on PostgrestException catch (e) {
      final Object? detail = e.details;
      final List<AssignPatientError> errors = assignErrorsFromDetail(
        detail is String ? detail : null,
      );
      if (errors.isEmpty) rethrow;
      final BackendFailure f = failureFromPostgrest(e);
      throw AssignFailure(
        f.kind,
        sqlState: f.sqlState,
        httpStatus: f.httpStatus,
        message: e.message,
        patientErrors: errors,
      );
    }
  });

  @override
  Future<void> addExerciseImage(String exerciseId, ExerciseImageInfo image) =>
      _guard(() async {
        final Json values = <String, Object?>{
          'kind': image.kind.dbName,
          'position': image.position,
          'alt_text': image.altText,
        };
        try {
          await _client.from('exercise_images').insert(<String, Object?>{
            'id': image.id,
            'exercise_id': exerciseId,
            ...values,
          });
          return;
        } on PostgrestException catch (e) {
          if (e.code != '23505') rethrow;
        }
        // Die Zeile gibt es schon (Antwort verloren): gehört sie zu dieser
        // Übung, bekommt sie die gewünschten Werte, sonst nicht erlaubt.
        final List<Json> rows = _rows(
          await _client
              .from('exercise_images')
              .select('id,exercise_id')
              .eq('id', image.id)
              .limit(1),
        );
        if (rows.isEmpty ||
            reqString(rows.first, 'exercise_id') != exerciseId) {
          throw _notAllowed;
        }
        await _update('exercise_images', image.id, values);
      });

  @override
  Future<void> updateExerciseImage(ExerciseImageInfo image) => _guard(
    () => _update('exercise_images', image.id, <String, Object?>{
      'kind': image.kind.dbName,
      'position': image.position,
      'alt_text': image.altText,
    }),
  );

  @override
  Future<bool> removeExerciseImage(String imageId) => _guard(() async {
    final List<Json> rows = _rows(
      await _client
          .from('exercise_images')
          .delete()
          .eq('id', imageId)
          .select('id'),
    );
    return rows.isNotEmpty;
  });

  @override
  Future<String> replaceExerciseImage({
    required String oldId,
    required String newId,
    ImageKind? kind,
    int? position,
    String? altText,
  }) => _guard(() async {
    final Object? path = await _client.rpc(
      'replace_exercise_image',
      params: <String, Object?>{
        'p_old_id': oldId,
        'p_new_id': newId,
        // Fehlende Werte weglassen: die Funktion übernimmt dann die der alten
        // Zeile. Ein leerer Text (`''`) löscht die Beschreibung.
        'p_kind': ?kind?.dbName,
        'p_position': ?position,
        'p_alt_text': ?altText,
      },
    );
    if (path is! String || path.isEmpty) unreadable('Pfad erwartet');
    return path;
  });

  // -------------------------------------------------------------------------
  // Dateien der Bilder (Storage)
  // -------------------------------------------------------------------------

  StorageFileApi get _files => _client.storage.from(kExerciseImageBucket);

  Future<T> _guardFile<T>(Future<T> Function() op) =>
      guardBackend<T>(op, timeout: fileTimeout);

  @override
  Future<void> uploadExerciseImageFile(String path, Uint8List bytes) =>
      _guardFile(
        () => _files.uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: false,
            // Private Bilder nie ohne erneute Prüfung aus einem HTTP-Cache
            // (Plan F2-9, 5; Standard des Pakets wäre 3600).
            cacheControl: '0',
          ),
          // Keine verdeckte Wiederholung: die App wiederholt selbst mit
          // denselben IDs und behandelt `storage_exists` als Erfolg.
          retryAttempts: 0,
        ),
      );

  @override
  Future<void> removeExerciseImageFile(String path) =>
      _guardFile(() => _files.remove(<String>[path]));

  @override
  Future<Uint8List> downloadExerciseImageFile(String path) =>
      _guardFile(() => _files.download(path));

  @override
  Future<List<StoredImageFile>> listExerciseImageFiles(String folder) =>
      _guardFile(() async {
        final List<StoredImageFile> out = <StoredImageFile>[];
        const int page = 100;
        for (int offset = 0; ; offset += page) {
          final List<FileObject> list = await _files.list(
            path: folder,
            searchOptions: SearchOptions(limit: page, offset: offset),
          );
          for (final FileObject f in list) {
            out.add(
              StoredImageFile(
                name: f.name,
                createdAt: DateTime.tryParse(f.createdAt ?? ''),
              ),
            );
          }
          if (list.length < page) break;
        }
        return out;
      });
}
