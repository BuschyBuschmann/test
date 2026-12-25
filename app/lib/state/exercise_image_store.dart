// Bilder der Übungen beim Patienten (Plan F2-9, 5; Brief E-V3-12, 7): ein
// Zwischenspeicher **nur im Arbeitsspeicher**, nach Bild-ID, begrenzt auf
// [capacity] Bilder (die zuletzt benutzten bleiben). Die Bytes kommen mit der
// Sitzung über `PatientBackend.downloadExerciseImage` (privater Bucket, keine
// URL); es gibt kein Speichern auf dem Gerät (O-35): nach einem Neustart ohne
// Verbindung erscheint der Rückfall.
//
// Zustände je Bild: [ExerciseImagePhase.loading] (Rückfall, kein Ring in der
// Kachel), [ready], [offline] (keine Verbindung oder Zeitüberschreitung),
// [failed] (alles andere, auch eine kaputte Datei). Ein Fehlschlag wird nicht
// automatisch wiederholt: der nächste Versuch beginnt beim nächsten Öffnen der
// Ansicht ([request]) oder mit „Nochmal versuchen“ ([retry]).
//
// Der Speicher ist ein [DataEraser]: „Alles löschen“, Abmelden und gelöste
// Bindung leeren ihn; eine Antwort, die danach eintrifft, wird verworfen.
// Meldungen und `toString` nennen weder Pfade noch Bytes.
import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../data/data_eraser.dart';
import '../logic/backend_failure.dart';
import '../logic/framework.dart';

enum ExerciseImagePhase { idle, loading, ready, offline, failed }

/// Standardgröße des Speichers (Plan F2-9, 5: Vorschlag 24 Bilder).
const int kExerciseImageCacheCapacity = 24;

class _Entry {
  ExerciseImagePhase phase = ExerciseImagePhase.loading;
  ImageProvider? provider;
}

class ExerciseImageStore extends ChangeNotifier implements DataEraser {
  ExerciseImageStore({
    required this.download,
    this.capacity = kExerciseImageCacheCapacity,
  });

  /// Abruf der Bytes (`PatientBackend.downloadExerciseImage`).
  final Future<Uint8List> Function(String path) download;
  final int capacity;

  /// Zuletzt benutzte zuletzt (LRU).
  final LinkedHashMap<String, _Entry> _entries =
      LinkedHashMap<String, _Entry>();

  /// Wird bei jedem Leeren erhöht; spätere Antworten früherer Abrufe zählen
  /// nicht.
  int _generation = 0;
  bool _disposed = false;

  /// Seit dem letzten Leeren wurde ein Bild herausgegeben: dekodierte
  /// Fassungen können im `ImageCache` liegen.
  bool _handedOut = false;

  /// Zustand des Bildes [id]; `idle`, solange nie angefordert.
  ExerciseImagePhase phaseOf(String id) =>
      _entries[id]?.phase ?? ExerciseImagePhase.idle;

  /// Das Bild als Provider (Bytes im Arbeitsspeicher); `null`, solange es
  /// nicht geladen ist. Die Anzeigegröße setzt die Oberfläche
  /// (`ResizeImage`), damit nur die kleine Fassung dekodiert wird.
  ImageProvider? providerOf(String id) => _entries[id]?.provider;

  /// Anzahl der gehaltenen Einträge (Tests).
  @visibleForTesting
  int get length => _entries.length;

  /// Fordert [image] an: lädt, wenn es nicht schon da ist oder lädt. Ein
  /// früher gescheitertes Bild wird erneut versucht (nächstes Öffnen).
  void request(ExerciseImageRef image) {
    final _Entry? existing = _entries[image.id];
    if (existing != null &&
        (existing.phase == ExerciseImagePhase.ready ||
            existing.phase == ExerciseImagePhase.loading)) {
      // Als zuletzt benutzt markieren.
      _entries.remove(image.id);
      _entries[image.id] = existing;
      return;
    }
    // Kein Benachrichtigen beim Start: [request] läuft aus `initState`; ein
    // Bild ohne Eintrag zeigt die Oberfläche ohnehin wie ein ladendes.
    unawaited(_load(image, notifyStart: false));
  }

  /// „Nochmal versuchen“.
  void retry(ExerciseImageRef image) {
    final _Entry? existing = _entries[image.id];
    if (existing?.phase == ExerciseImagePhase.loading) return;
    unawaited(_load(image, notifyStart: true));
  }

  /// Lädt die Titelbilder im Hintergrund vor (Session, Plan F2-9, 5); wartet
  /// nie, wirft nie.
  void prefetch(Iterable<ExerciseImageRef> images) {
    for (final ExerciseImageRef i in images) {
      request(i);
    }
  }

  Future<void> _load(
    ExerciseImageRef image, {
    required bool notifyStart,
  }) async {
    final int generation = _generation;
    _entries.remove(image.id);
    final _Entry entry = _Entry();
    _entries[image.id] = entry;
    _trim(keep: image.id);
    if (notifyStart) _changed();
    ExerciseImagePhase result;
    Uint8List? bytes;
    try {
      bytes = await download(image.path);
      result = bytes.isEmpty
          ? ExerciseImagePhase.failed
          : ExerciseImagePhase.ready;
    } on BackendFailure catch (f) {
      result =
          f.kind == FailureKind.unreachable || f.kind == FailureKind.timeout
          ? ExerciseImagePhase.offline
          : ExerciseImagePhase.failed;
    } on Object {
      result = ExerciseImagePhase.failed;
    }
    // Geleert oder verdrängt, während die Antwort unterwegs war: verwerfen.
    if (generation != _generation || !identical(_entries[image.id], entry)) {
      return;
    }
    entry.phase = result;
    if (result == ExerciseImagePhase.ready) {
      entry.provider = MemoryImage(bytes!);
      _handedOut = true;
    }
    _changed();
  }

  void _trim({required String keep}) {
    while (_entries.length > capacity) {
      final String oldest = _entries.keys.first;
      if (oldest == keep) break;
      _entries.remove(oldest);
    }
  }

  /// Leert den Speicher (Bindungswechsel, Abmelden).
  void clear() {
    _generation++;
    final bool hadEntries = _entries.isNotEmpty;
    _entries.clear();
    if (_handedOut) {
      _handedOut = false;
      // Die Oberfläche dekodiert verkleinerte Fassungen (`ResizeImage`), deren
      // Schlüssel hier unbekannt sind; `evict` auf das Original träfe sie
      // nicht. Deshalb der ganze Cache (andere Bilder dekodieren neu).
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
    }
    if (hadEntries) _changed();
  }

  @override
  Future<void> eraseAll() async => clear();

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  String toString() => 'ExerciseImageStore(${_entries.length})';
}

/// Stellt den Speicher bereit (nur im Backend-Modus; im Demo-Modus gibt es
/// ihn nicht und keine Übung hat Bilder).
class ExerciseImageScope extends InheritedNotifier<ExerciseImageStore> {
  const ExerciseImageScope({
    super.key,
    required ExerciseImageStore? store,
    required super.child,
  }) : super(notifier: store);

  /// Mit Abhängigkeit (Bau bei jeder Änderung).
  static ExerciseImageStore? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<ExerciseImageScope>()
      ?.notifier;

  /// Ohne Abhängigkeit.
  static ExerciseImageStore? read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ExerciseImageScope>()?.notifier;
}
