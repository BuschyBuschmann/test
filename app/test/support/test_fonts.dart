import 'dart:io';

import 'package:flutter/services.dart';

/// Familien wie in `pubspec.yaml` (Brief v3 3.2).
const String kBarlowFamily = 'Barlow';
const String kBarlowCondensedFamily = 'BarlowCondensed';

/// Dateien je Familie (statische TTF, Gewichte 400 bis 600). Beim Laden in der
/// Test-Engine liest die Engine das Gewicht aus der Schriftdatei selbst; alle
/// Dateien einer Familie gehören in denselben `FontLoader`.
const Map<String, List<String>> kTestFontFiles = <String, List<String>>{
  kBarlowFamily: <String>[
    'assets/fonts/Barlow-Regular.ttf',
    'assets/fonts/Barlow-Medium.ttf',
    'assets/fonts/Barlow-SemiBold.ttf',
  ],
  kBarlowCondensedFamily: <String>[
    'assets/fonts/BarlowCondensed-Medium.ttf',
    'assets/fonts/BarlowCondensed-SemiBold.ttf',
  ],
};

bool _loaded = false;

Future<ByteData> _bytes(String path) async {
  final Uint8List data = await File(path).readAsBytes();
  return ByteData.sublistView(data);
}

/// Lädt die gebündelten Fonts und die Material-Icons für Widget- und
/// Golden-Tests (die Test-Engine lädt sonst nur die Ahem-Ersatzschrift).
/// Erwartet das Paketverzeichnis als Arbeitsverzeichnis (so startet
/// `flutter test`). Mehrfachaufruf ist wirkungslos.
Future<void> loadTestFonts() async {
  if (_loaded) return;
  _loaded = true;

  for (final MapEntry<String, List<String>> entry in kTestFontFiles.entries) {
    final FontLoader loader = FontLoader(entry.key);
    for (final String path in entry.value) {
      loader.addFont(_bytes(path));
    }
    await loader.load();
  }

  // Material-Icons liegen im Flutter-SDK, nicht im Projekt.
  final String flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ?? '/opt/flutter';
  final File icons = File(
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    final FontLoader loader = FontLoader('MaterialIcons')
      ..addFont(_bytes(icons.path));
    await loader.load();
  }
}
