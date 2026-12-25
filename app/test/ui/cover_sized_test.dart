// Dekodiergröße der Kachel (F2-9K1, m8): bei `cover` bekommt die kürzere Kante
// die Kachelgröße.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:curaone/ui/components/cover_sized.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  for (final (int w, int h, int outW, int outH) in const <(int, int, int, int)>[
    (1600, 900, 171, 96), // 16:9 quer
    (900, 1600, 96, 171), // hoch
    (600, 600, 96, 96),
    (60, 40, 60, 40), // nie hochskaliert
  ]) {
    testWidgets('$w × $h', (WidgetTester tester) async {
      final Uint8List bytes = Uint8List.fromList(
        img.encodeJpg(img.Image(width: w, height: h)),
      );
      final ImageProvider p = coverSized(
        MemoryImage(bytes),
        logicalSize: 48,
        devicePixelRatio: 2,
      );
      await tester.pumpWidget(const SizedBox());
      final ui.Size size = (await tester.runAsync(() async {
        ui.Size? out;
        final ImageStream s = p.resolve(ImageConfiguration.empty);
        s.addListener(
          ImageStreamListener((ImageInfo i, _) {
            out = ui.Size(i.image.width.toDouble(), i.image.height.toDouble());
          }),
        );
        for (int i = 0; out == null && i < 200; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        return out!;
      }))!;
      expect(size.width, closeTo(outW, 1));
      expect(size.height, closeTo(outH, 1));
    });
  }
}
