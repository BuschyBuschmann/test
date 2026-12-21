// Gemeinsame Hilfen der Szenario-Golden-Dateien (V3-2: aus
// `scenario_golden_test.dart` herausgelöst, ohne inhaltliche Änderung). Je
// Bereich gibt es eine Testdatei (`scenario_app_`, `scenario_path_`,
// `scenario_today_`, `scenario_iceberg_golden_test.dart`), damit V3-5, V3-6 und
// V3-7 getrennt schreiben können (Plan 2.3).
//
// **Stand V3-1:** Die Referenzbilder der v2-Optik sind gelöscht; die Tests der
// Bereichsdateien sind mit [kGoldensRemovedV3] übersprungen, bis das Paket des
// Bereichs seine Goldens als Kandidaten neu erzeugt (Plan 5.1). Referenz ist
// ausschließlich diese Linux-Umgebung; Erzeugung mit `--update-goldens`,
// Sichtung durch den `ui-designer`, Freigabe durch den Nutzer nach V3-K.
import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/ui/routes/cura_sheet_route.dart' show CuraSheetFrame;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';
import '../support/precache_images.dart';

/// Grund, warum die Szenario-Goldens bis zur Neuerzeugung übersprungen sind.
const String kGoldensRemovedV3 =
    'Goldens entfallen mit V3-1 (Plan 5.1: v2-Optik); Neuerzeugung als '
    'Kandidaten in V3-3 bis V3-7, Freigabe nach V3-K';

/// Wohin vor dem Bild gescrollt wird (`scenarioGolden`, Parameter `scroll`).
enum GoldenScroll {
  /// Seite (Hauptfläche) ganz nach oben.
  pageTop,

  /// Seite ganz ans Ende (feste Knöpfe, die bei kleiner Höhe oder großer
  /// Schrift am Ende des Inhalts stehen).
  pageBottom,

  /// Inhalt des offenen Sheets ganz nach oben.
  sheetTop,

  /// Inhalt des offenen Sheets ganz ans Ende.
  sheetBottom,
}

/// Ein Szenario-Golden: [name] ist die Bilddatei ohne Endung. [reveal]: Finder
/// des Elements, das vor dem Bild in den sichtbaren Bereich gescrollt wird
/// ([revealAlignment]: Lage in der Sichtfläche, 0 oben, 0,5 Mitte). [loops]: das
/// Szenario enthält eine dauerhafte Animation (`Scenario.loops`). [snackbarGone]:
/// eine Snackbar, die das Skript auslöst, ist vor dem Bild abgelaufen.
void scenarioGolden(
  String name,
  PreviewConfig config, {
  Size size = Viewports.phone,
  bool loops = false,
  Finder Function()? reveal,
  bool revealAtTop = false,
  double? revealAlignment,
  bool scrollToTop = false,
  GoldenScroll? scroll,
  bool snackbarGone = false,
}) {
  testWidgets('scenario_$name', (WidgetTester tester) async {
    setViewport(tester, size);
    await tester.pumpWidget(PreviewApp(config: config));
    if (loops) {
      // Laufende Fortschrittsanzeige: nur einige Frames, kein Settle.
      await tester.pump(const Duration(milliseconds: 500));
    } else {
      await tester.pumpAndSettle();
    }
    if (snackbarGone) {
      // Die Snackbar nach dem Speichern („Gespeichert“) deckt sonst den
      // unteren Rand von Heute ab: sie läuft ab (6 s), bevor das Bild entsteht.
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
    }
    // Manny-Bilder laden, bevor das Bild entsteht.
    await precacheImages(tester, loops: loops);
    if (reveal != null) {
      // Bei großer Schrift zum gemeinten Element scrollen, damit es im Bild
      // steht (Fehlerblock, Knöpfe).
      if (revealAlignment != null) {
        // Gegenstand an einer festen Stelle der Sichtfläche (0,5: Mitte).
        await Scrollable.ensureVisible(
          tester.element(reveal().first),
          alignment: revealAlignment,
        );
      } else if (revealAtTop) {
        await Scrollable.ensureVisible(
          tester.element(reveal().first),
          alignment: 0,
        );
      } else {
        await tester.ensureVisible(reveal().first);
      }
      if (loops) {
        await tester.pump(const Duration(milliseconds: 500));
      } else {
        await tester.pumpAndSettle();
      }
    }
    if (scrollToTop) {
      // Scroll 0: Kopf und Titel stehen im Bild (das Skript des Szenarios
      // lässt die Fläche sonst bei der zuletzt getippten Stelle stehen).
      final ScrollableState st = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      st.position.jumpTo(0);
      await tester.pumpAndSettle();
    }
    if (scroll != null) {
      final bool sheet =
          scroll == GoldenScroll.sheetTop || scroll == GoldenScroll.sheetBottom;
      final Finder scrollables = sheet
          ? find.descendant(
              of: find.byType(CuraSheetFrame),
              matching: find.byType(Scrollable),
            )
          : find.byType(Scrollable);
      final ScrollableState st = tester.state<ScrollableState>(
        scrollables.first,
      );
      final bool top =
          scroll == GoldenScroll.pageTop || scroll == GoldenScroll.sheetTop;
      st.position.jumpTo(top ? 0 : st.position.maxScrollExtent);
      await tester.pumpAndSettle();
    }
    await expectLater(
      find.byType(PreviewApp),
      matchesGoldenFile('goldens/scenario_$name.png'),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
