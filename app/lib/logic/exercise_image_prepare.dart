// Bildaufbereitung vor dem Upload (Plan F2-9, 4.2; Brief-Ergänzung 8, 4.3):
// Eingang prüfen (Format an den Bytes, Größe, Pixel), dekodieren, EXIF-Drehung
// einrechnen, auf höchstens [kImagePrepareMaxEdge] Pixel an der längsten Kante
// verkleinern, Transparenz auf Weiß legen und als JPEG neu kodieren. Das
// Ergebnis trägt **keine** EXIF-, GPS-, Text- und Profilblöcke (der Encoder
// schreibt nur, was am Bild hängt, und das wird vorher entfernt) und ist
// höchstens 5 MiB groß, sonst wird weiter verkleinert.
//
// Reines Dart (Paket `image`, MIT), ohne Flutter und `dart:ui`; läuft in der
// VM (dort in einem Isolate, siehe `ExerciseImagePreparer`) und im Browser
// (dort auf dem Hauptfaden, Dauer zu belegen).
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'exercise_image.dart';

/// Längste Kante nach dem Verkleinern (Plan 4.2).
const int kImagePrepareMaxEdge = 1600;

/// Güte der ersten JPEG-Kodierung.
const int kImagePrepareQuality = 85;

/// Gründe, aus denen [prepareImageForUpload] nicht gelingt.
class ImagePrepareException implements Exception {
  const ImagePrepareException(this.problem);

  final ImageProblem problem;

  @override
  String toString() => 'ImagePrepareException(${problem.name})';
}

/// Aufbereitetes Bild: JPEG-Bytes und Größe.
class PreparedImage {
  const PreparedImage({
    required this.bytes,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;
  final int width;
  final int height;
}

/// Bereitet [input] für den Upload auf. Wirft [ImagePrepareException] mit dem
/// Grund (Eingangsprüfung `checkImageBytes`, Dekodierfehler = `unreadable`,
/// Ergebnis nach allen Stufen über 5 MiB = `tooLarge`).
PreparedImage prepareImageForUpload(
  Uint8List input, {
  int maxEdge = kImagePrepareMaxEdge,
  int quality = kImagePrepareQuality,
}) {
  final ImageCheck check = checkImageBytes(input);
  if (check.problem != null) throw ImagePrepareException(check.problem!);

  img.Image? decoded;
  try {
    decoded = switch (check.format) {
      ImageFormat.jpeg => img.decodeJpg(input),
      ImageFormat.png => img.decodePng(input),
      ImageFormat.webp => img.decodeWebP(input),
      _ => null,
    };
  } on Object {
    decoded = null;
  }
  if (decoded == null || decoded.width <= 0 || decoded.height <= 0) {
    throw const ImagePrepareException(ImageProblem.unreadable);
  }

  // Drehung aus EXIF einrechnen; danach gibt es keine Ausrichtung mehr.
  img.Image image = img.bakeOrientation(decoded);
  // Alles Anhängende entfernen, bevor kodiert wird.
  image.exif.clear();
  image.iccProfile = null;
  image.textData = null;
  image = _onWhite(image);

  int edge = maxEdge;
  int q = quality;
  for (int attempt = 0; attempt < 8; attempt++) {
    final img.Image sized = _fit(image, edge);
    final Uint8List out = Uint8List.fromList(img.encodeJpg(sized, quality: q));
    if (checkUploadBytes(out).problem == null) {
      return PreparedImage(
        bytes: out,
        width: sized.width,
        height: sized.height,
      );
    }
    // Zu groß: erst die Güte senken, dann die Kante verkleinern.
    if (q > 60) {
      q = 60;
    } else {
      edge = (edge * 3) ~/ 4;
      if (edge < 64) break;
    }
  }
  throw const ImagePrepareException(ImageProblem.tooLarge);
}

img.Image _fit(img.Image image, int maxEdge) {
  final int longest = image.width > image.height ? image.width : image.height;
  if (longest <= maxEdge) return image;
  final double scale = maxEdge / longest;
  final int w = (image.width * scale).round().clamp(1, maxEdge);
  final int h = (image.height * scale).round().clamp(1, maxEdge);
  return img.copyResize(
    image,
    width: w,
    height: h,
    interpolation: img.Interpolation.average,
  );
}

/// Legt Transparenz auf Weiß und liefert ein 8-Bit-RGB-Bild.
img.Image _onWhite(img.Image image) {
  final bool plain =
      !image.hasAlpha &&
      image.numChannels == 3 &&
      image.format == img.Format.uint8 &&
      !image.hasPalette;
  if (plain) return image;
  final img.Image out = img.Image(
    width: image.width,
    height: image.height,
    numChannels: 3,
  );
  img.fill(out, color: img.ColorRgb8(255, 255, 255));
  img.compositeImage(out, image);
  return out;
}
