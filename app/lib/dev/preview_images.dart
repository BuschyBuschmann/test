// Synthetische Bilder der Prüfumgebung (F2-9d): einfarbige Flächen mit einer
// einfachen Figur, deterministisch (kein Zufall, keine Uhr), damit Goldens und
// Browserläufe byte-gleich bleiben. Keine echten Fotos (Brief E-V3-12, 13.9).
// Nur Prüfumgebung: nichts aus `lib/dev/` gelangt in die Produkt-Einstiege.
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Farbpaare (Hintergrund, Figur, Boden): gedämpft, gut unterscheidbar.
const List<(int, int, int)> _backgrounds = <(int, int, int)>[
  (196, 214, 205),
  (222, 205, 186),
  (190, 203, 224),
  (226, 196, 200),
  (208, 214, 178),
];
const List<(int, int, int)> _figures = <(int, int, int)>[
  (52, 92, 76),
  (122, 78, 44),
  (48, 70, 122),
  (124, 52, 66),
  (88, 96, 40),
];

final Map<String, Uint8List> _cache = <String, Uint8List>{};

img.Image _picture(int width, int height, int seed) {
  final int k = seed % _backgrounds.length;
  final (int, int, int) bg = _backgrounds[k];
  final (int, int, int) fg = _figures[k];
  final img.Image image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(bg.$1, bg.$2, bg.$3));
  final int m = width < height ? width : height;
  // Boden.
  img.fillRect(
    image,
    x1: 0,
    y1: (height * 0.78).round(),
    x2: width,
    y2: height,
    color: img.ColorRgb8(
      (bg.$1 * 0.82).round(),
      (bg.$2 * 0.82).round(),
      (bg.$3 * 0.82).round(),
    ),
  );
  // Figur: Kopf und Körper, je Bild leicht verschoben (Position im Satz).
  final int shift = (seed % 3 - 1) * (m ~/ 12);
  final int cx = (width * 0.5).round() + shift;
  img.fillCircle(
    image,
    x: cx,
    y: (height * 0.28).round(),
    radius: (m * 0.10).round(),
    color: img.ColorRgb8(fg.$1, fg.$2, fg.$3),
  );
  img.fillRect(
    image,
    x1: cx - (m * 0.09).round(),
    y1: (height * 0.40).round(),
    x2: cx + (m * 0.09).round(),
    y2: (height * 0.76).round(),
    color: img.ColorRgb8(fg.$1, fg.$2, fg.$3),
  );
  return image;
}

/// JPEG-Bytes eines Bildes der Größe [width] × [height]; [seed] wählt Farben
/// und Lage der Figur (gleicher Wert, gleiche Bytes).
Uint8List previewJpeg({int width = 480, int height = 360, int seed = 0}) =>
    _cache.putIfAbsent(
      'jpg-$width-$height-$seed',
      () => Uint8List.fromList(
        img.encodeJpg(_picture(width, height, seed), quality: 85),
      ),
    );

/// PNG-Bytes (für Auswahl und Eingangsprüfung des Baukastens).
Uint8List previewPng({int width = 480, int height = 360, int seed = 0}) =>
    _cache.putIfAbsent(
      'png-$width-$height-$seed',
      () => Uint8List.fromList(img.encodePng(_picture(width, height, seed))),
    );

/// Bytes, die kein unterstütztes Bildformat sind (GIF-Kopf).
Uint8List previewGifBytes() => Uint8List.fromList(<int>[
  0x47, 0x49, 0x46, 0x38, 0x39, 0x61, // GIF89a
  0x01, 0x00, 0x01, 0x00, 0x80, 0x00, 0x00, 0xFF, 0xFF, 0xFF, 0x00, 0x00,
  0x00, 0x21, 0xF9, 0x04, 0x01, 0x00, 0x00, 0x00, 0x00, 0x2C, 0x00, 0x00,
  0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00, 0x02, 0x02, 0x44, 0x01, 0x00,
  0x3B,
]);

/// JPEG-Kopf ohne Rahmen: Format erkennbar, Größe nicht lesbar.
Uint8List previewUnreadableJpeg() => Uint8List.fromList(<int>[
  0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01, //
  0x01, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00,
]);
