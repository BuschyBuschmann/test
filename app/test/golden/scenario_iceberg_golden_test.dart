// Goldens der Szenarien: Eisberg je Phase (V3-6, Kandidaten nach Plan 5.2
// „Pfad B“, 24 Bilder; Sichtung durch den `ui-designer`, Freigabe nach V3-K).
//
// - aktuelle Phase 2 (gespiegelt) bei Morgen, Mittag, Abend, Nacht × hell und
//   dunkel (8), über die Einstellung „Himmel“ (fester Himmel), nicht die Uhr
// - Phase 1 vergangen, Phase 3 kommend (ungespiegelt; 2)
// - Reiter „Ziel“ gesperrt, heute, geschafft (3)
// - Phase mit 13 Wochen als Spielplan (1), 6 Phasen mit scrollender
//   Reiterreihe (1)
// - Wochenzahlen N = 1, 5, 8, 12 je Phase (4)
// - Hoher Kontrast hell und dunkel: Code-Eisberg, einfarbiger Himmel (2)
// - Bild fehlt → Code-Rückfall (1), Schrift 140 % mit Meilenstein-Liste (1),
//   320 dp (1)
//
// Das Eisberg-Bild wird echt dekodiert (`tester.runAsync`), bevor das Bild
// entsteht.
@Tags(<String>['golden'])
library;

import 'dart:async';

import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/dev/scenarios_iceberg.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:curaone/logic/world_time.dart';
import 'package:curaone/theme/cura_theme.dart';
import 'package:curaone/theme/iceberg_route.dart';
import 'package:curaone/ui/path/iceberg/iceberg_scene.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';
import '../support/precache_images.dart';

/// Lädt das Eisberg-Bild für die Breite [width] (Pixelverhältnis 1) echt in
/// den Bild-Cache, bevor die Szene es anfordert: Ein Laden, das im
/// FakeAsync-Takt des Tests beginnt, käme nie zum Ende.
Future<void> _precacheIceberg(WidgetTester tester, double width) async {
  await tester.runAsync(() {
    final ImageProvider provider = IcebergImageSource.providerFor(
      (width * IcebergRoute.imageWidthFactor).ceil(),
    );
    final Completer<void> done = Completer<void>();
    final ImageStream stream = provider.resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    void finish() {
      if (!done.isCompleted) done.complete();
    }

    listener = ImageStreamListener(
      (ImageInfo _, bool _) => finish(),
      onError: (Object _, StackTrace? _) => finish(),
    );
    stream.addListener(listener);
    return done.future;
  });
}

Future<void> _settleImages(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await precacheImages(tester);
}

void _golden(
  String name,
  PreviewConfig config, {
  Size size = Viewports.phone,
  ImageProvider? image,
}) {
  testWidgets('scenario_$name', (WidgetTester tester) async {
    setViewport(tester, size);
    IcebergImageSource.debugProviderOverride = image;
    addTearDown(() => IcebergImageSource.debugProviderOverride = null);
    await _precacheIceberg(tester, size.width);
    await tester.pumpWidget(PreviewApp(config: config));
    await _settleImages(tester);
    await expectLater(
      find.byType(PreviewApp),
      matchesGoldenFile('goldens/scenario_$name.png'),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

void main() {
  group('Szenario-Goldens Pfad B Eisberg (V3-6, Kandidaten)', () {
    const String cur = 'iceberg-current';
    for (final (String, WorldChoice) sky in <(String, WorldChoice)>[
      ('morning', WorldChoice.morning),
      ('midday', WorldChoice.midday),
      ('evening', WorldChoice.evening),
      ('night', WorldChoice.night),
    ]) {
      _golden(
        '${cur}_${sky.$1}',
        PreviewConfig(scenarioId: cur, sky: sky.$2, theme: ThemeChoice.light),
      );
      _golden(
        '${cur}_${sky.$1}_dark',
        PreviewConfig(scenarioId: cur, sky: sky.$2, theme: ThemeChoice.dark),
      );
    }
    for (final String id in <String>[
      'iceberg-phase1',
      'iceberg-phase3',
      'iceberg-goal-locked',
      'iceberg-goal-today',
      'iceberg-goal-done',
      'iceberg-phase-end-today',
      'iceberg-too-long',
      'iceberg-weeks-1',
    ]) {
      _golden(id, PreviewConfig(scenarioId: id));
    }
    _golden(
      '${cur}_hc',
      const PreviewConfig(scenarioId: cur, highContrast: true),
    );
    _golden(
      '${cur}_hc_dark',
      const PreviewConfig(
        scenarioId: cur,
        highContrast: true,
        theme: ThemeChoice.dark,
      ),
    );
    _golden(
      '${cur}_noimage',
      const PreviewConfig(scenarioId: cur),
      image: const AssetImage('assets/eisberg/fehlt.webp'),
    );
    _golden(
      '${cur}_scale14',
      const PreviewConfig(scenarioId: cur, textScale: 1.4),
    );
    _golden(
      '${cur}_320',
      const PreviewConfig(scenarioId: cur),
      size: Viewports.small,
    );

    // 6 Phasen und Wochenzahlen 5, 8, 12 (nur Goldens, siehe
    // `scenarios_iceberg.dart`).
    for (final MapEntry<String, IcebergPhaseDemo> e
        in kIcebergGoldenOnlyDemos.entries) {
      testWidgets('scenario_${e.key}', (WidgetTester tester) async {
        setViewport(tester, Viewports.phone);
        await _precacheIceberg(tester, Viewports.phone.width);
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: CuraTheme.build(),
            home: Scaffold(body: e.value),
          ),
        );
        await _settleImages(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/scenario_${e.key}.png'),
        );
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  });
}
