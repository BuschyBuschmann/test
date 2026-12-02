// Platzierung der Manny-Blase (Plan 4.6, UI-75): jede Stufe der Rückfallkette
// einzeln, deterministisch und ohne Widgets.
import 'package:curaone/theme/cura_metrics.dart';
import 'package:curaone/theme/cura_roles.dart';
import 'package:curaone/ui/components/manny_bubble.dart' show BubbleArrow;
import 'package:curaone/ui/path/overlay_placement.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Blase ohne Textmessung: feste Körpermaße, der Pfeil kommt dazu.
Size _bubble(BubbleArrow arrow, double maxWidth, {double height = 80}) {
  final double w = maxWidth;
  return arrow == BubbleArrow.left
      ? Size(w, height)
      : Size(w, height + CuraComponent.bubbleArrow);
}

BubbleMeasure _bubbleOf(double height) =>
    (BubbleArrow a, double w) => _bubble(a, w, height: height);

/// Gruppe wie auf dem Pfad: 56 breit, 112 hoch, 16 vom Rand, über der Nav.
Rect _cluster(Size viewport) {
  final double bottom =
      viewport.height - CuraSize.bottomNavHeight - CuraSpace.pageMargin;
  return Rect.fromLTRB(
    viewport.width - CuraSpace.pageMargin - 56,
    bottom - 112,
    viewport.width - CuraSpace.pageMargin,
    bottom,
  );
}

Rect _manny(double left, double top) => Rect.fromLTWH(left, top, 67, 80);

void main() {
  const Size phone = Size(390, 844);
  const Size small = Size(320, 568);

  group('Blase', () {
    test(
      'rechts neben Manny: Pfeil links, Spitze an Manny, über der Gruppe',
      () {
        final BubblePlacement p = placeBubble(
          manny: _manny(60, 300),
          viewport: phone,
          cluster: _cluster(phone),
          textScale: 1,
          measure: _bubbleOf(60),
        );
        expect(p.arrow, BubbleArrow.left);
        expect(p.rect.left, 60 + 67 + CuraSpace.s1);
        expect(
          p.rect.right,
          lessThanOrEqualTo(phone.width - CuraSpace.pageMargin),
        );
        expect(p.rect.bottom, lessThanOrEqualTo(_cluster(phone).top - 8));
        expect(p.limited, isFalse);
        expect(p.scrollOffsetDelta, 0);
      },
    );

    test('weniger als 140 dp rechts: über Manny (Pfeil nach unten)', () {
      // Manny rechts: 390 - 16 - (250 + 67) = 57 dp Platz.
      final BubblePlacement p = placeBubble(
        manny: _manny(250, 300),
        viewport: phone,
        cluster: _cluster(phone),
        textScale: 1,
        measure: _bubbleOf(60),
      );
      expect(p.arrow, BubbleArrow.down);
      expect(p.rect.bottom, 300, reason: 'Pfeilspitze an Mannys Kopf');
      expect(p.rect.left, greaterThanOrEqualTo(CuraSpace.pageMargin));
      expect(
        p.rect.right,
        lessThanOrEqualTo(phone.width - CuraSpace.pageMargin),
      );
    });

    test(
      'ab Textskalierung 1,5 immer über Manny, auch mit viel Platz rechts',
      () {
        final BubblePlacement p = placeBubble(
          manny: _manny(20, 300),
          viewport: phone,
          cluster: _cluster(phone),
          textScale: 1.5,
          measure: _bubbleOf(60),
        );
        expect(p.arrow, BubbleArrow.down);
        final BubblePlacement below = placeBubble(
          manny: _manny(20, 300),
          viewport: phone,
          cluster: _cluster(phone),
          textScale: 1.49,
          measure: _bubbleOf(60),
        );
        expect(below.arrow, BubbleArrow.left);
      },
    );

    test('rechts würde weniger als 8 dp über der Gruppe enden: über Manny', () {
      final Rect cluster = _cluster(small); // Oberkante 354
      // Blase rechts: Spitze bei Manny 0,4, Höhe 120 → Unterkante > 346.
      final BubblePlacement p = placeBubble(
        manny: _manny(20, 250),
        viewport: small,
        cluster: cluster,
        textScale: 1,
        measure: _bubbleOf(120),
      );
      expect(p.arrow, BubbleArrow.down);
      expect(p.rect.bottom, lessThanOrEqualTo(cluster.top - 8));
      expect(p.rect.top, greaterThanOrEqualTo(kOverlayTopLimit));
    });

    test('über Manny ist kein Platz: der Pfad scrollt nach unten', () {
      // Manny oben (Oberkante 40), Blase 120 hoch: es fehlen ca. 90 dp.
      final BubblePlacement p = placeBubble(
        manny: _manny(100, 40),
        viewport: phone,
        cluster: _cluster(phone),
        textScale: 2,
        measure: _bubbleOf(120),
        mannyBelowExtra: 42,
        scrollOffset: 500,
        allowScroll: true,
      );
      expect(p.arrow, BubbleArrow.down);
      expect(
        p.scrollOffsetDelta,
        lessThan(0),
        reason: 'Inhalt wandert nach unten',
      );
      expect(p.rect.top, greaterThanOrEqualTo(kOverlayTopLimit - 0.01));
      expect(p.limited, isFalse);
      // Nach dem Scrollen steht die Blase an Mannys neuer Lage.
      expect(p.rect.bottom, 40 - p.scrollOffsetDelta);
    });

    test('Scrollen reicht nicht (Offset 0 bzw. Gruppe im Weg): begrenzt, Text scrollt', () {
      final Rect cluster = _cluster(small);
      final BubblePlacement none = placeBubble(
        manny: _manny(100, 90),
        viewport: small,
        cluster: cluster,
        textScale: 2,
        measure: _bubbleOf(300),
        mannyBelowExtra: 42,
        scrollOffset: 0,
        allowScroll: true,
      );
      expect(none.limited, isTrue);
      expect(none.scrollOffsetDelta, 0);
      expect(none.rect.top, greaterThanOrEqualTo(kOverlayTopLimit - 0.01));
      expect(none.rect.bottom, lessThanOrEqualTo(90.01));
      expect(
        none.maxBodyHeight,
        closeTo(none.rect.height - CuraComponent.bubbleArrow, 0.01),
      );
      // Manny steht schon nahe der Gruppe: kaum Spielraum nach unten.
      final BubblePlacement tight = placeBubble(
        manny: _manny(100, 250),
        viewport: small,
        cluster: cluster,
        textScale: 2,
        measure: _bubbleOf(400),
        mannyBelowExtra: 42,
        scrollOffset: 800,
        allowScroll: true,
      );
      expect(tight.limited, isTrue);
      expect(tight.rect.bottom, lessThanOrEqualTo(cluster.top - 8 + 0.01));
    });

    test('ohne erlaubtes Scrollen (Mitlaufen): nie ein Scrollauftrag', () {
      final BubblePlacement p = placeBubble(
        manny: _manny(100, 40),
        viewport: phone,
        cluster: _cluster(phone),
        textScale: 2,
        measure: _bubbleOf(120),
        scrollOffset: 500,
      );
      expect(p.scrollOffsetDelta, 0);
      expect(p.limited, isTrue);
    });

    test(
      'Blase überdeckt die Gruppe in keinem Fall (Gitter aus Lagen und Maßen)',
      () {
        for (final Size viewport in <Size>[
          small,
          phone,
          const Size(430, 932),
        ]) {
          final Rect cluster = _cluster(viewport);
          for (double top = 60; top < cluster.top - 60; top += 37) {
            for (double left = 16; left < viewport.width - 80; left += 41) {
              for (final double h in <double>[48, 120, 260]) {
                for (final double scale in <double>[1, 2]) {
                  final BubblePlacement p = placeBubble(
                    manny: _manny(left, top),
                    viewport: viewport,
                    cluster: cluster,
                    textScale: scale,
                    measure: _bubbleOf(h),
                    mannyBelowExtra: 42,
                    scrollOffset: 300,
                    allowScroll: true,
                  );
                  final Rect r = p.rect.shift(Offset(0, 0));
                  expect(
                    r.bottom,
                    lessThanOrEqualTo(cluster.top - 8 + 0.01),
                    reason: '$viewport Manny($left,$top) h=$h ×$scale: $r',
                  );
                }
              }
            }
          }
        }
      },
    );
  });

  group('F-5/R-AB-5', () {
    const Size small = Size(320, 504);

    test('Blase: Manny links der Gruppe → der Pfad scrollt bis zur Nav-Kante '
        'statt bis zur Gruppe, die Blase passt ganz', () {
      final Rect cluster = _cluster(small);
      // Manny links, Blase 232 hoch, über Manny nur 164 frei.
      final Rect manny = Rect.fromLTWH(15, 172, 83, 88);
      final BubblePlacement p = placeBubble(
        manny: manny,
        viewport: small,
        cluster: cluster,
        textScale: 2,
        measure: _bubbleOf(224),
        mannyBelowExtra: 40,
        scrollOffset: 5000,
        allowScroll: true,
        scrollBottomLimit: 404,
      );
      expect(p.limited, isFalse);
      expect(p.scrollOffsetDelta, lessThan(0));
      expect(p.rect.top, greaterThanOrEqualTo(kOverlayTopLimit - 0.01));
    });

    test(
      'Blase: Manny in der Spalte der Gruppe → weiter die Gruppe als Grenze',
      () {
        final Rect cluster = _cluster(small);
        final Rect manny = Rect.fromLTWH(cluster.left - 20, 100, 83, 88);
        final BubblePlacement p = placeBubble(
          manny: manny,
          viewport: small,
          cluster: cluster,
          textScale: 2,
          measure: _bubbleOf(224),
          mannyBelowExtra: 40,
          scrollOffset: 5000,
          allowScroll: true,
          scrollBottomLimit: 404,
        );
        // Zu wenig Raum bis zur Gruppe: nicht so weit gescrollt, dass die Unit
        // in die Gruppe geriete.
        expect(
          manny.bottom + 40 - p.scrollOffsetDelta,
          lessThanOrEqualTo(cluster.top - 8 + 0.01),
        );
      },
    );
  });
}
