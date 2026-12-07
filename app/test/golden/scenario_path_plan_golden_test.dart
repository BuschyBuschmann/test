// Goldens „Pfad aus dem Plan“ (F2-4b1-7, Kandidaten zur Sichtung durch den
// `ui-designer` und Freigabe durch den Nutzer): ausgelassene und teilweise
// erledigte Phasen im Eisberg und im Spielplan, Leerzustand, „Nicht aktuell“,
// gebundenes Gerät. Hell für jedes Szenario; dunkel, Hoher Kontrast, 320 dp und
// 200 % Schrift, soweit sinnvoll; zwei Graustufen-Bilder für UI-V3-88
// (erledigt, aktuell, offen und ausgelassen unterscheidbar).
//
// Das Eisberg-Bild wird echt dekodiert (`tester.runAsync`), bevor das Bild
// entsteht (wie `scenario_iceberg_golden_test.dart`).
@Tags(<String>['golden'])
library;

import 'dart:async';

import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:curaone/theme/iceberg_route.dart';
import 'package:curaone/ui/path/iceberg/iceberg_card.dart';
import 'package:curaone/ui/path/iceberg/iceberg_scene.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';
import '../support/precache_images.dart';

/// Lädt das Eisberg-Bild für die Breite [width] echt in den Bild-Cache.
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

/// Graustufen nach der Leuchtdichte (Rec. 709).
const ColorFilter _gray = ColorFilter.matrix(<double>[
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0, 0, 0, 1, 0, //
]);

const ValueKey<String> _grayKey = ValueKey<String>('gray-frame');

void _golden(
  String name,
  PreviewConfig config, {
  Size size = Viewports.phone,
  bool gray = false,
  Finder Function()? reveal,
}) {
  testWidgets('scenario_$name', (WidgetTester tester) async {
    setViewport(tester, size);
    await _precacheIceberg(tester, size.width);
    final Widget app = PreviewApp(config: config);
    await tester.pumpWidget(
      gray
          ? RepaintBoundary(
              key: _grayKey,
              child: ColorFiltered(colorFilter: _gray, child: app),
            )
          : app,
    );
    await tester.pumpAndSettle();
    await precacheImages(tester);
    if (reveal != null) {
      // Scroll-Position am Szenenende: das gemeinte Element in den Ausschnitt.
      await tester.ensureVisible(reveal().last);
      await tester.pumpAndSettle();
    }
    await expectLater(
      gray ? find.byKey(_grayKey) : find.byType(PreviewApp),
      matchesGoldenFile('goldens/scenario_$name.png'),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

void main() {
  group('Szenario-Goldens Pfad aus dem Plan (F2-4b1-7, Kandidaten)', () {
    const List<String> all = <String>[
      'sk-tabs-skipped',
      'sk-iceberg-skipped',
      'sk-iceberg-partial',
      'sk-iceberg-skipped-selected-dark',
      'sk-iceberg-goal-partial',
      'sk-iceberg-hint-skipped-flag',
      'sk-schedule-skipped',
      'sk-schedule-partial',
      'sk-plan-empty',
      'sk-plan-stale',
      'sk-plan-stale-schedule',
      'sk-bound-home-path',
    ];
    for (final String id in all) {
      _golden(id, PreviewConfig(scenarioId: id));
    }

    // Dunkel.
    for (final String id in <String>[
      'sk-tabs-skipped',
      'sk-iceberg-skipped',
      'sk-iceberg-partial',
      'sk-iceberg-skipped-selected-dark',
      'sk-iceberg-hint-skipped-flag',
      'sk-schedule-skipped',
      'sk-plan-empty',
      'sk-plan-stale',
    ]) {
      _golden(
        '${id}_dark',
        PreviewConfig(scenarioId: id, theme: ThemeChoice.dark),
      );
    }

    // Hoher Kontrast (hell).
    for (final String id in <String>[
      'sk-tabs-skipped',
      'sk-iceberg-skipped',
      'sk-iceberg-partial',
      'sk-iceberg-hint-skipped-flag',
      'sk-schedule-partial',
      'sk-plan-empty',
      'sk-plan-stale',
    ]) {
      _golden('${id}_hc', PreviewConfig(scenarioId: id, highContrast: true));
    }

    // 320 dp.
    for (final String id in <String>[
      'sk-tabs-skipped',
      'sk-iceberg-goal-partial',
      'sk-schedule-skipped',
      'sk-plan-empty',
      'sk-plan-stale',
    ]) {
      _golden(
        '${id}_320',
        PreviewConfig(scenarioId: id),
        size: Viewports.small,
      );
    }

    // 320 dp, am Szenenende: die Karte mit dem Wort „ausgelassen“ bzw.
    // „teilweise erledigt“ steht im Ausschnitt (F2-4b1-K). Die Reiterreihe mit
    // einer ausgelassenen Phase im gewählten Reiter zeigt Plan B (Phase 2).
    for (final (String, String) v in <(String, String)>[
      ('sk-iceberg-skipped', S.phaseSkipped(1)),
      ('sk-iceberg-partial', S.phasePartial(2)),
      ('sk-iceberg-skipped-selected-dark', S.phaseSkipped(2)),
    ]) {
      _golden(
        '${v.$1}_320',
        PreviewConfig(scenarioId: v.$1),
        size: Viewports.small,
        reveal: () => find.text(v.$2),
      );
    }

    // 320 dp mit „Nicht aktuell“: Kopf und Hinweis scrollen mit; am Szenenende
    // stehen Manny und die Karte im Ausschnitt (F2-4b1-K).
    _golden(
      'sk-plan-stale_320_end',
      const PreviewConfig(scenarioId: 'sk-plan-stale'),
      size: Viewports.small,
      reveal: () => find.byType(IcebergCard),
    );

    // Schrift 200 %.
    for (final String id in <String>[
      'sk-tabs-skipped',
      'sk-iceberg-skipped',
      'sk-iceberg-partial',
      'sk-schedule-skipped',
      'sk-plan-empty',
      'sk-plan-stale',
    ]) {
      _golden('${id}_scale2', PreviewConfig(scenarioId: id, textScale: 2));
    }

    // Schrift 200 %, am Szenenende: Meilensteinliste mit ↷ (F2-4b1-K).
    _golden(
      'sk-schedule-skipped_scale2_end',
      const PreviewConfig(scenarioId: 'sk-schedule-skipped', textScale: 2),
      reveal: () => find.text(S.phaseSkipped(2)),
    );

    _golden(
      'sk-schedule-partial_scale2_end',
      const PreviewConfig(scenarioId: 'sk-schedule-partial', textScale: 2),
      reveal: () => find.text(S.phasePartial(2)),
    );

    // UI-V3-88: Graustufen. Der Reiter einer teilweise erledigten Phase zeigt
    // erledigt und ausgelassen, der aktuelle Reiter erledigt, aktuell und
    // offen; die Reiterreihe zeigt geschafft, ausgelassen, aktuell, gesperrt.
    _golden(
      'sk-iceberg-partial_gray',
      const PreviewConfig(scenarioId: 'sk-iceberg-partial'),
      gray: true,
    );
    _golden(
      'sk-tabs-skipped_gray',
      const PreviewConfig(scenarioId: 'sk-tabs-skipped'),
      gray: true,
    );
  });
}
