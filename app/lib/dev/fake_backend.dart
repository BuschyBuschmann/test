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
//
// Tages-Check-up und Frage (F2-6b2) folgen Migration 09:
// `daily_checkup_submit` wie `submit_daily_checkup` — Aufrufer nur der
// gebundene, aktive Patient (`not_allowed`), Werte (`id_required`,
// `invalid_value`, `invalid_limitations`), Tagesgrenze
// (`invalid_local_day`), gleiche ID erneut = Erfolg mit **gleicher** Antwort
// (anderer Patient oder Tag: `idempotency_mismatch`), zweiter Check-up
// desselben Tages mit anderer ID = `already_submitted`; die Verletzung des
// Check-ups nach `local_day` ([FakePatientBackend.injuryForDay], MINOR-G);
// danach die Warnzeichen wie `app.raise_warning_signs` (O-2: Schmerz >= 7,
// Anstieg >= 3 zum Vortag derselben Verletzung für X und X+1, Schwellung 3,
// Stimmungs-Kette ab 5 aufeinanderfolgenden Tagen mit Stimmung <= 2 je
// Verletzung, je Patient/Grund/Tag höchstens eins, reihenfolgeunabhängig).
// `warning_raised` ist nur für die **eigenen** Zeichen des gesendeten
// Check-ups wahr (`trigger_checkup_id = daily_checkup_id = id`,
// `notify_patient`): ein verspäteter Vortag, der nur das `pain_rise` des
// Folgetags auslöst, meldet `false`; die Stimmungs-Kette meldet nie.
// `question_submit` wie `ask_physio` (`invalid_text`, `text_too_long` über
// 500 Zeichen, gleiche ID erneut = Erfolg, fremde = `idempotency_mismatch`);
// die Fragen kommen mit `fetchFramework` zurück, „besprochen“ setzt ein
// Dev-Schalter ([FakePatientBackend.markQuestionDiscussed]).
import 'dart:async';
import 'dart:typed_data';

import '../backend/patient_backend.dart';
import '../logic/account.dart';
import '../logic/backend_failure.dart';
import '../logic/clock.dart';
import '../logic/daily_checkup_draft.dart' show DailyLimitation;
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

  /// `true`: die Sitzung ist weg (Konto nach Neubindung gelöscht, Erneuerung
  /// gescheitert). Wie `SupabasePatientBackend`: jeder Aufruf außer dem Einlösen
  /// meldet einen Anmeldefehler, [refreshSession] `accountGone`. „Alles löschen“
  /// endet dann nicht mit „gelöscht“, sondern mit
  /// `DeletionOutcome.deviceDetached`: `delete_my_data` lief nie ([deleted]
  /// bleibt `false`).
  bool sessionGone = false;

  void _requireSession() {
    if (sessionGone) {
      throw const BackendFailure(FailureKind.auth, message: 'no_session');
    }
  }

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

  /// `daily_checkups` nach ID: Nutzlast plus `patient_id` und `injury_id`.
  final Map<String, Map<String, Object?>> dailyCheckups =
      <String, Map<String, Object?>>{};

  /// Tage mit Tages-Check-up (aller Patienten; Tests).
  final Set<String> checkupDays = <String>{};

  /// `warning_signs` aus dem Tages-Check-up (nur der Physio liest sie).
  final List<FakeWarningSign> warningSigns = <FakeWarningSign>[];

  /// Verletzung, die an einem Tag aktiv war (MINOR-G); Standard: die
  /// Verletzung des Frameworks bzw. `injury-1`.
  String Function(LocalDay day)? injuryForDay;

  /// `patient_questions` nach ID in Eingangsreihenfolge.
  final Map<String, FakeQuestion> questions = <String, FakeQuestion>{};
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

  /// Dateien des privaten Bildspeichers nach Pfad (F2-9c2); Tests und
  /// Szenarien legen hier synthetische Bilder ab.
  final Map<String, Uint8List> imageFiles = <String, Uint8List>{};

  /// Fehler für `downloadExerciseImage` (`null` = Erfolg).
  Object? downloadError;

  /// Hält `downloadExerciseImage` an, bis es abgeschlossen wird.
  Future<void> Function(String path)? beforeDownload;

  /// Alle Abrufe in Reihenfolge (Pfade; nur Tests).
  final List<String> downloads = <String>[];

  /// Wird abgewartet, bevor `fetchFramework` die schon erzeugte Antwort
  /// zurückgibt (eine verspätete Antwort, z. B. nach „Alles löschen“).
  Future<void> Function()? beforeFrameworkReturn;

  // --- Schnittstelle --------------------------------------------------------

  @override
  Future<RedeemResult> redeemInvitation(String normalizedCode) async {
    calls.add('redeem');
    await redeemGate?.future;
    if (redeemError != null) throw redeemError!;
    sessionGone = false;
    return redeemResult;
  }

  @override
  Future<AccountInfo> fetchAccount() async {
    calls.add('fetchAccount');
    _requireSession();
    if (fetchAccountError != null) throw fetchAccountError!;
    if (!bound || deleted) throw const BindingLostException('fake');
    return AccountInfo(patientId: patientId, boundAt: boundAt);
  }

  @override
  Future<Framework> fetchFramework() async {
    calls.add('fetchFramework');
    _requireSession();
    if (fetchFrameworkError != null) throw fetchFrameworkError!;
    if (!bound || deleted) throw const BindingLostException('fake');
    final Framework? f = framework;
    if (f == null) throw const BindingLostException('kein Framework');
    await beforeFrameworkReturn?.call();
    final List<PatientQuestion> own = <PatientQuestion>[
      for (final FakeQuestion q in questions.values)
        if (q.patientId == patientId) q.toQuestion(),
    ];
    // Ohne Fragen dasselbe Objekt wie bisher.
    return own.isEmpty ? f : f.copyWith(questions: own);
  }

  /// Bildabruf wie die Storage-Policy (Migration 12): nur mit Bindung und nur
  /// für Pfade von Bildzeilen einer Übung im Plan; sonst `not_allowed`.
  @override
  Future<Uint8List> downloadExerciseImage(String path) async {
    calls.add('downloadImage');
    downloads.add(path);
    _requireSession();
    await beforeDownload?.call(path);
    if (downloadError != null) throw downloadError!;
    final Framework? f = framework;
    final bool listed =
        f != null &&
        f.exercises.any(
          (Exercise e) => e.images.any((ExerciseImageRef i) => i.path == path),
        );
    final Uint8List? bytes = imageFiles[path];
    if (!bound || deleted || !listed || bytes == null) {
      throw const BackendFailure(
        FailureKind.rejected,
        httpStatus: 404,
        message: 'storage_not_found',
      );
    }
    return bytes;
  }

  @override
  Future<void> acceptConsent(String kind, String version) async {
    calls.add('acceptConsent');
    _requireSession();
    if (consentError != null) throw consentError!;
    consents.add('$kind:$version');
  }

  @override
  Future<MannyLook?> fetchMannyLook() async {
    calls.add('fetchMannyLook');
    _requireSession();
    if (fetchLookError != null) throw fetchLookError!;
    return accountLook;
  }

  @override
  Future<SendAnswer> send(OutboxEntry entry) async {
    calls.add('send:${entry.kind.wire}');
    await onSend?.call(entry);
    _requireSession();
    if (scriptedFailures.isNotEmpty) {
      final Object? next = scriptedFailures.removeAt(0);
      if (next != null) throw next;
    } else {
      _applyServerRules(entry);
    }
    _record(entry);
    sent.add(entry);
    return _answerFor(entry);
  }

  /// `warning_raised` (nur Tages-Check-up): ein Zeichen mit
  /// `notify_patient`, `trigger_checkup_id = id` und `daily_checkup_id = id`.
  SendAnswer _answerFor(OutboxEntry entry) {
    if (entry.kind != OutboxKind.dailyCheckupSubmit) return SendAnswer.none;
    final String id = '${entry.payload['id']}';
    final Object? owner = dailyCheckups[id]?['patient_id'];
    return SendAnswer(
      warningRaised: warningSigns.any(
        (FakeWarningSign w) =>
            w.patientId == owner &&
            w.triggerCheckupId == id &&
            w.dailyCheckupId == id &&
            w.notifyPatient,
      ),
    );
  }

  /// Dev-Schalter: der Physio setzt „besprochen“ (bzw. nimmt es mit
  /// [discussed] `false` zurück, Plan 6.10).
  void markQuestionDiscussed(String id, {bool discussed = true, DateTime? at}) {
    final FakeQuestion? q = questions[id];
    if (q == null) return;
    q.status = discussed ? QuestionStatus.discussed : QuestionStatus.open;
    q.discussedAt = discussed ? (at ?? _serverNow()).toUtc() : null;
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
        _checkDailyCheckup(p);
      case OutboxKind.questionSubmit:
        _checkQuestion(p);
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

  static const BackendFailure _notAllowed = BackendFailure(
    FailureKind.rejected,
    sqlState: '42501',
    message: 'not_allowed',
  );

  static const BackendFailure _idempotencyMismatch = BackendFailure(
    FailureKind.rejected,
    sqlState: 'P0001',
    message: 'idempotency_mismatch',
  );

  static bool _intIn(Object? v, int min, int max) =>
      v is int && v >= min && v <= max;

  /// `submit_daily_checkup` (Migration 09) bis vor dem Einfügen; Reihenfolge
  /// wie dort (Aufrufer, Werte, Tag, gleiche ID, zweiter Check-up des Tages).
  void _checkDailyCheckup(Map<String, Object?> p) {
    if (!bound || deleted || status != PatientStatus.active) throw _notAllowed;
    if (p['id'] == null) throw _invalid('id_required');
    if (!_intIn(p['pain'], 0, 10) ||
        !_intIn(p['wellbeing'], 1, 5) ||
        !_intIn(p['motivation'], 1, 5) ||
        !_intIn(p['swelling'], 0, 3) ||
        !_intIn(p['mood'], 1, 5)) {
      throw _invalid('invalid_value');
    }
    final Object? limitations = p['limitations'];
    if (limitations is! String ||
        DailyLimitation.fromWire(limitations) == null) {
      throw _invalid('invalid_limitations');
    }
    final LocalDay? day = LocalDay.tryParse('${p['local_day']}');
    if (day == null || !isQueueDayAccepted(day, boundAt, _serverNow())) {
      throw _invalid('invalid_local_day');
    }
    if (strictIds && !isUuid('${p['id']}')) throw _invalid('invalid_payload');
    final String id = '${p['id']}';
    final Map<String, Object?>? existing = dailyCheckups[id];
    if (existing != null) {
      if (existing['patient_id'] != patientId ||
          existing['local_day'] != '$day') {
        throw _idempotencyMismatch;
      }
      return; // gleiche ID erneut: Erfolg mit gleicher Antwort
    }
    if (dailyCheckups.values.any(
      (Map<String, Object?> c) =>
          c['patient_id'] == patientId && c['local_day'] == '$day',
    )) {
      throw const BackendFailure(
        FailureKind.rejected,
        sqlState: 'P0001',
        message: 'already_submitted',
      );
    }
  }

  /// `ask_physio` (Migration 09) bis vor dem Einfügen.
  void _checkQuestion(Map<String, Object?> p) {
    if (!bound || deleted || status != PatientStatus.active) throw _notAllowed;
    if (p['id'] == null) throw _invalid('id_required');
    final Object? text = p['text'];
    if (text is! String || _isBlank(text)) throw _invalid('invalid_text');
    if (text.runes.length > kFakeQuestionMaxLength) {
      throw _invalid('text_too_long');
    }
    final FakeQuestion? existing = questions['${p['id']}'];
    if (existing != null && existing.patientId != patientId) {
      throw _idempotencyMismatch;
    }
  }

  /// `btrim(text, E' \t\r\n') = ''`.
  static bool _isBlank(String text) => text.runes.every(
    (int c) => c == 0x20 || c == 0x09 || c == 0x0D || c == 0x0A,
  );

  String _injuryFor(LocalDay day) =>
      injuryForDay?.call(day) ?? framework?.injury?.id ?? 'injury-1';

  /// Einfügen wie `submit_daily_checkup` (8), danach die Warnzeichen
  /// (`app.raise_warning_signs`, AFTER INSERT). Ohne Kopf (Fehlerskript statt
  /// Serverregeln) ebenso; eine vorhandene ID bleibt unverändert.
  void _insertDailyCheckup(Map<String, Object?> p) {
    final String id = '${p['id']}';
    if (dailyCheckups.containsKey(id)) return;
    final LocalDay? day = LocalDay.tryParse('${p['local_day']}');
    final Map<String, Object?> row = <String, Object?>{
      ...p,
      'patient_id': patientId,
      'injury_id': day == null ? null : _injuryFor(day),
    };
    dailyCheckups[id] = row;
    checkupDays.add('${p['local_day']}');
    if (day != null) _raiseWarningSigns(row, day);
  }

  /// `app.raise_warning_signs` (Migration 09) für den neuen Check-up [row].
  void _raiseWarningSigns(Map<String, Object?> row, LocalDay day) {
    final String id = '${row['id']}';
    final Object? patient = row['patient_id'];
    final Object? injury = row['injury_id'];
    // Check-ups desselben Patienten und derselben Verletzung nach Tag.
    final Map<LocalDay, Map<String, Object?>> byDay =
        <LocalDay, Map<String, Object?>>{};
    for (final Map<String, Object?> c in dailyCheckups.values) {
      if (c['patient_id'] != patient || c['injury_id'] != injury) continue;
      final LocalDay? d = LocalDay.tryParse('${c['local_day']}');
      if (d != null) byDay[d] = c;
    }
    void add(
      String reason,
      Map<String, Object?> target,
      LocalDay onDay, {
      required bool notify,
    }) {
      final bool exists = warningSigns.any(
        (FakeWarningSign w) =>
            w.patientId == patient &&
            w.reasonCode == reason &&
            w.localDay == onDay,
      );
      if (exists) return; // ON CONFLICT DO NOTHING
      warningSigns.add(
        FakeWarningSign(
          patientId: '$patient',
          reasonCode: reason,
          dailyCheckupId: '${target['id']}',
          localDay: onDay,
          notifyPatient: notify,
          triggerCheckupId: id,
        ),
      );
    }

    int value(Map<String, Object?> c, String key) => c[key]! as int;
    if (value(row, 'pain') >= kFakePainHigh) {
      add('pain_high', row, day, notify: true);
    }
    if (value(row, 'swelling') >= kFakeSwellingSevere) {
      add('swelling_severe', row, day, notify: true);
    }
    for (final LocalDay x in <LocalDay>[day, day.addDays(1)]) {
      final Map<String, Object?>? c = byDay[x];
      final Map<String, Object?>? prev = byDay[x.addDays(-1)];
      if (c == null || prev == null) continue;
      if (value(c, 'pain') - value(prev, 'pain') >= kFakePainRise) {
        add('pain_rise', c, x, notify: true);
      }
    }
    // Stimmungs-Kette: Länge der Kette bis zum Tag, ab dem fünften Tag je Tag
    // ein Zeichen, für den neuen Tag und die vorhandenen Folgetage.
    bool low(LocalDay d) {
      final Map<String, Object?>? c = byDay[d];
      return c != null && value(c, 'mood') <= kFakeMoodMax;
    }

    if (!low(day)) return;
    int run = 1;
    for (LocalDay d = day.addDays(-1); low(d); d = d.addDays(-1)) {
      run++;
    }
    for (LocalDay d = day; low(d); d = d.addDays(1)) {
      if (run >= kFakeMoodDays) {
        add('mood_low_streak', byDay[d]!, d, notify: false);
      }
      run++;
    }
  }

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
        _insertDailyCheckup(p);
      case OutboxKind.mannyLookSet:
        accountLook = MannyLook.fromJson(p['look']);
      case OutboxKind.sessionCheckupSubmit:
        final String id = '${p['id']}';
        // Ohne Kopf (Fehlerskript statt Serverregeln) nur aufzeichnen.
        sessionCheckups.putIfAbsent(id, () => Map<String, Object?>.of(p));
      case OutboxKind.questionSubmit:
        final String id = '${p['id']}';
        questions.putIfAbsent(
          id,
          () => FakeQuestion(
            id: id,
            patientId: patientId,
            text: '${p['text']}',
            createdAt: _serverNow().toUtc(),
          ),
        );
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
      f.copyWith(appointments: rows);

  @override
  Future<DeleteResult> deleteMyData() async {
    calls.add('deleteMyData');
    await deleteGate?.future;
    _requireSession();
    if (deleteError != null) throw deleteError!;
    deleted = true;
    accountLook = null;
    // Löschumfang Migration 09: Warnzeichen, Tages-Check-ups und Fragen des
    // Patienten.
    warningSigns.removeWhere((FakeWarningSign w) => w.patientId == patientId);
    dailyCheckups.removeWhere(
      (String _, Map<String, Object?> c) => c['patient_id'] == patientId,
    );
    questions.removeWhere(
      (String _, FakeQuestion q) => q.patientId == patientId,
    );
    return deleteResult;
  }

  @override
  Future<SessionRefresh> refreshSession() async {
    calls.add('refreshSession');
    return sessionGone ? SessionRefresh.accountGone : refreshResult;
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

/// Schwellen der Warnregeln (`warning_rules`, O-2; nur der Fake, die App
/// kennt sie nicht).
const int kFakePainHigh = 7;
const int kFakePainRise = 3;
const int kFakeSwellingSevere = 3;
const int kFakeMoodMax = 2;
const int kFakeMoodDays = 5;

/// Höchstlänge einer Frage in `ask_physio` (O-34 [Vorschlag 500]).
const int kFakeQuestionMaxLength = 500;

/// Eine Zeile `warning_signs` (Quelle `checkup`).
class FakeWarningSign {
  const FakeWarningSign({
    required this.patientId,
    required this.reasonCode,
    required this.dailyCheckupId,
    required this.localDay,
    required this.notifyPatient,
    required this.triggerCheckupId,
  });

  final String patientId;
  final String reasonCode;
  final String dailyCheckupId;
  final LocalDay localDay;
  final bool notifyPatient;
  final String triggerCheckupId;

  @override
  String toString() => '$reasonCode@$localDay';
}

/// Eine Zeile `patient_questions`.
class FakeQuestion {
  FakeQuestion({
    required this.id,
    required this.patientId,
    required this.text,
    required this.createdAt,
  });

  final String id;
  final String patientId;
  final String text;
  final DateTime createdAt;
  QuestionStatus status = QuestionStatus.open;
  DateTime? discussedAt;

  PatientQuestion toQuestion() => PatientQuestion(
    id: id,
    text: text,
    createdAt: createdAt,
    status: status,
    discussedAt: discussedAt,
  );
}
