// Backend ohne Netzwerk (Plan 2.1 Regel 4): bildet die Antworten des Servers
// nach, soweit die Datenschicht sie braucht — Idempotenz über Geräte-IDs, die
// Tagesgrenzen für Check-ups (Plan 6.7 Nr. 3), Fremdschlüssel einer Session —
// und lässt sich per Feldern und `scriptedFailures` zum Scheitern bringen.
// Für Tests, Prüfumgebung und die Szenarien der Patienten-App.
//
// Eigene Termine (F2-4b3 B3-2): gesendete `appointment_upsert`/`_delete`
// landen in [FakePatientBackend.framework] und kommen mit dem nächsten
// `fetchFramework` zurück, wie am Server: Einfügen mit Autor `patient`
// (doppelte ID ignoriert), Ändern und Löschen nur eigener Zeilen (Policy
// `created_by_role = 'patient'`); eine Zeile des Physios (`physio`, `seed`)
// bleibt unverändert, ohne Fehler (das Update/Delete trifft dort keine
// Zeile). Nicht nachgebildet: Ablehnung einer fremden `patient_id` (42501).
//
// Sessions und Ergebnisse (F2-5b1): [FakePatientBackend.sessionRows] und
// [FakePatientBackend.resultRows] bilden die Zeilen nach — Einfügen mit
// doppelter ID ignoriert, danach bei einer Session nur die vier
// Ende-Spalten (Spalten-Grant, wie `SupabasePatientBackend`).
// `session_checkup_submit` folgt `submit_session_checkup` (Migration 08):
// Session muss da sein (`foreign_training_session`, 42501, die Warteschlange
// hält), Tag der Session (`local_day_mismatch`, 22023), Bewertung 1 bis 5,
// nur bekannte Schlüssel je Position, Wertelisten, `plan_item_id` je
// Check-up einmal, `skip_reason` nur bei einem
// `skipped`-Ergebnis dieser Session; gleiche ID erneut = Erfolg ohne Wirkung,
// zweiter Check-up derselben Session mit anderer ID = 23505; Aufrufer nur der
// gebundene, aktive Patient (`not_allowed`), Session nur die eigene
// (`patient_id` der Session = [FakePatientBackend.patientId]), `exercise_id`
// eine Zeichenkette oder null. Die UUID-Form der IDs prüft nur
// [FakePatientBackend.strictIds] (Standard aus: die Testdaten nutzen kurze
// IDs).
import 'dart:async';

import '../backend/patient_backend.dart';
import '../logic/account.dart';
import '../logic/backend_failure.dart';
import '../logic/clock.dart';
import '../logic/framework.dart';
import '../logic/ids.dart' show isUuid;
import '../logic/manny_look.dart';
import '../logic/outbox.dart';

class FakePatientBackend implements PatientBackend {
  FakePatientBackend({
    this.framework,
    this.patientId = 'patient-1',
    DateTime? boundAt,
    DateTime Function()? serverNow,
    this.strictIds = false,
  }) : boundAt = boundAt ?? DateTime.utc(2026, 7, 1, 8),
       _serverNow = serverNow ?? (() => DateTime.now().toUtc());

  // --- Zustand des „Servers“ ----------------------------------------------

  Framework? framework;

  /// Patient der Bindung; änderbar, um eine Neubindung an einen anderen
  /// Patienten nachzubilden (B-11).
  String patientId;
  DateTime boundAt;
  final DateTime Function() _serverNow;

  /// `false`: es gibt keine Bindung ([BindingLostException]).
  bool bound = true;
  PatientStatus status = PatientStatus.active;

  /// `true`: `submit_session_checkup` prüft die UUID-Form von `p_id`,
  /// `plan_item_id` und `exercise_id` (`invalid_payload`) wie die Datenbank.
  final bool strictIds;

  /// Manny-Look im Konto (`null` = nicht übertragen).
  MannyLook? accountLook;

  final Set<String> sessionIds = <String>{};
  final Set<String> resultIds = <String>{};

  /// Zeilen `training_sessions` bzw. `exercise_results` nach ID.
  final Map<String, Map<String, Object?>> sessionRows =
      <String, Map<String, Object?>>{};
  final Map<String, Map<String, Object?>> resultRows =
      <String, Map<String, Object?>>{};

  /// `session_checkups` nach ID (Nutzlast des ersten Aufrufs).
  final Map<String, Map<String, Object?>> sessionCheckups =
      <String, Map<String, Object?>>{};
  final Set<String> appointmentIds = <String>{};
  final Map<String, Map<String, Object?>> dailyCheckups =
      <String, Map<String, Object?>>{};
  final Set<String> checkupDays = <String>{};
  final List<String> consents = <String>[];

  // --- Aufzeichnung ---------------------------------------------------------

  /// Erfolgreich verarbeitete Einträge in Reihenfolge.
  final List<OutboxEntry> sent = <OutboxEntry>[];

  /// Alle Aufrufe in Reihenfolge (`redeem`, `fetchFramework`, `send:<kind>` …).
  final List<String> calls = <String>[];

  // --- Skripte --------------------------------------------------------------

  RedeemResult redeemResult = RedeemResult.ok;
  Object? redeemError;

  /// Hält `redeemInvitation` an, bis es abgeschlossen wird (Tests der
  /// Prüfungs-Anzeige).
  Completer<void>? redeemGate;

  /// Hält `deleteMyData` an, bis es abgeschlossen wird (Tests, bei denen
  /// zwischen Start und Ausgang der Löschung ein Frame entsteht).
  Completer<void>? deleteGate;
  Object? fetchAccountError;
  Object? fetchFrameworkError;
  Object? fetchLookError;
  Object? deleteError;
  Object? consentError;
  DeleteResult deleteResult = DeleteResult.ok;
  SessionRefresh refreshResult = SessionRefresh.refreshed;
  bool deleted = false;

  /// Fehler für die nächsten `send`-Aufrufe (einer je Aufruf, `null` = Erfolg).
  /// Wird der Vorrat leer, gelten die Serverregeln.
  final List<Object?> scriptedFailures = <Object?>[];

  /// Wird vor jedem `send` aufgerufen (z. B. um Nebenläufigkeit zu prüfen).
  Future<void> Function(OutboxEntry entry)? onSend;

  /// Wird abgewartet, bevor `fetchFramework` die schon erzeugte Antwort
  /// zurückgibt (eine verspätete Antwort, z. B. nach „Alles löschen“).
  Future<void> Function()? beforeFrameworkReturn;

  // --- Schnittstelle --------------------------------------------------------

  @override
  Future<RedeemResult> redeemInvitation(String normalizedCode) async {
    calls.add('redeem');
    await redeemGate?.future;
    if (redeemError != null) throw redeemError!;
    return redeemResult;
  }

  @override
  Future<AccountInfo> fetchAccount() async {
    calls.add('fetchAccount');
    if (fetchAccountError != null) throw fetchAccountError!;
    if (!bound || deleted) throw const BindingLostException('fake');
    return AccountInfo(patientId: patientId, boundAt: boundAt);
  }

  @override
  Future<Framework> fetchFramework() async {
    calls.add('fetchFramework');
    if (fetchFrameworkError != null) throw fetchFrameworkError!;
    if (!bound || deleted) throw const BindingLostException('fake');
    final Framework? f = framework;
    if (f == null) throw const BindingLostException('kein Framework');
    await beforeFrameworkReturn?.call();
    return f;
  }

  @override
  Future<void> acceptConsent(String kind, String version) async {
    calls.add('acceptConsent');
    if (consentError != null) throw consentError!;
    consents.add('$kind:$version');
  }

  @override
  Future<MannyLook?> fetchMannyLook() async {
    calls.add('fetchMannyLook');
    if (fetchLookError != null) throw fetchLookError!;
    return accountLook;
  }

  @override
  Future<void> send(OutboxEntry entry) async {
    calls.add('send:${entry.kind.wire}');
    await onSend?.call(entry);
    if (scriptedFailures.isNotEmpty) {
      final Object? next = scriptedFailures.removeAt(0);
      if (next != null) throw next;
    } else {
      _applyServerRules(entry);
    }
    _record(entry);
    sent.add(entry);
  }

  void _applyServerRules(OutboxEntry entry) {
    final Map<String, Object?> p = entry.payload;
    switch (entry.kind) {
      case OutboxKind.exerciseResultInsert:
        if (!sessionIds.contains(p['training_session_id'])) {
          throw const BackendFailure(
            FailureKind.rejected,
            sqlState: '23503',
            message: 'foreign key',
          );
        }
      case OutboxKind.sessionCheckupSubmit:
        _checkSessionCheckup(p);
      case OutboxKind.dailyCheckupSubmit:
        final LocalDay? day = LocalDay.tryParse('${p['local_day']}');
        if (day == null || !isQueueDayAccepted(day, boundAt, _serverNow())) {
          throw const BackendFailure(
            FailureKind.rejected,
            sqlState: '22023',
            message: 'invalid_local_day',
          );
        }
        final String id = '${p['id']}';
        if (!dailyCheckups.containsKey(id) && checkupDays.contains('$day')) {
          throw const BackendFailure(
            FailureKind.rejected,
            sqlState: 'P0001',
            message: 'already_submitted',
          );
        }
      default:
        break;
    }
  }

  static const List<String> _sessionEndColumns = <String>[
    'ended_at',
    'active_seconds',
    'ended_early',
    'streak_after',
  ];

  static const Set<String> _difficulties = <String>{
    'easy',
    'right',
    'hard',
    'pain',
  };

  /// Schlüssel einer Position (Migration 08, nur diese).
  static const Set<String> _checkupItemKeys = <String>{
    'plan_item_id',
    'exercise_id',
    'difficulty',
    'weight_increased',
    'skip_reason',
  };

  static const Set<String> _skipReasons = <String>{
    'time',
    'pain',
    'material',
    'other',
  };

  static BackendFailure _invalid(String message) =>
      BackendFailure(FailureKind.rejected, sqlState: '22023', message: message);

  void _checkSessionCheckup(Map<String, Object?> p) {
    // (1) Aufrufer: nur der gebundene, aktive Patient.
    if (!bound || deleted || status != PatientStatus.active) {
      throw const BackendFailure(
        FailureKind.rejected,
        sqlState: '42501',
        message: 'not_allowed',
      );
    }
    final String sessionId = '${p['training_session_id']}';
    final Map<String, Object?>? session = sessionRows[sessionId];
    // (3) Besitz vor Tag und Werten (kein Orakel).
    if (session == null || session['patient_id'] != patientId) {
      throw const BackendFailure(
        FailureKind.rejected,
        sqlState: '42501',
        message: 'foreign_training_session',
      );
    }
    if ('${p['local_day']}' != '${session['local_day']}') {
      throw _invalid('local_day_mismatch');
    }
    final Object? checkupId = p['id'];
    if (checkupId == null) throw _invalid('id_required');
    final Object? rating = p['rating'];
    if (rating is! int || rating < 1 || rating > 5) {
      throw _invalid('invalid_rating');
    }
    final Object? items = p['items'];
    if (items is! List) throw _invalid('invalid_payload');
    final List<String> planItemIds = <String>[];
    for (final Object? raw in items) {
      if (raw is! Map) throw _invalid('invalid_payload');
      if (raw.keys.any((Object? k) => !_checkupItemKeys.contains(k))) {
        throw _invalid('invalid_payload');
      }
      final Object? itemId = raw['plan_item_id'];
      if (itemId is! String || (strictIds && !isUuid(itemId))) {
        throw _invalid('invalid_payload');
      }
      planItemIds.add(itemId);
      final Object? exerciseId = raw['exercise_id'];
      if (exerciseId != null &&
          (exerciseId is! String || (strictIds && !isUuid(exerciseId)))) {
        throw _invalid('invalid_payload');
      }
      final Object? difficulty = raw['difficulty'];
      if (difficulty != null && !_difficulties.contains(difficulty)) {
        throw _invalid('invalid_payload');
      }
      final Object? weight = raw['weight_increased'];
      if (weight != null && weight is! bool) throw _invalid('invalid_payload');
      final Object? reason = raw['skip_reason'];
      if (reason != null) {
        if (!_skipReasons.contains(reason)) throw _invalid('invalid_payload');
        final bool skipped = resultRows.values.any(
          (Map<String, Object?> r) =>
              r['training_session_id'] == sessionId &&
              r['plan_item_id'] == itemId &&
              r['status'] == 'skipped',
        );
        if (!skipped) throw _invalid('skip_reason_not_allowed');
      }
    }
    // `plan_item_id` je Check-up höchstens einmal (nach den Einzelprüfungen).
    if (planItemIds.toSet().length != planItemIds.length) {
      throw _invalid('invalid_payload');
    }
    if (strictIds && !isUuid('${p['id']}')) throw _invalid('invalid_payload');
    final String id = '${p['id']}';
    final Map<String, Object?>? existing = sessionCheckups[id];
    if (existing != null) {
      if (existing['training_session_id'] != sessionId) {
        throw const BackendFailure(
          FailureKind.rejected,
          sqlState: 'P0001',
          message: 'idempotency_mismatch',
        );
      }
      return; // gleiche ID erneut: Erfolg ohne Wirkung
    }
    if (sessionCheckups.values.any(
      (Map<String, Object?> c) => c['training_session_id'] == sessionId,
    )) {
      throw const BackendFailure(
        FailureKind.rejected,
        sqlState: '23505',
        message: 'duplicate key',
      );
    }
  }

  void _record(OutboxEntry entry) {
    final Map<String, Object?> p = entry.payload;
    switch (entry.kind) {
      case OutboxKind.trainingSessionUpsert:
        final String id = '${p['id']}';
        sessionIds.add(id);
        final Map<String, Object?> row = sessionRows.putIfAbsent(
          id,
          () => <String, Object?>{
            for (final MapEntry<String, Object?> e in p.entries)
              if (!_sessionEndColumns.contains(e.key)) e.key: e.value,
          },
        );
        for (final String c in _sessionEndColumns) {
          if (p[c] != null) row[c] = p[c];
        }
      case OutboxKind.exerciseResultInsert:
        final String id = '${p['id']}';
        resultIds.add(id);
        resultRows.putIfAbsent(id, () => Map<String, Object?>.of(p));
      case OutboxKind.exerciseResultDelete:
        resultIds.remove('${p['id']}');
        resultRows.remove('${p['id']}');
      case OutboxKind.appointmentUpsert:
        _upsertAppointment(p);
      case OutboxKind.appointmentDelete:
        _deleteAppointment('${p['id']}');
      case OutboxKind.dailyCheckupSubmit:
        dailyCheckups['${p['id']}'] = p;
        checkupDays.add('${p['local_day']}');
      case OutboxKind.mannyLookSet:
        accountLook = MannyLook.fromJson(p['look']);
      case OutboxKind.sessionCheckupSubmit:
        final String id = '${p['id']}';
        // Ohne Kopf (Fehlerskript statt Serverregeln) nur aufzeichnen.
        sessionCheckups.putIfAbsent(id, () => Map<String, Object?>.of(p));
      case OutboxKind.questionSubmit:
        break;
    }
  }

  Appointment? _appointmentRow(String id) {
    for (final Appointment a in framework?.appointments ?? <Appointment>[]) {
      if (a.id == id) return a;
    }
    return null;
  }

  void _upsertAppointment(Map<String, Object?> p) {
    final String id = '${p['id']}';
    final Appointment? existing = _appointmentRow(id);
    // Zeile des Physios: Einfügen ignoriert, Update trifft keine Zeile.
    if (existing != null && !existing.isOwn) return;
    appointmentIds.add(id);
    final Framework? f = framework;
    final DateTime? at = DateTime.tryParse('${p['starts_at']}');
    if (f == null || at == null) return;
    final Object? treater = p['treater_id'];
    final Object? location = p['location'];
    final Appointment row = Appointment(
      id: id,
      startsAt: at.toUtc(),
      title: '${p['title']}',
      author: AppointmentAuthor.patient,
      treaterId: treater is String ? treater : null,
      location: location is String ? location : null,
    );
    final List<Appointment> rows = <Appointment>[
      for (final Appointment a in f.appointments)
        if (a.id != id) a,
      row,
    ];
    // Wie `order('starts_at')` des Servers (stabil).
    final List<Appointment> sorted = List<Appointment>.of(rows)
      ..sort(
        (Appointment a, Appointment b) => a.startsAt.compareTo(b.startsAt) != 0
            ? a.startsAt.compareTo(b.startsAt)
            : rows.indexOf(a).compareTo(rows.indexOf(b)),
      );
    framework = _withAppointments(f, sorted);
  }

  void _deleteAppointment(String id) {
    final Appointment? existing = _appointmentRow(id);
    // Zeile des Physios: Delete trifft keine Zeile.
    if (existing != null && !existing.isOwn) return;
    appointmentIds.remove(id);
    final Framework? f = framework;
    if (f == null || existing == null) return;
    framework = _withAppointments(f, <Appointment>[
      for (final Appointment a in f.appointments)
        if (a.id != id) a,
    ]);
  }

  static Framework _withAppointments(Framework f, List<Appointment> rows) =>
      Framework(
        patient: f.patient,
        injury: f.injury,
        plan: f.plan,
        exercises: f.exercises,
        treaters: f.treaters,
        appointments: rows,
        history: f.history,
      );

  @override
  Future<DeleteResult> deleteMyData() async {
    calls.add('deleteMyData');
    await deleteGate?.future;
    if (deleteError != null) throw deleteError!;
    deleted = true;
    accountLook = null;
    return deleteResult;
  }

  @override
  Future<SessionRefresh> refreshSession() async {
    calls.add('refreshSession');
    return refreshResult;
  }

  @override
  Future<void> signOut() async {
    calls.add('signOut');
  }
}

/// Untergrenze/Obergrenze für Warteschlangen-Einträge mit Tagesprüfung
/// (`submit_daily_checkup`, Plan 6.7 Nr. 3): Bindungstag − 1 ≤ `local_day` ≤
/// UTC-Datum + 1. Kein Höchstalter.
bool isQueueDayAccepted(
  LocalDay day,
  DateTime boundAtUtc,
  DateTime serverNowUtc,
) {
  final DateTime b = boundAtUtc.toUtc();
  final DateTime n = serverNowUtc.toUtc();
  final LocalDay lower = LocalDay(b.year, b.month, b.day).addDays(-1);
  final LocalDay upper = LocalDay(n.year, n.month, n.day).addDays(1);
  return !day.isBefore(lower) && !day.isAfter(upper);
}

/// Sofortige Aufrufe (Plan 6.7 Nr. 3): ±1 Tag um das UTC-Datum.
bool isImmediateDayAccepted(LocalDay day, DateTime serverNowUtc) {
  final DateTime n = serverNowUtc.toUtc();
  final LocalDay utc = LocalDay(n.year, n.month, n.day);
  return !day.isBefore(utc.addDays(-1)) && !day.isAfter(utc.addDays(1));
}
