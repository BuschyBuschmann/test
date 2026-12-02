// Platzierung der Manny-Blase auf dem Pfad (Plan 4.6, UI-75; der v2-`NodeHint`
// ist mit V3-8 entfallen):
// reine Geometrie ohne Widgets, damit sie sich in Tests Stufe für Stufe
// prüfen lässt. Alle Rechtecke liegen in den Koordinaten der Pfad-Sichtfläche
// (Ursprung oben links unter der Kopfzeile).
//
// Die Blase überdeckt die Leiste nie: ihre Unterkante liegt mindestens 8 dp
// über dem unteren Limit.
//
// Rückfallkette der Blase (Plan 4.6, MINOR-5): rechts neben Manny (nicht ab
// Textskalierung 1,5 und nicht bei weniger als 140 dp Platz) → über Manny →
// Pfad scrollt nach unten, damit über Manny Platz ist → Blase wird auf die
// freie Fläche begrenzt, der Text scrollt innen.
import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../theme/cura_metrics.dart';
import '../../theme/cura_roles.dart';
import '../components/manny_bubble.dart' show BubbleArrow, MannyBubble;

/// Obere Grenze der Overlays in der Sichtfläche (Standard). Läuft die
/// Kopfzeile in der Scrollfläche mit, bleibt oben der Platz für ihr
/// Bedienelement „Deine Daten“ frei (`CuraSize.touchTarget`), damit es beim
/// Hochscrollen nie unter einem Overlay liegt.
const double kOverlayTopLimit = CuraSpace.s2;

/// Pfeilspitze der Blase sitzt in dieser Höhe der Manny-Form (Anteil von oben).
const double _bubbleTipAtManny = 0.4;

/// Unterkante des Overlays: `cluster.top` abzüglich 8 dp; ohne Gruppe der
/// Rand der Sichtfläche.
double bottomLimitFor(Size viewport, Rect? cluster) =>
    cluster == null ? viewport.height : cluster.top - CuraSize.minTargetGap;

// ---------------------------------------------------------------------------
// Blase
// ---------------------------------------------------------------------------

/// Maße der ganzen Blase (samt Pfeil) für einen Pfeil und eine Höchstbreite.
typedef BubbleMeasure = Size Function(BubbleArrow arrow, double maxWidth);

class BubblePlacement {
  const BubblePlacement({
    required this.arrow,
    required this.rect,
    required this.arrowOffset,
    this.maxBodyHeight,
    this.scrollOffsetDelta = 0,
  });

  final BubbleArrow arrow;

  /// Ganze Blase samt Pfeil.
  final Rect rect;

  /// Wie `MannyBubble.arrowOffset`: Abstand des Pfeilanfangs vom Anfang der
  /// Kante (oben bei `left`, links bei `down`).
  final double arrowOffset;

  /// Höhe des Körpers, wenn die Blase begrenzt ist (Text scrollt innen).
  final double? maxBodyHeight;

  /// Der Pfad soll vorher um so viel scrollen (positiv: Offset wächst, der
  /// Inhalt wandert nach oben).
  final double scrollOffsetDelta;

  bool get limited => maxBodyHeight != null;
}

/// Wählt Seite und Lage der Blase.
///
/// [manny] ist die gezeichnete Form; [mannyBelowExtra] ein Teil unterhalb der
/// Standlinie, der beim Scrollen nicht in den Manny-Knopf geraten darf (Manny
/// steht neben der Kugel, meist 0). [allowSide] ist `false`, wenn rechts von
/// Manny die Kugel steht (Manny links): dann steht die Blase über Manny. [scrollOffset] ist der aktuelle Offset (der Pfad kann nur bis 0
/// zurück). Mit [allowScroll] darf die Platzierung den Pfad scrollen lassen
/// (nur beim Erscheinen der Blase; danach folgt sie Manny nur noch).
///
/// [scrollBottomLimit] ist die Unterkante, bis zu der der Pfad Manny samt
/// Unit beim Scrollen schieben darf, wenn Manny nicht in der Spalte der
/// Button-Gruppe steht (typisch: Oberkante der Nav). Steht Manny in dieser
/// Spalte, gilt weiter die Oberkante der Gruppe. So kann der Pfad bei großer
/// Schrift weit genug nach unten scrollen, damit der Text der Blase ganz
/// sichtbar ist (F-5).
BubblePlacement placeBubble({
  required Rect manny,
  required Size viewport,
  required Rect? cluster,
  required double textScale,
  required BubbleMeasure measure,
  double mannyBelowExtra = 0,
  double scrollOffset = 0,
  bool allowScroll = false,
  double topLimit = kOverlayTopLimit,
  double? scrollBottomLimit,
  bool allowSide = true,
}) {
  final double bottomLimit = bottomLimitFor(viewport, cluster);
  const double margin = CuraSpace.pageMargin;

  // 1. Rechts neben Manny.
  final double spaceRight = viewport.width - margin - manny.right;
  if (allowSide &&
      textScale < CuraSize.bubbleAboveTextScale &&
      MannyBubble.arrowFor(spaceRight) == BubbleArrow.left) {
    final double maxW = math.min(
      CuraComponent.bubbleMaxWidth,
      spaceRight - CuraSpace.s1,
    );
    final Size s = measure(BubbleArrow.left, maxW);
    const double arrowOffset = CuraSpace.s6;
    final double tipY = manny.top + manny.height * _bubbleTipAtManny;
    final Rect r = Rect.fromLTWH(
      manny.right + CuraSpace.s1,
      tipY - arrowOffset - CuraComponent.bubbleArrowBase / 2,
      s.width,
      s.height,
    );
    if (r.top >= topLimit &&
        r.bottom <= bottomLimit + 0.01 &&
        r.right <= viewport.width - margin + 0.01) {
      return BubblePlacement(
        arrow: BubbleArrow.left,
        rect: r,
        arrowOffset: arrowOffset,
      );
    }
  }

  // 2. Über Manny.
  final double maxW = math.min(
    CuraComponent.bubbleMaxWidth,
    viewport.width - 2 * margin,
  );
  final Size s = measure(BubbleArrow.down, maxW);
  final double left = (manny.center.dx - s.width / 2).clamp(
    margin,
    math.max(margin, viewport.width - margin - s.width),
  );
  const double arrowEdge =
      CuraRadius.bubble; // Pfeil bleibt auf der geraden Kante
  final double arrowOffset =
      (manny.center.dx - left - CuraComponent.bubbleArrowBase / 2).clamp(
        arrowEdge,
        math.max(
          arrowEdge,
          s.width - arrowEdge - CuraComponent.bubbleArrowBase,
        ),
      );
  Rect above(double dy) =>
      Rect.fromLTWH(left, manny.top + dy - s.height, s.width, s.height);

  Rect r = above(0);
  if (r.top >= topLimit) {
    return BubblePlacement(
      arrow: BubbleArrow.down,
      rect: r,
      arrowOffset: arrowOffset,
    );
  }

  // 3. Der Pfad scrollt nach unten (Inhalt wandert nach unten, Offset sinkt).
  double down = 0;
  if (allowScroll) {
    final double needed = topLimit - r.top;
    final bool inClusterColumn =
        cluster != null &&
        cluster.left < manny.right + CuraSize.minTargetGap &&
        cluster.right > manny.left - CuraSize.minTargetGap;
    final double scrollLimit = inClusterColumn
        ? bottomLimit
        : (scrollBottomLimit ?? bottomLimit);
    final double room = scrollLimit - (manny.bottom + mannyBelowExtra);
    down = math.max(0, math.min(needed, math.min(scrollOffset, room)));
    r = above(down);
    if (r.top >= topLimit - 0.01) {
      return BubblePlacement(
        arrow: BubbleArrow.down,
        rect: r,
        arrowOffset: arrowOffset,
        scrollOffsetDelta: -down,
      );
    }
  }

  // 4. Begrenzt auf die freie Fläche über Manny, Text scrollt innen.
  final double free = math.max(
    CuraSize.touchTarget + CuraComponent.bubbleArrow,
    manny.top + down - topLimit,
  );
  final double height = math.min(s.height, free);
  return BubblePlacement(
    arrow: BubbleArrow.down,
    rect: Rect.fromLTWH(left, manny.top + down - height, s.width, height),
    arrowOffset: arrowOffset,
    maxBodyHeight: height - CuraComponent.bubbleArrow,
    scrollOffsetDelta: -down,
  );
}
