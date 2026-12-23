// Bildauswahl des Baukastens (F2-9b3 legt die Naht, F2-9c1 verdrahtet sie).
// `lib/physio` kennt weder `file_selector` noch `image`: Auswahl und
// Aufbereitung kommen als [ExerciseImagePicker] über [ExerciseImageTools] in
// den Baum. Ohne Werkzeuge (b3, Tests ohne Auswahl) erscheinen „Bild
// hinzufügen“ und „Bild ersetzen“ nicht. Die Bytes der gewählten Bilder liegen
// im [ExerciseImageStaging] (ID des Entwurfs → Bytes) für die Vorschau; c1
// liest sie auch beim Hochladen.
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

/// Eine gewählte Datei: Name (für Meldungen) und Bytes.
class PickedImageFile {
  const PickedImageFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

abstract class ExerciseImagePicker {
  /// Öffnet die Dateiauswahl; leer = abgebrochen. [multiple]: mehrere Dateien.
  Future<List<PickedImageFile>> pick({required bool multiple});
}

/// Bytes der noch nicht hochgeladenen Bilder, nach Entwurfs-ID.
class ExerciseImageStaging {
  final Map<String, Uint8List> _bytes = <String, Uint8List>{};

  Uint8List? operator [](String id) => _bytes[id];
  void operator []=(String id, Uint8List value) => _bytes[id] = value;
  void remove(String id) => _bytes.remove(id);
  void clear() => _bytes.clear();
}

class ExerciseImageTools extends InheritedWidget {
  const ExerciseImageTools({
    super.key,
    required this.picker,
    required this.staging,
    required super.child,
  });

  final ExerciseImagePicker picker;
  final ExerciseImageStaging staging;

  static ExerciseImageTools? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ExerciseImageTools>();

  @override
  bool updateShouldNotify(ExerciseImageTools oldWidget) =>
      picker != oldWidget.picker || staging != oldWidget.staging;
}
