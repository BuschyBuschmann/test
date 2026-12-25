// Bytes der Bilder im Baukasten (Plan F2-9, 4.2; Brief-Ergänzung 8, 4.3):
// [ExerciseImageStaging] hält die gewählten Dateien (Entwurfs-ID → Bytes) für
// die Vorschau; [StagedImageFiles] bereitet sie beim Speichern auf (prüfen,
// verkleinern, als JPEG neu kodieren, `lib/logic/exercise_image_prepare.dart`)
// und gibt für dieselbe ID bei jeder Wiederholung dieselben Bytes zurück. Das
// Hochladen selbst macht der Controller über das Backend.
import 'package:flutter/foundation.dart';

import '../../logic/backend_failure.dart';
import '../../logic/exercise_image.dart';
import '../../logic/exercise_image_prepare.dart';
import 'exercise_edit_controller.dart' show ExerciseImageFiles;

/// Bytes der gewählten, noch nicht gespeicherten Bilder, nach Entwurfs-ID.
/// Nach dem Hochladen steht hier das aufbereitete (kleine) Bild.
class ExerciseImageStaging {
  final Map<String, Uint8List> _bytes = <String, Uint8List>{};

  Uint8List? operator [](String id) => _bytes[id];
  void operator []=(String id, Uint8List value) => _bytes[id] = value;
  void remove(String id) => _bytes.remove(id);
  void clear() => _bytes.clear();
  bool containsKey(String id) => _bytes.containsKey(id);
}

/// Aufbereitung in einem Isolate (VM) bzw. auf dem Hauptfaden (Web).
Future<PreparedImage> prepareInBackground(Uint8List input) =>
    compute(prepareImageForUpload, input);

class StagedImageFiles implements ExerciseImageFiles {
  StagedImageFiles({
    required this.staging,
    Future<PreparedImage> Function(Uint8List input)? prepare,
  }) : _prepare = prepare ?? defaultPrepare;

  /// Aufbereitung, wenn keine übergeben wird; Widget-Tests setzen hier eine
  /// Fassung ohne Isolate (unter `FakeAsync` käme deren Antwort nicht an).
  @visibleForTesting
  static Future<PreparedImage> Function(Uint8List input) defaultPrepare =
      prepareInBackground;

  final ExerciseImageStaging staging;
  final Future<PreparedImage> Function(Uint8List input) _prepare;

  /// Aufbereitete Bytes bis zum erfolgreichen Eintragen (Wiederholungen laden
  /// dieselben Bytes hoch).
  final Map<String, Uint8List> _prepared = <String, Uint8List>{};

  @override
  Future<Uint8List> prepared(ImageDraft draft) async {
    final Uint8List? done = _prepared[draft.id];
    if (done != null) return done;
    final Uint8List? raw = staging[draft.id];
    if (raw == null) {
      throw const BackendFailure(
        FailureKind.rejected,
        message: 'image_not_available',
      );
    }
    // Erst zeichnen lassen („Wird hochgeladen“), dann rechnen.
    await Future<void>.delayed(Duration.zero);
    try {
      final PreparedImage p = await _prepare(raw);
      _prepared[draft.id] = p.bytes;
      return p.bytes;
    } on ImagePrepareException catch (e) {
      throw _failureOf(e.problem);
    }
  }

  static BackendFailure _failureOf(ImageProblem problem) => switch (problem) {
    ImageProblem.tooLarge || ImageProblem.tooManyPixels => const BackendFailure(
      FailureKind.rejected,
      httpStatus: 413,
      message: 'storage_too_large',
    ),
    ImageProblem.unsupportedFormat || ImageProblem.heic => const BackendFailure(
      FailureKind.rejected,
      httpStatus: 415,
      message: 'storage_type',
    ),
    ImageProblem.empty || ImageProblem.unreadable => const BackendFailure(
      FailureKind.rejected,
      message: 'image_unreadable',
    ),
  };

  @override
  void rekey(String oldId, String newId) {
    final Uint8List? raw = staging[oldId];
    if (raw != null) staging[newId] = raw;
    staging.remove(oldId);
    final Uint8List? done = _prepared.remove(oldId);
    if (done != null) _prepared[newId] = done;
  }

  @override
  void uploaded(String id) {
    final Uint8List? done = _prepared.remove(id);
    // Vorschau aus dem kleinen Ergebnis, die große Quelle wird frei.
    if (done != null) staging[id] = done;
  }
}
