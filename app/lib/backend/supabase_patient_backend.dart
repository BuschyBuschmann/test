// Supabase-Anbindung der Patienten-App hinter [PatientBackend] (Plan 5, 8).
// Nur hier und in den Dateien daneben wird `supabase_flutter` importiert
// (Regel C in Plan 12.3). Gegen den lokalen Mini-Stack (GoTrue, PostgREST,
// Storage; L9) geprüft, nicht gegen ein echtes Supabase-Projekt (X2-8): die
// Abbildung von Zeilen und Fehlern ist unit-getestet, die Aufrufe folgen den
// Migrationen unter `supabase/migrations/`.
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../logic/account.dart';
import '../logic/backend_failure.dart';
import '../logic/exercise_image.dart' show kExerciseImageBucket;
import '../logic/framework.dart';
import '../logic/json_support.dart';
import '../logic/manny_look.dart';
import '../logic/outbox.dart';
import 'patient_backend.dart';
import 'row_mapping.dart';
import 'supabase_errors.dart';

class SupabasePatientBackend implements PatientBackend {
  SupabasePatientBackend(
    this._client, {
    this.requestTimeout = const Duration(seconds: 20),
    this.imageTimeout = const Duration(seconds: 30),
  });

  final SupabaseClient _client;

  /// Zeitlimit je Anfrage (technischer Richtwert, Annahme).
  final Duration requestTimeout;

  /// Zeitlimit je Bild (technischer Richtwert, Annahme).
  final Duration imageTimeout;

  static const BackendFailure _noSession = BackendFailure(
    FailureKind.auth,
    message: 'no_session',
  );

  bool get _sessionGone => _client.auth.currentSession == null;

  /// Aufruf mit der Patientensitzung (alles außer dem Einlösen).
  Future<T> _guard<T>(Future<T> Function() op) =>
      _withSession<T>(() => guardBackend<T>(op, timeout: requestTimeout));

  /// Ohne Sitzung wäre jede Ablehnung falsch gedeutet (F2-10e M1): Scheitert die
  /// Erneuerung endgültig (Konto nach einer Neubindung gelöscht; vorübergehende
  /// Ablehnungen fängt `AuthRefreshGuard` ab), entfernt `gotrue` die
  /// Sitzung selbst, und das Paket schickt die nächsten Anfragen still mit dem
  /// öffentlichen Schlüssel; der Server antwortet `42501`. Das heißt nicht
  /// „Eintrag abgelehnt“, sondern „nicht angemeldet“ ([FailureKind.auth]):
  /// nichts verwerfen; [refreshSession] meldet danach `accountGone`. Eine
  /// anonyme Sitzung lässt sich nicht wiederherstellen.
  Future<T> _withSession<T>(Future<T> Function() run) async {
    if (_sessionGone) throw _noSession;
    try {
      return await run();
    } on BackendFailure catch (f) {
      if (f.kind == FailureKind.rejected && _sessionGone) throw _noSession;
      rethrow;
    }
  }

  Json _row(Object? r) => asJson(r, 'Zeile');

  List<Json> _rows(Object? r) {
    if (r is! List) unreadable('Liste erwartet');
    return <Json>[for (final Object? item in r) _row(item)];
  }

  Json _prefixed(Json payload) => <String, Object?>{
    for (final MapEntry<String, Object?> e in payload.entries)
      'p_${e.key}': e.value,
  };

  // -------------------------------------------------------------------------
  // Einlösen und Konto
  // -------------------------------------------------------------------------

  @override
  Future<RedeemResult> redeemInvitation(String normalizedCode) =>
      guardBackend<RedeemResult>(timeout: requestTimeout, () async {
        if (_sessionGone) await _client.auth.signInAnonymously();
        final Object? answer = await _client.rpc(
          'redeem_invitation',
          params: <String, Object?>{'p_code': normalizedCode},
        );
        final RedeemResult? result = RedeemResult.fromWire(
          answer is String ? answer : null,
        );
        if (result == null) {
          throw const BackendFailure(
            FailureKind.rejected,
            message: 'unknown_redeem_result',
          );
        }
        return result;
      });

  @override
  Future<AccountInfo> fetchAccount() => _guard(() async {
    final PatientInfo patient = await _fetchPatient();
    final DateTime? boundAt = patient.boundAt;
    if (boundAt == null) throw const BindingLostException('not_bound');
    return AccountInfo(patientId: patient.id, boundAt: boundAt);
  });

  Future<PatientInfo> _fetchPatient() async {
    final List<Json> rows = _rows(
      await _client.from('patients').select(kPatientColumns).limit(1),
    );
    if (rows.isEmpty) throw const BindingLostException('no_patient_row');
    final PatientInfo patient = patientFromRow(rows.first);
    if (patient.status == PatientStatus.accessDeleted ||
        patient.status == PatientStatus.invited) {
      throw BindingLostException(
        patient.status.dbName,
        patient.status == PatientStatus.accessDeleted
            ? BindingLostCause.accessEnded
            : BindingLostCause.other,
      );
    }
    return patient;
  }

  @override
  Future<void> acceptConsent(String kind, String version) => _guard(() async {
    await _client.rpc(
      'accept_consent',
      params: <String, Object?>{'p_kind': kind, 'p_version': version},
    );
  });

  @override
  Future<MannyLook?> fetchMannyLook() => _guard(() async {
    final Object? answer = await _client.rpc('get_my_manny_look');
    if (answer is! String) return null;
    for (final MannyLook look in MannyLook.values) {
      if (look.jsonName == answer) return look;
    }
    return null;
  });

  // -------------------------------------------------------------------------
  // Framework lesen (Plan 8.2): Spalten einzeln, RLS begrenzt auf den Patienten
  // -------------------------------------------------------------------------

  @override
  Future<Framework> fetchFramework() => _guard(() async {
    Framework? last;
    // Ändert der Physio den Plan während des Ladens, passen Phasen und
    // Positionen evtl. nicht zusammen: bis zu drei Versuche, bis die Version
    // vor und nach dem Lesen übereinstimmt.
    for (int attempt = 0; attempt < 3; attempt++) {
      final ({Framework framework, int? versionBefore, int? versionAfter}) r =
          await _fetchFrameworkOnce();
      last = r.framework;
      if (r.versionBefore == r.versionAfter) return last;
    }
    return last!;
  });

  Future<({Framework framework, int? versionBefore, int? versionAfter})>
  _fetchFrameworkOnce() async {
    final PatientInfo patient = await _fetchPatient();

    final List<Json> injuryRows = _rows(
      await _client
          .from('injuries')
          .select(kInjuryColumns)
          .eq('patient_id', patient.id)
          .isFilter('closed_on', null)
          .limit(1),
    );
    final Injury? injury = injuryRows.isEmpty
        ? null
        : injuryFromRow(injuryRows.first);

    Plan? plan;
    int? versionBefore;
    int? versionAfter;
    List<Exercise> exercises = const <Exercise>[];
    if (injury != null) {
      final List<Json> planRows = _rows(
        await _client
            .from('plans')
            .select(kPlanColumns)
            .eq('injury_id', injury.id)
            .limit(1),
      );
      if (planRows.isNotEmpty) {
        final Json planRow = planRows.first;
        versionBefore = reqInt(planRow, 'version');
        final String planId = reqString(planRow, 'id');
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
        plan = planFromRows(planRow, phaseRows, itemRows);
        final List<Json> after = _rows(
          await _client.from('plans').select('version').eq('id', planId),
        );
        versionAfter = after.isEmpty ? null : reqInt(after.first, 'version');

        final List<String> exerciseIds = <String>{
          for (final PlanItem i in plan.items) i.exerciseId,
        }.toList();
        if (exerciseIds.isNotEmpty) {
          exercises = <Exercise>[
            for (final Json r in _rows(
              await _client
                  .from('exercises')
                  .select(kExerciseColumns)
                  .inFilter('id', exerciseIds),
            ))
              exerciseFromRow(r),
          ];
          exercises = exercisesWithImages(
            exercises,
            await _fetchImageRows(exerciseIds),
          );
        }
      }
    }

    final List<Treater> treaters = <Treater>[
      for (final Json r in _rows(
        await _client
            .from('treaters')
            .select(kTreaterColumns)
            .order('name', ascending: true),
      ))
        treaterFromRow(r),
    ];
    final List<Appointment> appointments = <Appointment>[
      for (final Json r in _rows(
        await _client
            .from('appointments')
            .select(kAppointmentColumns)
            .order('starts_at', ascending: true),
      ))
        appointmentFromRow(r),
    ];
    final List<HistoryEntry> history = <HistoryEntry>[
      for (final Json r in _rows(
        await _client
            .from('history_entries')
            .select(kHistoryColumns)
            .order('occurred_on', ascending: false),
      ))
        historyFromRow(r),
    ];
    // Eigene Fragen an den Physio (RLS: nur die des Patienten).
    final List<PatientQuestion> questions = <PatientQuestion>[
      for (final Json r in _rows(
        await _client
            .from('patient_questions')
            .select(kQuestionColumns)
            .order('created_at', ascending: true),
      ))
        questionFromRow(r),
    ];

    return (
      framework: Framework(
        patient: patient,
        injury: injury,
        plan: plan,
        exercises: exercises,
        treaters: treaters,
        appointments: appointments,
        history: history,
        questions: questions,
      ),
      versionBefore: versionBefore,
      versionAfter: versionAfter,
    );
  }

  /// Tabelle bzw. Spalte fehlt (SQLSTATE und PostgREST-Schema-Cache) oder das
  /// Recht fehlt.
  static const Set<String> _kImagesUnavailable = <String>{
    '42P01',
    '42703',
    '42501',
    'PGRST204',
    'PGRST205',
  };

  /// Bildzeilen der Übungen des Plans (RLS: nur Übungen im aktuellen Plan).
  /// Lehnt der Server nur diese Abfrage ab (App vor Migration 12 ausgerollt:
  /// Tabelle oder Spalte fehlt), lädt der Plan ohne Bilder statt insgesamt zu
  /// scheitern. Nur diese Codes ([_kImagesUnavailable]); Anmeldung, Überlast,
  /// Netz- und Serverfehler gelten weiter als Fehler, sonst verschwänden die
  /// Bilder still.
  Future<List<({String exerciseId, ExerciseImageRef image})>> _fetchImageRows(
    List<String> exerciseIds,
  ) async {
    try {
      return <({String exerciseId, ExerciseImageRef image})>[
        for (final Json r in _rows(
          await _client
              .from('exercise_images')
              .select(kPatientExerciseImageColumns)
              .inFilter('exercise_id', exerciseIds)
              .order('position', ascending: true),
        ))
          exerciseImageRefFromRow(r),
      ];
    } on PostgrestException catch (e) {
      if (!_kImagesUnavailable.contains(e.code)) rethrow;
      return const <({String exerciseId, ExerciseImageRef image})>[];
    }
  }

  @override
  Future<Uint8List> downloadExerciseImage(String path) =>
      _withSession<Uint8List>(
        () => guardBackend<Uint8List>(
          () => _client.storage.from(kExerciseImageBucket).download(path),
          timeout: imageTimeout,
        ),
      );

  // -------------------------------------------------------------------------
  // Warteschlange (Plan 8.11)
  // -------------------------------------------------------------------------

  /// Spalten, die der Patient an `training_sessions` aktualisieren darf
  /// (Spalten-Grant, Migration 06).
  static const List<String> _sessionEndColumns = <String>[
    'ended_at',
    'active_seconds',
    'ended_early',
    'streak_after',
  ];

  /// Spalten, die der Patient an `appointments` aktualisieren darf
  /// (Migration 03).
  static const List<String> _appointmentUpdateColumns = <String>[
    'treater_id',
    'starts_at',
    'title',
    'location',
  ];

  @override
  Future<SendAnswer> send(OutboxEntry entry) => _guard(() async {
    final Json p = entry.payload;
    switch (entry.kind) {
      case OutboxKind.trainingSessionUpsert:
        // Einfügen ohne Ende-Spalten (`ON CONFLICT DO NOTHING`), danach nur die
        // erlaubten Ende-Spalten aktualisieren: ein Upsert mit allen Spalten
        // scheitert am Spalten-Grant (42501).
        await _insertIgnoringDuplicates('training_sessions', <String, Object?>{
          for (final MapEntry<String, Object?> e in p.entries)
            if (!_sessionEndColumns.contains(e.key)) e.key: e.value,
        });
        final Json end = <String, Object?>{
          for (final String c in _sessionEndColumns)
            if (p[c] != null) c: p[c],
        };
        if (end.isNotEmpty) {
          await _client
              .from('training_sessions')
              .update(end)
              .eq('id', reqString(p, 'id'));
        }
      case OutboxKind.exerciseResultInsert:
        await _insertIgnoringDuplicates('exercise_results', p);
      case OutboxKind.exerciseResultDelete:
        await _client
            .from('exercise_results')
            .delete()
            .eq('id', reqString(p, 'id'));
      case OutboxKind.sessionCheckupSubmit:
        await _client.rpc('submit_session_checkup', params: _prefixed(p));
      case OutboxKind.dailyCheckupSubmit:
        // Rückkanal (F2-6b2): `warning_raised` zur Sitzung; der Rest der
        // Antwort wird nicht gelesen.
        final Object? answer = await _client.rpc(
          'submit_daily_checkup',
          params: _prefixed(p),
        );
        return SendAnswer(warningRaised: warningRaisedFromRpc(answer));
      case OutboxKind.questionSubmit:
        await _client.rpc('ask_physio', params: _prefixed(p));
      case OutboxKind.appointmentUpsert:
        await _insertIgnoringDuplicates('appointments', p);
        await _client
            .from('appointments')
            .update(<String, Object?>{
              for (final String c in _appointmentUpdateColumns) c: p[c],
            })
            .eq('id', reqString(p, 'id'));
      case OutboxKind.appointmentDelete:
        await _client
            .from('appointments')
            .delete()
            .eq('id', reqString(p, 'id'));
      case OutboxKind.mannyLookSet:
        await _client.rpc('set_manny_look', params: _prefixed(p));
    }
    return SendAnswer.none;
  });

  Future<void> _insertIgnoringDuplicates(String table, Json row) async {
    await _client
        .from(table)
        .upsert(row, onConflict: 'id', ignoreDuplicates: true);
  }

  // -------------------------------------------------------------------------
  // Löschen, Sitzung
  // -------------------------------------------------------------------------

  @override
  Future<DeleteResult> deleteMyData() => _guard(() async {
    final Object? answer = await _client.rpc('delete_my_data');
    final DeleteResult? result = DeleteResult.fromWire(
      answer is String ? answer : null,
    );
    if (result == null) {
      // Unbekannte Antwort: nichts annehmen (Ergebnis unklar).
      throw const BackendFailure(
        FailureKind.timeout,
        message: 'unknown_delete_result',
      );
    }
    return result;
  });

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
      // Hat `gotrue` die Sitzung verworfen, ist sie nicht wiederherstellbar,
      // auch wenn es den Code nicht lesen konnte (Antwort ohne API-Version).
      return kAccountGoneAuthCodes.contains(e.code) || _sessionGone
          ? SessionRefresh.accountGone
          : SessionRefresh.unavailable;
    } on Exception {
      return SessionRefresh.unavailable;
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut(scope: SignOutScope.local);
    } on Exception {
      // Ist das Konto schon gelöscht, schlägt die Abmeldung am Server fehl;
      // lokal ist die Sitzung trotzdem verworfen.
    }
  }
}
