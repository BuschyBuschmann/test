// Titelbilder der Übungen im Physio-Bereich (F2-9K1, Nutzerentscheid
// „Titelbild laden“): Kachel in der Übungsliste und im Plan-Katalog.
//
// Welches Bild eine Übung hat, steht in der geladenen Übungsliste
// (`loadExercises` liefert die Bildzeilen mit; Titelbild = `mainImage`). Fehlt
// sie noch (Plan-Editor zuerst geöffnet), lädt [lookup] sie einmal. Die Bytes
// kommen mit der Sitzung aus dem privaten Bucket und liegen nur im
// Arbeitsspeicher (LRU, Generationszähler, kein Speichern auf dem Gerät; wie
// der Bildspeicher der Patienten-App, der für den Physio-Bereich nicht
// erreichbar ist, Regel 24). Der Server liefert keine kleinen Fassungen;
// dekodiert wird nur die Kachelgröße.
//
// Angefordert wird nur, was zu sehen ist: Die Zeilen melden über
// [setVisible], wann sie im Sichtbereich stehen; [peek] liefert nur, was schon
// da ist. Sichtbare Bilder verdrängt die LRU-Grenze nie, ein Bild, das beim
// erneuten Sichtbarwerden fehlt (verdrängt, gescheitert), wird neu geholt.
//
// [lookup] ist im `build` erlaubt: es benachrichtigt nie synchron. Je Stand der
// Übungsliste wird ein Bild höchstens einmal angefordert, auch wenn es
// scheitert oder verdrängt wird; sonst lüden mehr sichtbare Zeilen als
// [kThumbnailCapacity] endlos im Kreis.
//
// Nur Übungen der eigenen Praxis; Katalog-Übungen haben keine Bilder. Abmelden
// und Kontowechsel ([discard]) leeren alles, späte Antworten zählen nicht.
import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../logic/exercise_list.dart';
import 'patient_list_controller.dart' show ListLoadState;
import 'physio_session.dart';

/// Höchstzahl gehaltener Titelbilder.
const int kThumbnailCapacity = 100;

/// Gleichzeitige Abrufe (die Liste baut viele Zeilen auf einmal).
const int kThumbnailParallel = 4;

class ExerciseThumbnails extends ChangeNotifier implements SessionBound {
  ExerciseThumbnails(this._session, {this.capacity = kThumbnailCapacity}) {
    _records = _session.exercises.records;
    _wasSignedIn = _session.isSignedIn;
    _session.exercises.addListener(_onList);
    _session.addListener(_onSession);
    _session.register(this);
  }

  final PhysioSession _session;
  final int capacity;

  /// Geladene Bilder nach Bild-ID, zuletzt benutzte zuletzt.
  final LinkedHashMap<String, MemoryImage> _images =
      LinkedHashMap<String, MemoryImage>();
  int _generation = 0;

  /// Stand der Übungsliste, zu dem [_asked] gehört.
  late List<ExerciseRecord> _records;
  final Set<String> _asked = <String>{};

  /// Bild-IDs, die gerade geladen werden.
  final Set<String> _loading = <String>{};

  /// Übungen, deren Zeile im Sichtbereich steht.
  final Set<String> _visible = <String>{};
  bool _wasSignedIn = false;
  bool _listAsked = false;
  bool _disposed = false;

  int _active = 0;
  final Queue<Completer<void>> _waiting = Queue<Completer<void>>();

  /// Titelbild der Übung [exerciseId] in voller Fassung, wenn es schon da ist;
  /// sonst `null`. Fordert nichts an (siehe [setVisible]).
  ImageProvider? peek(String exerciseId) {
    if (_disposed || !_session.isSignedIn) return null;
    final String? id = _titleIdOf(exerciseId);
    if (id == null) return null;
    final MemoryImage? ready = _images.remove(id);
    if (ready == null) return null;
    _images[id] = ready; // zuletzt benutzt
    return ready;
  }

  /// Wie [peek], fordert das Bild aber bei Bedarf an, höchstens einmal je
  /// Stand der Übungsliste, und meldet sich danach über [addListener].
  ImageProvider? lookup(String exerciseId) {
    if (_disposed || !_session.isSignedIn) return null;
    _ensureList();
    final ImageProvider? ready = peek(exerciseId);
    if (ready != null) return ready;
    final String? id = _titleIdOf(exerciseId);
    if (id != null && _asked.add(id)) _start(exerciseId, id);
    return null;
  }

  /// Die Zeile der Übung [exerciseId] steht im Sichtbereich oder nicht mehr.
  /// Sichtbar: das Titelbild wird angefordert, auch erneut, wenn es verdrängt
  /// wurde oder der Abruf scheiterte. Erlaubt im `build`-Nachlauf: meldet nie
  /// synchron.
  void setVisible(String exerciseId, bool visible) {
    if (_disposed) return;
    if (!visible) {
      _visible.remove(exerciseId);
      return;
    }
    _visible.add(exerciseId);
    _request(exerciseId);
  }

  void _request(String exerciseId) {
    if (_disposed || !_session.isSignedIn) return;
    _ensureList();
    final String? id = _titleIdOf(exerciseId);
    if (id == null || _images.containsKey(id) || _loading.contains(id)) {
      return;
    }
    _asked.add(id);
    _start(exerciseId, id);
  }

  /// Bild-ID des Titelbilds, nur für Übungen der eigenen Praxis.
  String? _titleIdOf(String exerciseId) {
    final ExerciseRecord? e = _session.exercises.byId(exerciseId);
    if (e?.titleImage == null ||
        e?.titleImagePath == null ||
        e!.practiceId != _session.profile?.practiceId) {
      return null;
    }
    return e.titleImage!.id;
  }

  void _start(String exerciseId, String id) {
    final String? path = _session.exercises.byId(exerciseId)?.titleImagePath;
    if (path == null || !_loading.add(id)) return;
    unawaited(_load(id, path));
  }

  Future<void> _load(String id, String path) async {
    final int generation = _generation;
    final Uint8List bytes;
    try {
      bytes = await _download(path, generation);
    } on Object {
      if (generation == _generation) _loading.remove(id);
      return; // Rückfall; nächster Versuch mit dem nächsten Listenstand
    }
    if (_disposed || generation != _generation) return;
    _loading.remove(id);
    if (bytes.isEmpty) return;
    _images.remove(id);
    _images[id] = MemoryImage(bytes);
    _evict();
    _changed();
  }

  /// Verdrängt die am längsten unbenutzten Bilder über der Grenze; Bilder
  /// sichtbarer Zeilen bleiben.
  void _evict() {
    if (_images.length <= capacity) return;
    final Set<String> keep = <String>{
      for (final String e in _visible)
        if (_titleIdOf(e) case final String id) id,
    };
    for (final String id in _images.keys.toList()) {
      if (_images.length <= capacity) break;
      if (!keep.contains(id)) _images.remove(id);
    }
  }

  /// Zahl der gehaltenen Bilder (Tests).
  @visibleForTesting
  int get length => _images.length;

  void _ensureList() {
    if (_listAsked || _session.exercises.state != ListLoadState.initial) return;
    _listAsked = true;
    // Nicht im `build` laden: das Laden benachrichtigt sofort.
    scheduleMicrotask(() {
      if (_disposed ||
          !_session.isSignedIn ||
          _session.exercises.isLoading ||
          _session.exercises.state != ListLoadState.initial) {
        return;
      }
      unawaited(_session.exercises.load());
    });
  }

  Future<Uint8List> _download(String path, int generation) async {
    if (_active >= kThumbnailParallel) {
      final Completer<void> turn = Completer<void>();
      _waiting.add(turn);
      await turn.future; // der Platz geht vom Vorgänger über
    } else {
      _active++;
    }
    try {
      if (_disposed || generation != _generation) {
        throw StateError('verworfen');
      }
      return await _session.run((b) => b.downloadExerciseImageFile(path));
    } finally {
      if (_waiting.isEmpty) {
        _active--;
      } else {
        _waiting.removeFirst().complete();
      }
    }
  }

  void _onList() {
    final List<ExerciseRecord> now = _session.exercises.records;
    if (identical(now, _records)) return;
    _records = now;
    _asked.clear();
    _changed();
    // Sichtbare Zeilen, deren Abruf scheiterte, bekommen einen neuen Versuch.
    for (final String e in _visible.toList()) {
      _request(e);
    }
  }

  /// Nach erneuter Anmeldung (abgelaufene Sitzung): Abrufe, die an der
  /// Sitzung scheiterten, zählen nicht; sichtbare Zeilen fordern neu an.
  void _onSession() {
    final bool now = _session.isSignedIn;
    final bool was = _wasSignedIn;
    _wasSignedIn = now;
    if (_disposed || !now || was) return;
    _asked.clear();
    _changed();
    for (final String e in _visible.toList()) {
      _request(e);
    }
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void discard() {
    _asked.clear();
    _loading.clear();
    _listAsked = false;
    _generation++;
    final bool had = _images.isNotEmpty;
    _images.clear();
    // Auch die dekodierten kleinen Fassungen (`ResizeImage`, Schlüssel hier
    // unbekannt); immer, auch wenn kein Titelbild im Speicher lag.
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
    if (had) _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    _session.exercises.removeListener(_onList);
    _session.removeListener(_onSession);
    _session.unregister(this);
    _images.clear();
    super.dispose();
  }
}
