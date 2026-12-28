// Goldens des Physio-Bereichs (F2-7e, Kandidaten zur Sichtung durch den
// `ui-designer` und Freigabe durch den Nutzer; Brief E-V3-10, UI-L6-74).
//
// Jedes Szenario `ph-*` in Hell: Handy 390 × 844 (`scenario_<id>.png`) und
// Rechner 1280 × 800 (`scenario_<id>_1280.png`), soweit es für den Viewport
// gilt (`PhysioScenario.sizes`). Die tragenden Zustände (`_core`) zusätzlich
// auf dem Handy dunkel (`_dark`), mit Hohem Kontrast (`_hc`), bei 320 × 568
// (`_320`) und 200 % Schrift (`_scale2`) und am Rechner bei 1024 × 768
// (`_1024`), dunkel (`_1280_dark`) und mit Hohem Kontrast (`_1280_hc`).
// Die Übersicht (`_overview`, F2-8d, UI-L7-46) bekommt zusätzlich 130 %
// (`_scale13`) und am Rechner 130 % und 200 % (`_1280_scale13`,
// `_1280_scale2`): ab 130 % steht sie einspaltig.
// Referenz ist ausschließlich diese Linux-Umgebung; Erzeugung mit
// `--update-goldens`.
@Tags(<String>['golden'])
library;

import 'package:curaone/dev/physio_preview.dart';
import 'package:curaone/dev/scenarios_physio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/physio_scenario_pump.dart';
import '../support/precache_images.dart';

/// Tragende Zustände: bekommen alle Varianten.
const Set<String> _core = <String>{
  'ph-login-empty',
  'ph-login-invalid',
  'ph-account',
  'ph-list',
  'ph-list-practice',
  'ph-patient',
  'ph-new-valid',
  'ph-new-qr',
  'ph-plan',
  'ph-plan-item',
  'ph-plan-conflict',
  'ph-plan-validation',
  'ph-record',
  'ph-record-treater-new',
  'ph-record-appt-new',
  'ph-ov-stress',
  // L8 (F2-9d): Übungen, Baukasten, Bilder, Zuweisung, Vorschau.
  'ph-ex-list',
  'ph-ex-catalog',
  'ph-ex-new',
  'ph-ex-new-errors',
  'ph-ex-img-stored',
  'ph-ex-img-pending',
  'ph-ex-img-panel',
  'ph-ex-assign-two',
  'ph-ex-preview',
};

/// Übersichts-Szenarien mit den Schriftvarianten 130 % und 200 % am Rechner.
/// Zusätzlich 200 % am Handy (F2-11, M1: Material-Feld mit Knopf darunter).
const Set<String> _scale2Only = <String>{'ph-ex-new-material'};

const Set<String> _overview = <String>{
  'ph-patient',
  'ph-ov-stress',
  // L8: Liste und Baukasten stehen ab 130 % einspaltig (Brief 8, 8).
  'ph-ex-list',
  'ph-ex-new',
};

void _golden(
  PhysioScenario s,
  String suffix, {
  required Size size,
  double scale = 1,
  bool hc = false,
  bool dark = false,
}) {
  final String name = '${s.id}$suffix';
  testWidgets('scenario_$name', (WidgetTester tester) async {
    final PhysioPreviewStatus st = await pumpPhysioScenario(
      tester,
      s,
      size: size,
      scale: scale,
      hc: hc,
      dark: dark,
    );
    expect(st.error, isNull, reason: name);
    expect(st.done, isTrue, reason: name);
    expect(tester.takeException(), isNull, reason: name);
    // Übungsbilder (Memory-Bilder) vor dem Bild dekodieren; die übrigen
    // Szenarien bleiben unberührt.
    if (s.id.startsWith('ph-ex-')) await precacheImages(tester, loops: s.loops);
    await expectLater(
      find.byType(PhysioPreviewApp),
      matchesGoldenFile('goldens/scenario_$name.png'),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

void main() {
  group('Szenario-Goldens Physio (F2-7e/F2-8d, Kandidaten)', () {
    for (final PhysioScenario s in kPhysioScenarios) {
      final bool phone = PhysioViewports.applies(s, PhysioViewports.phone);
      final bool desktop = PhysioViewports.applies(s, PhysioViewports.desktop);
      final bool core = _core.contains(s.id);
      if (phone) {
        _golden(s, '', size: PhysioViewports.phone);
        if (_scale2Only.contains(s.id)) {
          _golden(s, '_scale2', size: PhysioViewports.phone, scale: 2);
        }
        if (core) {
          _golden(s, '_dark', size: PhysioViewports.phone, dark: true);
          _golden(s, '_hc', size: PhysioViewports.phone, hc: true);
          _golden(s, '_320', size: PhysioViewports.phoneSmall);
          _golden(s, '_scale2', size: PhysioViewports.phone, scale: 2);
          if (_overview.contains(s.id)) {
            _golden(s, '_scale13', size: PhysioViewports.phone, scale: 1.3);
          }
        }
      }
      if (desktop) {
        _golden(s, '_1280', size: PhysioViewports.desktop);
        if (core) {
          _golden(s, '_1024', size: PhysioViewports.desktopSmall);
          _golden(s, '_1280_dark', size: PhysioViewports.desktop, dark: true);
          _golden(s, '_1280_hc', size: PhysioViewports.desktop, hc: true);
          if (_overview.contains(s.id)) {
            _golden(
              s,
              '_1280_scale13',
              size: PhysioViewports.desktop,
              scale: 1.3,
            );
            _golden(s, '_1280_scale2', size: PhysioViewports.desktop, scale: 2);
            // F2-12: Seitenleiste bei 200 % auch am kleinen Rechner.
            _golden(
              s,
              '_1024_scale2',
              size: PhysioViewports.desktopSmall,
              scale: 2,
            );
          }
        }
      }
    }
  });
}
