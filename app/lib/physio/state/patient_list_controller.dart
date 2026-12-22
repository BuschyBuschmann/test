// Patientenliste des Physios (Plan F2-7, PB-A; Brief E-V3-10, 6). Die Daten
// kommen immer vom Server (Sicht `v_patient_list`), nie aus einem lokalen
// Speicher (L6-A5). Reiter, Suche und Sortierung stehen in
// `lib/logic/physio_patient_list.dart`. Mehrfaches „Aktualisieren“: nur die
// Antwort des zuletzt gestarteten Ladens gilt.
import 'package:flutter/foundation.dart';

import '../../logic/physio_error_kind.dart';
import '../../logic/physio_patient_list.dart';
import 'physio_errors.dart';
import 'physio_session.dart';

enum ListLoadState { initial, loading, ready, error }

class PatientListController extends ChangeNotifier implements SessionBound {
  PatientListController(this._session);

  final PhysioSession _session;

  List<PatientListRow> _rows = const <PatientListRow>[];
  ListLoadState _state = ListLoadState.initial;
  PhysioErrorKind? _error;
  PatientListTab _tab = PatientListTab.mine;
  String _query = '';
  int _request = 0;
  bool _loading = false;

  ListLoadState get state => _state;

  /// Fehler des letzten Ladens (bleibt neben einer schon geladenen Liste
  /// stehen, wenn „Aktualisieren“ scheitert).
  PhysioErrorKind? get error => _error;

  /// Ein Laden läuft (auch „Aktualisieren“ mit sichtbarer Liste).
  bool get isLoading => _loading;

  /// Es gibt schon geladene Zeilen (die Liste bleibt beim Aktualisieren
  /// sichtbar).
  bool get hasData => _state == ListLoadState.ready || _rows.isNotEmpty;

  PatientListTab get tab => _tab;
  String get query => _query;

  /// Alle geladenen Zeilen (ungefiltert).
  List<PatientListRow> get allRows => _rows;

  String get _me => _session.profile?.id ?? '';

  /// Sichtbare Zeilen: Reiter, Suche, Sortierung.
  List<PatientListRow> get visibleRows =>
      visiblePatientRows(_rows, tab: _tab, myPhysioId: _me, query: _query);

  /// Zeilen des Reiters ohne Suche (Untertitel „N Patienten“).
  List<PatientListRow> get tabRows =>
      visiblePatientRows(_rows, tab: _tab, myPhysioId: _me);

  int get warningCountInTab =>
      tabRows.where((PatientListRow r) => r.hasWarning).length;

  PatientListCounts get counts => countPatientRows(_rows, _me);

  /// Treffer der Suche im **anderen** Reiter (Hinweis „Im anderen Reiter gibt
  /// es N Treffer.“); 0 ohne Suche.
  int get otherTabMatchCount {
    if (_query.trim().isEmpty) return 0;
    return visiblePatientRows(
      _rows,
      tab: _tab == PatientListTab.mine
          ? PatientListTab.practice
          : PatientListTab.mine,
      myPhysioId: _me,
      query: _query,
    ).length;
  }

  void setTab(PatientListTab tab) {
    if (tab == _tab) return;
    _tab = tab;
    notifyListeners();
  }

  void setQuery(String query) {
    if (query == _query) return;
    _query = query;
    notifyListeners();
  }

  /// Lädt die Liste (auch „Aktualisieren“ und „Nochmal versuchen“).
  Future<void> load() async {
    final int request = ++_request;
    _loading = true;
    if (!hasData) _state = ListLoadState.loading;
    notifyListeners();
    try {
      final List<PatientListRow> rows = await _session.run(
        (b) => b.loadPatientList(),
      );
      if (request != _request) return;
      _rows = List<PatientListRow>.unmodifiable(rows);
      _state = ListLoadState.ready;
      _error = null;
    } on Object catch (e) {
      if (request != _request) return;
      _error = physioErrorOf(e);
      if (_state != ListLoadState.ready) _state = ListLoadState.error;
    } finally {
      if (request == _request) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void discard() {
    _request++;
    _rows = const <PatientListRow>[];
    _state = ListLoadState.initial;
    _error = null;
    _tab = PatientListTab.mine;
    _query = '';
    _loading = false;
    notifyListeners();
  }
}
