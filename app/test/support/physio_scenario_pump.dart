// Aufbau der Physio-Szenarien `ph-*` in Tests (Goldens, Matrix): derselbe Weg
// wie im Browser (`main_physio_preview`): `PhysioPreviewApp` über dem
// Fake-Backend, Overrides aus `PreviewConfig`.
import 'dart:typed_data';

import 'package:curaone/dev/physio_preview.dart';
import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/dev/scenarios_physio.dart';
import 'package:curaone/logic/display_settings.dart' show ThemeChoice;
import 'package:curaone/logic/exercise_image_prepare.dart';
import 'package:curaone/physio/state/exercise_image_files.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pump_app.dart';

/// Viewports der Physio-Lieferung (Brief E-V3-10, 1.4).
abstract final class PhysioViewports {
  static const Size phone = Size(390, 844);
  static const Size phoneSmall = Size(320, 568);
  static const Size desktopSmall = Size(1024, 768);
  static const Size desktop = Size(1280, 800);

  /// Handy-Viewports.
  static const List<Size> phones = <Size>[phone, phoneSmall];

  /// Rechner-Viewports.
  static const List<Size> desktops = <Size>[desktopSmall, desktop];

  static bool isDesktop(Size s) => s.width >= 840;

  /// Gilt das Szenario für diesen Viewport?
  static bool applies(PhysioScenario s, Size size) => switch (s.sizes) {
    PhysioSizes.both => true,
    PhysioSizes.phoneOnly => !isDesktop(size),
    PhysioSizes.desktopOnly => isDesktop(size),
  };
}

/// Baut [scenario], lässt das Skript ablaufen und schwingt ein. Gibt den Stand
/// des Skripts zurück (`error` muss `null` sein).
Future<PhysioPreviewStatus> pumpPhysioScenario(
  WidgetTester tester,
  PhysioScenario scenario, {
  Size size = PhysioViewports.phone,
  double scale = 1,
  bool hc = false,
  bool rm = false,
  bool dark = false,
}) async {
  setViewport(tester, size);
  // Ohne Isolate: unter `FakeAsync` käme dessen Antwort nicht an (die
  // Aufbereitung der Bilder beim Speichern; im Browser läuft sie ohnehin auf
  // dem Hauptfaden).
  StagedImageFiles.defaultPrepare = (Uint8List b) async =>
      prepareImageForUpload(b);
  final PhysioPreviewStatus status = PhysioPreviewStatus();
  await tester.pumpWidget(
    PhysioPreviewApp(
      config: PreviewConfig(
        scenarioId: scenario.id,
        textScale: scale,
        highContrast: hc,
        reduceMotion: rm,
        theme: dark ? ThemeChoice.dark : ThemeChoice.light,
      ),
      scenario: scenario,
      status: status,
    ),
  );
  await settlePhysio(tester, scenario, status);
  return status;
}

/// Einschwingen: bei Dauer-Animation (Ladering) in kleinen Frames bis das
/// Skript fertig ist und danach eine feste Zeit (feste Phase des Rings), sonst
/// `pumpAndSettle`.
Future<void> settlePhysio(
  WidgetTester tester,
  PhysioScenario scenario,
  PhysioPreviewStatus status,
) async {
  if (scenario.loops) {
    await tester.pump();
    for (int i = 0; i < 2000 && !status.done; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 600));
  } else {
    await tester.pumpAndSettle();
  }
}

PhysioScenario physioScenario(String id) {
  final PhysioScenario? s = physioScenarioById(id);
  if (s == null) throw StateError('Unbekanntes Physio-Szenario $id');
  return s;
}
