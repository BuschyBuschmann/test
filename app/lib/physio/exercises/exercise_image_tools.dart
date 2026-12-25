// Bildauswahl des Baukastens (F2-9b3 legt die Naht, F2-9c1 verdrahtet sie).
// Die Dateiauswahl kommt als [ExerciseImagePicker] über [ExerciseImagePickerScope]
// von oben (Produkt: `FileSelectorImagePicker`, Tests: eine Attrappe); die
// Seite reicht sie samt [ExerciseImageStaging] als [ExerciseImageTools] an den
// Bilder-Abschnitt. Ohne Auswahl (Tests ohne Picker) erscheinen „Bild
// hinzufügen“ und „Bild ersetzen“ nicht. Die Bytes der gewählten Bilder liegen
// im [ExerciseImageStaging] (ID des Entwurfs → Bytes) für die Vorschau; sie
// gehen beim Speichern durch die Aufbereitung (`state/exercise_image_files.dart`).
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../state/exercise_image_files.dart';

/// Eine gewählte Datei: Name (für Meldungen) und Bytes. Über der Eingangsgrenze
/// liest die Auswahl die Datei nicht ([oversize]): die Bytes bleiben leer. Lässt
/// sich die Datei nicht lesen (Berechtigung, Datei verschwunden), steht
/// [unreadable]; die übrigen Dateien der Auswahl bleiben gültig.
class PickedImageFile {
  const PickedImageFile({
    required this.name,
    required this.bytes,
    this.oversize = false,
    this.unreadable = false,
  });

  final String name;
  final Uint8List bytes;
  final bool oversize;
  final bool unreadable;
}

abstract class ExerciseImagePicker {
  /// Öffnet die Dateiauswahl; leer = abgebrochen. [multiple]: mehrere Dateien.
  Future<List<PickedImageFile>> pick({required bool multiple});
}

/// Stellt die Dateiauswahl des Systems bereit (über der `MaterialApp`).
class ExerciseImagePickerScope extends InheritedWidget {
  const ExerciseImagePickerScope({
    super.key,
    required this.picker,
    required super.child,
  });

  final ExerciseImagePicker? picker;

  static ExerciseImagePicker? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<ExerciseImagePickerScope>()
      ?.picker;

  @override
  bool updateShouldNotify(ExerciseImagePickerScope oldWidget) =>
      picker != oldWidget.picker;
}

class ExerciseImageTools extends InheritedWidget {
  const ExerciseImageTools({
    super.key,
    required this.picker,
    required this.staging,
    required super.child,
  });

  /// `null`: keine Dateiauswahl (nur Vorschau, Reihenfolge, Entfernen).
  final ExerciseImagePicker? picker;
  final ExerciseImageStaging staging;

  static ExerciseImageTools? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ExerciseImageTools>();

  @override
  bool updateShouldNotify(ExerciseImageTools oldWidget) =>
      picker != oldWidget.picker || staging != oldWidget.staging;
}
