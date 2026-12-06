// Bilder vorladen, damit Pixel und Goldens sie zeigen (Manny, Eisberg).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lädt alle Bilder im Baum vor und lässt die Animationen einschwingen.
Future<void> precacheImages(WidgetTester tester, {bool loops = false}) async {
  await tester.runAsync(() async {
    for (final Element e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  if (loops) {
    // Dauer-Animation im Baum: feste Zeit statt Settle.
    await tester.pump(const Duration(milliseconds: 500));
  } else {
    await tester.pumpAndSettle();
  }
}
