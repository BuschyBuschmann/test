// Dekodiergröße für quadratische Kacheln mit `BoxFit.cover`: die **kürzere**
// Kante des Fotos bekommt die Anzeigegröße in Pixeln. Nur über die Breite
// verkleinert, wäre ein Foto 16:9 in der Kachel 1,8-fach hochskaliert
// (unscharf).
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../logic/exercise_image.dart';

/// [provider], dekodiert für eine Kachel mit der Kante [logicalSize]. Die Lage
/// (hoch/quer) steht im Kopf der Bytes; ist sie nicht lesbar, gilt die Breite
/// mit Reserve (2-fach).
ImageProvider coverSized(
  ImageProvider provider, {
  required double logicalSize,
  required double devicePixelRatio,
}) {
  final int px = math.max(1, (logicalSize * devicePixelRatio).ceil());
  final ImageSize? size = provider is MemoryImage
      ? readImageSize(provider.bytes, detectImageFormat(provider.bytes))
      : null;
  if (size == null) return ResizeImage(provider, width: px * 2);
  return size.width >= size.height
      ? ResizeImage(provider, height: px)
      : ResizeImage(provider, width: px);
}
