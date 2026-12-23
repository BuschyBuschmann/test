// Ziel „Übungen“ des Physios (Plan F2-9, 2 „F2-9b2“; Brief-Ergänzung 8, 2).
// Die Daten kommen immer vom Server (`loadExercises`: Katalog und Praxis,
// seitenweise, nie gekürzt), nie aus einem lokalen Speicher. Quelle, Suche und
// Filter stehen in `lib/logic/exercise_list.dart` und bleiben innerhalb der
// Sitzung erhalten. Mehrfaches „Aktualisieren“: nur die Antwort des zuletzt
// gestarteten Ladens gilt; nach [discard] und [dispose] kommt keine mehr an.
import 'package:flutter/foundation.dart';

import '../../logic/exercise_list.dart';
import '../../logic/physio_error_kind.dart';
import 'patient_list_controller.dart' show ListLoadState;
import 'physio_errors.dart';
import 'physio_session.dart';

class ExerciseListController extends ChangeNotifier implements SessionBound {
  ExerciseListController(this._session) {
    _session.register(this);
  }

  final PhysioSession _session;

  List<ExerciseRecord> _records = const <ExerciseRecord>[];
  ListLoadState _state = ListLoadState.initial;
  PhysioErrorKind? _error;
  ExerciseSource _source = ExerciseSource.all;
  String _query = '';
  ExerciseFilter _filter = const ExerciseFilter();
  int _request = 0;
  bool _loading = false;
  bool _disposed = false;

  ListLoadState get state => _state;

  /// Fehler des letzten Ladens (bleibt neben einer schon geladenen Liste
  /// stehen, wenn „Aktualisieren“ scheitert).
  PhysioErrorKind? get error => _error;

  /// Ein Laden läuft (auch „Aktualisieren“ mit sichtbarer Liste).
  bool get isLoading => _loading;

  bool get hasData => _state == ListLoadState.ready || _records.isNotEmpty;

  /// Alle geladenen Übungen (ungefiltert).
  List<ExerciseRecord> get records => _records;

  ExerciseSource get source => _source;
  String get query => _query;
  ExerciseFilter get filter => _filter;

  /// Die sichtbare Liste: Quelle, Suche, Filter, Sortierung, Gruppen.
  ExerciseListView get view => buildExerciseList(
    _records,
    source: _source,
    query: _query,
    filter: _filter,
  );

  /// Vorschläge „Schon verwendet“ für das Material.
  List<String> materialHints({Iterable<String> exclude = const <String>[]}) =>
      materialSuggestions(_records, exclude: exclude);

  ExerciseRecord? byId(String id) {
    for (final ExerciseRecord e in _records) {
      if (e.id == id) return e;
    }
    return null;
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  void setSource(ExerciseSource value) {
    if (value == _source) return;
    _source = value;
    _changed();
  }

  void setQuery(String value) {
    if (value == _query) return;
    _query = value;
    _changed();
  }

  void setFilter(ExerciseFilter value) {
    _filter = value;
    _changed();
  }

  /// Lädt die Liste (auch „Aktualisieren“ und „Nochmal versuchen“).
  Future<void> load() async {
    final int request = ++_request;
    _loading = true;
    if (!hasData) _state = ListLoadState.loading;
    _changed();
    try {
      final List<ExerciseRecord> rows = await _session.run(
        (b) => b.loadExercises(),
      );
      if (request != _request) return;
      _records = List<ExerciseRecord>.unmodifiable(rows);
      _state = ListLoadState.ready;
      _error = null;
    } on Object catch (e) {
      if (request != _request) return;
      _error = physioErrorOf(e);
      if (_state != ListLoadState.ready) _state = ListLoadState.error;
    } finally {
      if (request == _request) {
        _loading = false;
        _changed();
      }
    }
  }

  /// Übernimmt eine gespeicherte Übung in die geladene Liste (ohne neues Laden;
  /// die Beschreibung bleibt der Liste fremd). Ohne geladene Liste wirkungslos:
  /// sie lädt beim Öffnen ohnehin neu.
  void applySaved(ExerciseRecord saved) {
    if (_state != ListLoadState.ready) return;
    final ExerciseRecord slim = ExerciseRecord(
      id: saved.id,
      name: saved.name,
      practiceId: saved.practiceId,
      shortInstruction: saved.shortInstruction,
      isExample: saved.isExample,
      sets: saved.sets,
      reps: saved.reps,
      durationSec: saved.durationSec,
      weightKg: saved.weightKg,
      pauseSec: saved.pauseSec,
      materials: saved.materials,
      locations: saved.locations,
      images: saved.images,
      updatedAt: saved.updatedAt,
    );
    final List<ExerciseRecord> next = <ExerciseRecord>[..._records];
    final int at = next.indexWhere((ExerciseRecord e) => e.id == saved.id);
    if (at < 0) {
      next.add(slim);
    } else {
      next[at] = slim;
    }
    _records = List<ExerciseRecord>.unmodifiable(next);
    _changed();
  }

  @override
  void discard() {
    _request++;
    _records = const <ExerciseRecord>[];
    _state = ListLoadState.initial;
    _error = null;
    _source = ExerciseSource.all;
    _query = '';
    _filter = const ExerciseFilter();
    _loading = false;
    _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    _request++;
    _session.unregister(this);
    super.dispose();
  }
}
