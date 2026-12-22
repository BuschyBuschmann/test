// Akte-Pflege (Plan F2-7, P-4; Brief E-V3-10, 10): Behandler, Termine,
// Krankengeschichte. Schreiben direkt unter RLS mit Client-ID (A10): eine
// Wiederholung nach Zeitüberschreitung erzeugt keinen Doppeleintrag. Eigene
// Termine sind bearbeitbar, Termine anderer Autoren (anderer Physio, Patient,
// Beispiel) nur lesbar. Schreibende Aufrufe laufen durch ein Tor: während
// eines laufenden ist ein weiterer wirkungslos.
import 'package:flutter/foundation.dart';

import '../../backend/physio_backend.dart';
import '../../logic/clock.dart';
import '../../logic/framework.dart';
import '../../logic/ids.dart';
import '../../logic/physio_error_kind.dart';
import '../../logic/text_trim.dart';
import 'physio_errors.dart';
import 'physio_session.dart';

enum RecordLoadState { initial, loading, ready, error }

/// Pflichtfelder wie in der Datenbank (L6-A12, Brief 10.5).
enum RecordIssue {
  roleRequired,
  nameRequired,
  titleRequired,
  dateRequired,
  kindRequired,
}

/// Ergebnis eines Schreibversuchs.
class RecordWrite {
  const RecordWrite._({
    this.issues = const <RecordIssue>[],
    this.error,
    this.busy = false,
  });

  static const RecordWrite ok = RecordWrite._();
  static const RecordWrite ignored = RecordWrite._(busy: true);

  factory RecordWrite.invalid(List<RecordIssue> issues) =>
      RecordWrite._(issues: issues);

  factory RecordWrite.failed(PhysioErrorKind error) =>
      RecordWrite._(error: error);

  /// Eingabefehler (kein Aufruf).
  final List<RecordIssue> issues;

  /// Fehler des Servers bzw. Netzes (Eingaben bleiben).
  final PhysioErrorKind? error;

  /// Ein anderer Schreibvorgang lief (wirkungslos).
  final bool busy;

  bool get isOk => issues.isEmpty && error == null && !busy;
}

/// Eingaben eines Behandlers wie getippt.
class TreaterFields {
  const TreaterFields({
    this.id,
    this.role = '',
    this.name = '',
    this.phone = '',
    this.email = '',
    this.address = '',
    this.note = '',
  });

  /// `null` = neu.
  final String? id;
  final String role;
  final String name;
  final String phone;
  final String email;
  final String address;
  final String note;
}

class AppointmentFields {
  const AppointmentFields({
    this.id,
    this.title = '',
    this.startsAt,
    this.treaterId,
    this.location = '',
  });

  final String? id;
  final String title;

  /// Datum und Uhrzeit in Ortszeit des Geräts; `null` = fehlt.
  final DateTime? startsAt;
  final String? treaterId;
  final String location;
}

class HistoryFields {
  const HistoryFields({
    this.id,
    this.kind = '',
    this.title = '',
    this.occurredOn,
    this.note = '',
  });

  final String? id;
  final String kind;
  final String title;
  final LocalDay? occurredOn;
  final String note;
}

/// Prüft und normalisiert (Unicode-Trim; leer = `null`).
(TreaterInput?, List<RecordIssue>) treaterInputOf(
  TreaterFields f, {
  required String Function() newId,
}) {
  final String? role = trimmedOrNull(f.role);
  final String? name = trimmedOrNull(f.name);
  final List<RecordIssue> issues = <RecordIssue>[
    if (role == null) RecordIssue.roleRequired,
    if (name == null) RecordIssue.nameRequired,
  ];
  if (issues.isNotEmpty) return (null, issues);
  return (
    TreaterInput(
      id: f.id ?? newId(),
      role: role!,
      name: name!,
      phone: trimmedOrNull(f.phone),
      email: trimmedOrNull(f.email),
      address: trimmedOrNull(f.address),
      note: trimmedOrNull(f.note),
    ),
    const <RecordIssue>[],
  );
}

(AppointmentInput?, List<RecordIssue>) appointmentInputOf(
  AppointmentFields f, {
  required String Function() newId,
}) {
  final String? title = trimmedOrNull(f.title);
  final DateTime? at = f.startsAt;
  final List<RecordIssue> issues = <RecordIssue>[
    if (title == null) RecordIssue.titleRequired,
    if (at == null) RecordIssue.dateRequired,
  ];
  if (issues.isNotEmpty) return (null, issues);
  return (
    AppointmentInput(
      id: f.id ?? newId(),
      title: title!,
      startsAt: at!.toUtc(),
      treaterId: f.treaterId,
      location: trimmedOrNull(f.location),
    ),
    const <RecordIssue>[],
  );
}

(HistoryInput?, List<RecordIssue>) historyInputOf(
  HistoryFields f, {
  required String Function() newId,
}) {
  final String? kind = trimmedOrNull(f.kind);
  final String? title = trimmedOrNull(f.title);
  final List<RecordIssue> issues = <RecordIssue>[
    if (kind == null) RecordIssue.kindRequired,
    if (title == null) RecordIssue.titleRequired,
  ];
  if (issues.isNotEmpty) return (null, issues);
  return (
    HistoryInput(
      id: f.id ?? newId(),
      kind: kind!,
      title: title!,
      occurredOn: f.occurredOn,
      note: trimmedOrNull(f.note),
    ),
    const <RecordIssue>[],
  );
}

class RecordController extends ChangeNotifier implements SessionBound {
  RecordController(this._session, this.patientId, {String Function()? newId})
    : _newId = newId ?? newUuid {
    _session.register(this);
  }

  final PhysioSession _session;
  final String patientId;
  final String Function() _newId;

  RecordLoadState _state = RecordLoadState.initial;
  PhysioErrorKind? _error;
  PhysioRecord _record = const PhysioRecord();
  int _loadRequest = 0;
  bool _writing = false;
  int _writeGeneration = 0;
  bool _disposed = false;

  /// IDs neuer Einträge, deren Anlegen scheiterte: die Wiederholung derselben
  /// Eingabe trägt dieselbe ID (kein Doppeleintrag).
  final Map<String, String> _pendingIds = <String, String>{};

  RecordLoadState get state => _state;
  PhysioErrorKind? get error => _error;
  PhysioRecord get record => _record;
  bool get isWriting => _writing;

  /// Darf der angemeldete Physio diesen Termin ändern oder löschen?
  bool canEditAppointment(PhysioAppointment a) {
    final String? me = _session.profile?.id;
    return me != null && a.isEditableBy(me);
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    final int request = ++_loadRequest;
    if (_state != RecordLoadState.ready) _state = RecordLoadState.loading;
    _changed();
    try {
      final PhysioRecord r = await _session.run((b) => b.loadRecord(patientId));
      if (request != _loadRequest) return;
      _record = _sorted(r);
      _state = RecordLoadState.ready;
      _error = null;
    } on Object catch (e) {
      if (request != _loadRequest) return;
      _error = physioErrorOf(e);
      if (_state != RecordLoadState.ready) _state = RecordLoadState.error;
    }
    _changed();
  }

  static PhysioRecord _sorted(PhysioRecord r) {
    final List<Treater> treaters = List<Treater>.of(r.treaters)
      ..sort((Treater a, Treater b) => a.name.compareTo(b.name));
    final List<PhysioAppointment> appointments =
        List<PhysioAppointment>.of(r.appointments)..sort(
          (PhysioAppointment a, PhysioAppointment b) =>
              a.startsAt.compareTo(b.startsAt),
        );
    // Absteigend nach Datum, ohne Datum zuletzt (Brief 10.4).
    final List<HistoryEntry> history = List<HistoryEntry>.of(r.history)
      ..sort((HistoryEntry a, HistoryEntry b) {
        final LocalDay? x = a.occurredOn;
        final LocalDay? y = b.occurredOn;
        if (x == null && y == null) return 0;
        if (x == null) return 1;
        if (y == null) return -1;
        return y.compareTo(x);
      });
    return PhysioRecord(
      treaters: List<Treater>.unmodifiable(treaters),
      appointments: List<PhysioAppointment>.unmodifiable(appointments),
      history: List<HistoryEntry>.unmodifiable(history),
    );
  }

  /// ID für einen neuen Eintrag: gleiche Eingabe nach einem Fehlschlag =
  /// gleiche ID.
  String Function() _idFor(String key) =>
      () => _pendingIds[key] ??= _newId();

  Future<RecordWrite> _write(
    Future<void> Function() call,
    void Function() onSuccess, {
    String? pendingKey,
  }) async {
    if (_writing) return RecordWrite.ignored;
    final int gen = _writeGeneration;
    _writing = true;
    _changed();
    try {
      await call();
      if (gen != _writeGeneration) return RecordWrite.ignored;
      if (pendingKey != null) _pendingIds.remove(pendingKey);
      onSuccess();
      return RecordWrite.ok;
    } on Object catch (e) {
      if (gen != _writeGeneration) return RecordWrite.ignored;
      return RecordWrite.failed(physioErrorOf(e));
    } finally {
      if (gen == _writeGeneration) {
        _writing = false;
        _changed();
      }
    }
  }

  // -------------------------------------------------------------------------
  // Behandler
  // -------------------------------------------------------------------------

  Future<RecordWrite> saveTreater(TreaterFields fields) async {
    if (_writing) return RecordWrite.ignored;
    final String key = 'treater:${fields.id ?? 'new'}';
    final (TreaterInput? input, List<RecordIssue> issues) = treaterInputOf(
      fields,
      newId: _idFor(key),
    );
    if (input == null) return RecordWrite.invalid(issues);
    return _write(
      () => _session.run((b) => b.saveTreater(patientId, input)),
      () => _replace(
        treaters: <Treater>[
          for (final Treater t in _record.treaters)
            if (t.id != input.id) t,
          input.toTreater(),
        ],
      ),
      pendingKey: key,
    );
  }

  Future<RecordWrite> deleteTreater(String id) => _write(
    () => _session.run((b) => b.deleteTreater(id)),
    () => _replace(
      treaters: <Treater>[
        for (final Treater t in _record.treaters)
          if (t.id != id) t,
      ],
      // Termine bleiben, ohne Behandler (ON DELETE SET NULL).
      appointments: <PhysioAppointment>[
        for (final PhysioAppointment a in _record.appointments)
          a.treaterId == id ? a.withoutTreater() : a,
      ],
    ),
  );

  // -------------------------------------------------------------------------
  // Termine
  // -------------------------------------------------------------------------

  Future<RecordWrite> saveAppointment(AppointmentFields fields) async {
    if (_writing) return RecordWrite.ignored;
    final String? me = _session.profile?.id;
    final String? id = fields.id;
    if (id != null) {
      final PhysioAppointment? existing = _appointment(id);
      if (existing == null || !canEditAppointment(existing)) {
        return RecordWrite.failed(PhysioErrorKind.notAllowed);
      }
    }
    final String key = 'appointment:${id ?? 'new'}';
    final (AppointmentInput? input, List<RecordIssue> issues) =
        appointmentInputOf(fields, newId: _idFor(key));
    if (input == null) return RecordWrite.invalid(issues);
    return _write(
      () => _session.run((b) => b.saveAppointment(patientId, input)),
      () => _replace(
        appointments: <PhysioAppointment>[
          for (final PhysioAppointment a in _record.appointments)
            if (a.id != input.id) a,
          PhysioAppointment(
            id: input.id,
            startsAt: input.startsAt,
            title: input.title,
            author: AppointmentAuthor.physio,
            createdBy: me,
            treaterId: input.treaterId,
            location: input.location,
          ),
        ],
      ),
      pendingKey: key,
    );
  }

  Future<RecordWrite> deleteAppointment(String id) async {
    final PhysioAppointment? existing = _appointment(id);
    if (existing == null || !canEditAppointment(existing)) {
      return RecordWrite.failed(PhysioErrorKind.notAllowed);
    }
    return _write(
      () => _session.run((b) => b.deleteAppointment(id)),
      () => _replace(
        appointments: <PhysioAppointment>[
          for (final PhysioAppointment a in _record.appointments)
            if (a.id != id) a,
        ],
      ),
    );
  }

  PhysioAppointment? _appointment(String id) {
    for (final PhysioAppointment a in _record.appointments) {
      if (a.id == id) return a;
    }
    return null;
  }

  // -------------------------------------------------------------------------
  // Krankengeschichte
  // -------------------------------------------------------------------------

  Future<RecordWrite> saveHistoryEntry(HistoryFields fields) async {
    if (_writing) return RecordWrite.ignored;
    final String key = 'history:${fields.id ?? 'new'}';
    final (HistoryInput? input, List<RecordIssue> issues) = historyInputOf(
      fields,
      newId: _idFor(key),
    );
    if (input == null) return RecordWrite.invalid(issues);
    return _write(
      () => _session.run((b) => b.saveHistoryEntry(patientId, input)),
      () => _replace(
        history: <HistoryEntry>[
          for (final HistoryEntry h in _record.history)
            if (h.id != input.id) h,
          input.toEntry(),
        ],
      ),
      pendingKey: key,
    );
  }

  Future<RecordWrite> deleteHistoryEntry(String id) => _write(
    () => _session.run((b) => b.deleteHistoryEntry(id)),
    () => _replace(
      history: <HistoryEntry>[
        for (final HistoryEntry h in _record.history)
          if (h.id != id) h,
      ],
    ),
  );

  /// Ein neuer Eintrag wurde verworfen (Panel ohne Speichern geschlossen):
  /// der nächste neue Eintrag bekommt eine neue ID.
  void forgetPendingNew() {
    _pendingIds.removeWhere((String k, _) => k.endsWith(':new'));
  }

  void _replace({
    List<Treater>? treaters,
    List<PhysioAppointment>? appointments,
    List<HistoryEntry>? history,
  }) {
    _record = _sorted(
      PhysioRecord(
        treaters: treaters ?? _record.treaters,
        appointments: appointments ?? _record.appointments,
        history: history ?? _record.history,
      ),
    );
  }

  @override
  void discard() {
    _loadRequest++;
    _writeGeneration++;
    _writing = false;
    _pendingIds.clear();
    _state = RecordLoadState.initial;
    _error = null;
    _record = const PhysioRecord();
    _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    discard();
    _session.unregister(this);
    super.dispose();
  }
}
