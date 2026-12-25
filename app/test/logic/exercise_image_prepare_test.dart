// Bildaufbereitung (Plan F2-9, 4.2): echte Testdateien aus
// `test/fixtures/images/` (erzeugt mit Pillow: acht EXIF-Ausrichtungen mit
// GPS, Kommentar, PNG mit Textblöcken und Alpha, WebP).
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:curaone/logic/exercise_image.dart';
import 'package:curaone/logic/exercise_image_prepare.dart';
import 'package:image/image.dart' as img;

Uint8List _file(String name) =>
    File('test/fixtures/images/$name').readAsBytesSync();

bool _contains(Uint8List bytes, String needle) {
  final List<int> n = needle.codeUnits;
  for (int i = 0; i + n.length <= bytes.length; i++) {
    int j = 0;
    while (j < n.length && bytes[i + j] == n[j]) {
      j++;
    }
    if (j == n.length) return true;
  }
  return false;
}

/// Alle Marker vor den Bilddaten.
List<int> _markers(Uint8List b) {
  final List<int> out = <int>[];
  int i = 2;
  while (i + 3 < b.length && b[i] == 0xFF) {
    final int m = b[i + 1];
    out.add(m);
    if (m == 0xDA) break;
    i += 2 + ((b[i + 2] << 8) | b[i + 3]);
  }
  return out;
}

bool _near(img.Pixel p, List<int> rgb) =>
    (p.r - rgb[0]).abs() < 40 &&
    (p.g - rgb[1]).abs() < 40 &&
    (p.b - rgb[2]).abs() < 40;

void _expectQuadrants(Uint8List jpeg) {
  final img.Image out = img.decodeJpg(jpeg)!;
  expect(out.width, 64);
  expect(out.height, 32);
  expect(_near(out.getPixel(8, 4), <int>[230, 20, 20]), isTrue, reason: 'o.l.');
  expect(
    _near(out.getPixel(56, 4), <int>[20, 200, 20]),
    isTrue,
    reason: 'o.r.',
  );
  expect(
    _near(out.getPixel(8, 28), <int>[20, 20, 230]),
    isTrue,
    reason: 'u.l.',
  );
  expect(
    _near(out.getPixel(56, 28), <int>[240, 230, 20]),
    isTrue,
    reason: 'u.r.',
  );
}

void main() {
  group('Drehung aus EXIF (alle acht Ausrichtungen)', () {
    for (int o = 1; o <= 8; o++) {
      test('Ausrichtung $o ergibt dasselbe aufrechte Bild', () {
        final Uint8List input = _file('orient_$o.jpg');
        expect(_contains(input, 'Exif'), isTrue, reason: 'Testdatei mit EXIF');
        expect(_contains(input, 'Modell-Geheim-42'), isTrue);
        final PreparedImage p = prepareImageForUpload(input);
        _expectQuadrants(p.bytes);
        expect(p.width, 64);
        expect(p.height, 32);
      });
    }
  });

  group('Metadaten entfernt', () {
    test('kein EXIF, GPS, Kommentar, Hersteller oder Zeitstempel', () {
      for (int o = 1; o <= 8; o++) {
        final Uint8List out = prepareImageForUpload(_file('orient_$o.jpg'))
            .bytes;
        expect(_contains(out, 'Exif'), isFalse);
        expect(_contains(out, 'GPS'), isFalse);
        expect(_contains(out, 'TestKamera'), isFalse);
        expect(_contains(out, 'Modell-Geheim-42'), isFalse);
        expect(_contains(out, 'Software-Geheim'), isFalse);
        expect(_contains(out, '2026:01:02'), isFalse);
        final List<int> markers = _markers(out);
        expect(markers, isNot(contains(0xE1)), reason: 'APP1 (EXIF/XMP)');
        expect(markers, isNot(contains(0xFE)), reason: 'COM');
        expect(markers, isNot(contains(0xE2)), reason: 'APP2 (Profil)');
      }
    });

    test('JPEG-Kommentar entfällt', () {
      final Uint8List input = _file('comment.jpg');
      expect(_contains(input, 'Kommentar-Geheim-777'), isTrue);
      final Uint8List out = prepareImageForUpload(input).bytes;
      expect(_contains(out, 'Kommentar-Geheim-777'), isFalse);
      expect(_markers(out), isNot(contains(0xFE)));
    });

    test('PNG-Textblöcke entfallen', () {
      final Uint8List input = _file('alpha_text.png');
      expect(_contains(input, 'Text-Geheim-555'), isTrue);
      final Uint8List out = prepareImageForUpload(input).bytes;
      expect(_contains(out, 'Text-Geheim-555'), isFalse);
      expect(_contains(out, 'Autor-Geheim'), isFalse);
    });
  });

  group('Ergebnis', () {
    test('ist JPEG und besteht die Prüfung für den Upload', () {
      for (final String n in <String>[
        'plain.png',
        'plain.webp',
        'alpha_text.png',
        'alpha.webp',
        'comment.jpg',
      ]) {
        final PreparedImage p = prepareImageForUpload(_file(n));
        expect(detectImageFormat(p.bytes), ImageFormat.jpeg, reason: n);
        expect(checkUploadBytes(p.bytes).problem, isNull, reason: n);
      }
    });

    test('PNG und WebP behalten die Farben', () {
      _expectQuadrants(prepareImageForUpload(_file('plain.png')).bytes);
      _expectQuadrants(prepareImageForUpload(_file('plain.webp')).bytes);
    });

    test('Transparenz liegt auf Weiß', () {
      for (final String n in <String>['alpha_text.png', 'alpha.webp']) {
        final img.Image out = img.decodeJpg(
          prepareImageForUpload(_file(n)).bytes,
        )!;
        final img.Pixel p = out.getPixel(2, 2);
        expect(p.r, greaterThan(235), reason: n);
        expect(p.g, greaterThan(235), reason: n);
        expect(p.b, greaterThan(235), reason: n);
      }
    });

    test('verkleinert auf höchstens 1600 Pixel an der längsten Kante', () {
      final img.Image big = img.Image(width: 3200, height: 2400);
      img.fill(big, color: img.ColorRgb8(200, 100, 50));
      final PreparedImage p = prepareImageForUpload(
        Uint8List.fromList(img.encodePng(big)),
      );
      expect(p.width, 1600);
      expect(p.height, 1200);
      final img.Image out = img.decodeJpg(p.bytes)!;
      expect(out.width, 1600);
      expect(out.height, 1200);
    });

    test('Hochformat wird an der Höhe begrenzt', () {
      final img.Image big = img.Image(width: 1000, height: 2000);
      img.fill(big, color: img.ColorRgb8(10, 100, 150));
      final PreparedImage p = prepareImageForUpload(
        Uint8List.fromList(img.encodePng(big)),
      );
      expect(p.height, 1600);
      expect(p.width, 800);
    });

    test('kleines Bild wird nicht vergrößert', () {
      final PreparedImage p = prepareImageForUpload(_file('plain.png'));
      expect(p.width, 64);
      expect(p.height, 32);
    });

    test('Rauschen: bleibt unter 5 MiB oder wird weiter verkleinert', () {
      final img.Image noise = img.Image(width: 2400, height: 1800);
      int s = 12345;
      for (final img.Pixel px in noise) {
        s = (s * 1103515245 + 12345) & 0x7fffffff;
        px
          ..r = s & 255
          ..g = (s >> 8) & 255
          ..b = (s >> 16) & 255;
      }
      final PreparedImage p = prepareImageForUpload(
        Uint8List.fromList(img.encodePng(noise)),
        maxEdge: 1600,
      );
      expect(p.bytes.length, lessThanOrEqualTo(kImageMaxUploadBytes));
      expect(checkUploadBytes(p.bytes).problem, isNull);
    }, timeout: const Timeout(Duration(minutes: 2)));
  });

  group('Ablehnung', () {
    void rejects(Uint8List bytes, ImageProblem problem) {
      expect(
        () => prepareImageForUpload(bytes),
        throwsA(
          isA<ImagePrepareException>().having(
            (ImagePrepareException e) => e.problem,
            'problem',
            problem,
          ),
        ),
      );
    }

    test('leer', () => rejects(Uint8List(0), ImageProblem.empty));

    test('HEIC wird erkannt und abgelehnt', () {
      final Uint8List heic = Uint8List.fromList(<int>[
        0,
        0,
        0,
        24,
        ...'ftypheic'.codeUnits,
        0,
        0,
        0,
        0,
        ...'mif1heic'.codeUnits,
      ]);
      rejects(heic, ImageProblem.heic);
    });

    test('anderes Format (Text, GIF)', () {
      rejects(
        Uint8List.fromList('GIF89a....'.codeUnits),
        ImageProblem.unsupportedFormat,
      );
      rejects(
        Uint8List.fromList('Hallo Welt, kein Bild'.codeUnits),
        ImageProblem.unsupportedFormat,
      );
    });

    test('JPEG mit abgeschnittenem Kopf', () {
      rejects(
        Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF, 0xE0, 0, 4]),
        ImageProblem.unreadable,
      );
    });

    test('JPEG mit gutem Kopf, aber kaputten Bilddaten', () {
      final Uint8List ok = _file('orient_1.jpg');
      final Uint8List cut = Uint8List.sublistView(ok, 0, ok.length ~/ 2);
      final Uint8List broken = Uint8List.fromList(cut);
      // Entweder unlesbar oder (tolerant dekodiert) ein gültiges JPEG; nie
      // eine andere Ausnahme.
      try {
        final PreparedImage p = prepareImageForUpload(broken);
        expect(detectImageFormat(p.bytes), ImageFormat.jpeg);
      } on ImagePrepareException catch (e) {
        expect(e.problem, ImageProblem.unreadable);
      }
    });

    test('PNG mit abgeschnittenem Kopf', () {
      final Uint8List png = _file('plain.png');
      rejects(Uint8List.sublistView(png, 0, 12), ImageProblem.unreadable);
    });

    test('PNG mit zu vielen Pixeln laut Kopf', () {
      final Uint8List png = Uint8List.fromList(_file('plain.png'));
      // Breite und Höhe im IHDR auf 10000 × 10000 setzen.
      png.buffer.asByteData()
        ..setUint32(16, 10000)
        ..setUint32(20, 10000);
      rejects(png, ImageProblem.tooManyPixels);
    });

    test('Datei über 20 MB', () {
      final Uint8List big = Uint8List(kImageMaxInputBytes + 1)
        ..setRange(0, 3, <int>[0xFF, 0xD8, 0xFF]);
      rejects(big, ImageProblem.tooLarge);
    });
  });
}
