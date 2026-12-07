// Geometrie des Eisbergs je Phase (Design-Brief v3 7.6, E-V3-1, E-V3-3,
// E-V3-4; Plan Redesign v3, V3-6). Reine Dart-Logik ohne Flutter (Konvention
// 3): Stationen, Spiegelung, Bildplatzierung, Gipfelfahne, Label, Manny,
// Tipp-Zuordnung zum nächsten Mittelpunkt, Szenenhöhe und Scroll-Ziel.
//
// - **Stationen** (E-V3-3): Woche i von N (1 ≤ N ≤ 12) liegt auf Station
//   `round((i − 1) · 11 / (N − 1)) + 1`, bei N = 1 auf Station 12. Nicht
//   belegte Stationen entfallen.
// - **Spiegelung** gerader Phasen (E-V3-4) ist eine Koordinatentransformation
//   x → B − x für Stationen, Gipfel, Fahne, Label und Manny; die Seite des
//   Labels und die Lichtseite für Manny wechseln mit.
// - **Platzierung** (E-V3-1, E-V3-4): Bildbreite 1,628 × B, linke Kante
//   −0,256 × B, Wasserlinie bei 546 dp × B/390 vom oberen Rand der Ansicht.
//   Ist der Platz bis zur Karte unten zu knapp, rückt die Szene nach oben, bis
//   der oberste Inhalt (Fahne, Label) 8 dp unter den Reitern steht; danach
//   scrollt sie.
import 'dart:math' as math;

import '../theme/iceberg_route.dart';

/// Ein Punkt in dp (Szenenkoordinaten: x ab linkem Rand, y ab Oberkante der
/// Szene unter den Reitern).
class IcePoint {
  const IcePoint(this.x, this.y);

  final double x;
  final double y;

  double distanceTo(IcePoint o) =>
      math.sqrt((x - o.x) * (x - o.x) + (y - o.y) * (y - o.y));

  IcePoint shift(double dx, double dy) => IcePoint(x + dx, y + dy);

  @override
  bool operator ==(Object other) =>
      other is IcePoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => '(${x.toStringAsFixed(1)}, ${y.toStringAsFixed(1)})';
}

/// Ein achsenparalleles Rechteck in dp.
class IceRect {
  const IceRect(this.left, this.top, this.right, this.bottom);

  IceRect.fromCenter(IcePoint c, double width, double height)
    : left = c.x - width / 2,
      top = c.y - height / 2,
      right = c.x + width / 2,
      bottom = c.y + height / 2;

  final double left;
  final double top;
  final double right;
  final double bottom;

  double get width => right - left;
  double get height => bottom - top;
  IcePoint get center => IcePoint((left + right) / 2, (top + bottom) / 2);

  IceRect shift(double dx, double dy) =>
      IceRect(left + dx, top + dy, right + dx, bottom + dy);

  IceRect inflate(double d) =>
      IceRect(left - d, top - d, right + d, bottom + d);

  bool contains(IcePoint p) =>
      p.x >= left && p.x <= right && p.y >= top && p.y <= bottom;

  /// Echte Überlappung (Berührung zählt nicht).
  bool overlaps(IceRect o) =>
      left < o.right - 1e-6 &&
      o.left < right - 1e-6 &&
      top < o.bottom - 1e-6 &&
      o.top < bottom - 1e-6;

  /// Überlappt das Rechteck den Kreis um [c] mit Radius [r]?
  bool overlapsCircle(IcePoint c, double r) {
    final double nx = c.x.clamp(left, right);
    final double ny = c.y.clamp(top, bottom);
    final double dx = c.x - nx;
    final double dy = c.y - ny;
    return dx * dx + dy * dy < r * r - 1e-6;
  }

  /// Kleinster Abstand zum Punkt [p] (0 innerhalb).
  double distanceTo(IcePoint p) {
    final double dx = math.max(0, math.max(left - p.x, p.x - right));
    final double dy = math.max(0, math.max(top - p.y, p.y - bottom));
    return math.sqrt(dx * dx + dy * dy);
  }

  /// Nächster Punkt des Rechtecks zu [p].
  IcePoint nearestTo(IcePoint p) =>
      IcePoint(p.x.clamp(left, right), p.y.clamp(top, bottom));

  @override
  String toString() =>
      'IceRect(${left.toStringAsFixed(1)}, ${top.toStringAsFixed(1)}, '
      '${right.toStringAsFixed(1)}, ${bottom.toStringAsFixed(1)})';
}

/// Faktor der Szene: B / 390.
double icebergScale(double width) => width / IcebergRoute.refWidth;

/// Stationen (1-basiert) der Wochen einer Phase mit [weeks] Wochen (E-V3-3).
/// 0 Wochen: keine; mehr als 12 Wochen: keine (der Reiter zeigt den
/// Spielplan).
List<int> icebergStations(int weeks) {
  final int last = IcebergRoute.stations.length;
  if (weeks <= 0 || weeks > last) return const <int>[];
  if (weeks == 1) return <int>[last];
  return <int>[
    for (int i = 1; i <= weeks; i++)
      ((i - 1) * (last - 1) / (weeks - 1)).round() + 1,
  ];
}

/// Mittelpunkte der Wochenknoten einer Phase mit [weeks] Wochen bei
/// Szenenbreite [width] und Wasserlinie [waterline] (Szenenkoordinaten),
/// gespiegelt bei [mirrored].
List<IcePoint> icebergNodeCenters({
  required int weeks,
  required double width,
  required double waterline,
  required bool mirrored,
}) {
  final double k = icebergScale(width);
  return <IcePoint>[
    for (final int s in icebergStations(weeks))
      _place(IcebergRoute.stations[s - 1], k, width, waterline, mirrored),
  ];
}

/// Gipfel (Fuß der Fahne) in Szenenkoordinaten.
IcePoint icebergSummit({
  required double width,
  required double waterline,
  required bool mirrored,
}) => _place(
  IcebergRoute.summit,
  icebergScale(width),
  width,
  waterline,
  mirrored,
);

IcePoint _place(
  IcePt p,
  double k,
  double width,
  double waterline,
  bool mirrored,
) {
  final double x = p.$1 * k;
  return IcePoint(mirrored ? width - x : x, waterline + p.$2 * k);
}

/// Bildrechteck (E-V3-1) **ungespiegelt**; die Ansicht spiegelt die ganze
/// Bildebene mit `Transform.flip` um die Szenenmitte.
IceRect icebergImageRect({required double width, required double waterline}) {
  final double w = width * IcebergRoute.imageWidthFactor;
  final double h = w * IcebergRoute.imageAspect;
  final double left = width * IcebergRoute.imageLeftFactor;
  final double top = waterline - h * IcebergRoute.imageWaterline;
  return IceRect(left, top, left + w, top + h);
}

/// Spiegelt ein Rechteck an der Szenenmitte.
IceRect mirrorRect(IceRect r, double width) =>
    IceRect(width - r.right, r.top, width - r.left, r.bottom);

/// Fahne am Gipfel: sichtbare Fläche (Mast und Tuch nach rechts) und
/// Treffer (48 × 48 um die Mitte des Tuchs).
class SummitFlag {
  const SummitFlag({
    required this.foot,
    required this.bounds,
    required this.hit,
  });

  /// Fuß des Mastes (= Gipfel).
  final IcePoint foot;

  /// Mast und Tuch.
  final IceRect bounds;

  /// Treffer-Rechteck.
  final IceRect hit;

  /// Mitte des Tuchs (Anker der Leitlinie, Mittelpunkt für die Tipp-Zuordnung).
  IcePoint get cloth => IcePoint(
    foot.x + IcebergMetrics.clothWidth / 2,
    foot.y - IcebergMetrics.mastHeight + IcebergMetrics.clothHeight / 2,
  );
}

SummitFlag summitFlag(IcePoint summit) {
  const double mh = IcebergMetrics.mastHeight;
  final IceRect bounds = IceRect(
    summit.x - IcebergMetrics.mast / 2,
    summit.y - mh,
    summit.x + IcebergMetrics.clothWidth,
    summit.y,
  );
  final IcePoint cloth = IcePoint(
    summit.x + IcebergMetrics.clothWidth / 2,
    summit.y - mh + IcebergMetrics.clothHeight / 2,
  );
  return SummitFlag(
    foot: summit,
    bounds: bounds,
    hit: IceRect.fromCenter(cloth, IcebergMetrics.hit, IcebergMetrics.hit),
  );
}

/// Seite eines Labels.
enum LabelSide { left, right }

/// Lage eines Labels mit Leitlinie.
class LabelPlacement {
  const LabelPlacement({
    required this.rect,
    required this.side,
    required this.leaderFrom,
    required this.leaderTo,
    required this.collides,
  });

  final IceRect rect;
  final LabelSide side;

  /// Leitlinie vom Label zur Fahne.
  final IcePoint leaderFrom;
  final IcePoint leaderTo;

  /// Keine Lage ohne Überdeckung gefunden (bestmögliche Lage).
  final bool collides;

  double get leader => leaderFrom.distanceTo(leaderTo);

  LabelPlacement shift(double dx, double dy) => LabelPlacement(
    rect: rect.shift(dx, dy),
    side: side,
    leaderFrom: leaderFrom.shift(dx, dy),
    leaderTo: leaderTo.shift(dx, dy),
    collides: collides,
  );
}

/// Ein Hindernis für Labels: Kreis (Knoten) oder Rechteck (Manny, Fahne).
class LabelObstacles {
  const LabelObstacles({
    this.circles = const <(IcePoint, double)>[],
    this.rects = const <IceRect>[],
  });

  final List<(IcePoint, double)> circles;
  final List<IceRect> rects;

  bool hit(IceRect r) =>
      circles.any(((IcePoint, double) c) => r.overlapsCircle(c.$1, c.$2)) ||
      rects.any((IceRect o) => r.overlaps(o));
}

/// Label an der Gipfelfahne (Brief 7.6): auf der bevorzugten Seite
/// ([preferred], Schattenseite), senkrecht mittig zum Tuch, Leitlinie 12 dp.
/// Überdeckt es ein Hindernis, rückt es in 8-dp-Schritten nach oben; wird die
/// Leitlinie länger als 24 dp, wechselt es die Seite. Seitlich bleibt es 8 dp
/// vom Rand ([width]).
///
/// [anchorHeight] (E-V3-7, 3.3): Ein Label, das auf zwei Zeilen umbricht,
/// behält die Oberkante des einzeiligen Labels (Höhe [anchorHeight]) und
/// wächst nach unten; die Leitlinie bleibt am Tuch. Ohne Angabe gilt
/// [labelHeight] (mittig zum Tuch).
LabelPlacement placeSummitLabel({
  required SummitFlag flag,
  required double labelWidth,
  required double labelHeight,
  required LabelSide preferred,
  required double width,
  required LabelObstacles obstacles,
  double? anchorHeight,
}) {
  final double centerHeight = anchorHeight ?? labelHeight;
  LabelPlacement at(LabelSide side, double up) {
    final IcePoint anchor = side == LabelSide.right
        ? IcePoint(flag.bounds.right, flag.cloth.y)
        : IcePoint(flag.foot.x, flag.cloth.y);
    double left = side == LabelSide.right
        ? anchor.x + IcebergMetrics.leaderStart
        : anchor.x - IcebergMetrics.leaderStart - labelWidth;
    left = left.clamp(
      IcebergMetrics.edge,
      math.max(IcebergMetrics.edge, width - IcebergMetrics.edge - labelWidth),
    );
    final double top = anchor.y - centerHeight / 2 - up;
    final IceRect rect = IceRect(
      left,
      top,
      left + labelWidth,
      top + labelHeight,
    );
    final IcePoint from = rect.nearestTo(anchor);
    return LabelPlacement(
      rect: rect,
      side: side,
      leaderFrom: from,
      leaderTo: anchor,
      collides: false,
    );
  }

  bool ok(LabelPlacement p) =>
      !obstacles.hit(p.rect) &&
      !p.rect.overlaps(flag.bounds) &&
      p.leader <= IcebergMetrics.leaderMax + 1e-6;

  final LabelSide other = preferred == LabelSide.right
      ? LabelSide.left
      : LabelSide.right;
  // Das umbrechende Label (E-V3-7) steht zuerst **neben** der Fahne: Drückt
  // der Rand es über die Fahne (es stünde darüber), versucht es vorher die
  // andere Seite. Labels ohne [anchorHeight] bleiben beim bisherigen Weg.
  bool beside(LabelPlacement p) =>
      p.rect.right <= flag.bounds.left + 1e-6 ||
      p.rect.left >= flag.bounds.right - 1e-6;
  final List<bool Function(LabelPlacement)> passes =
      <bool Function(LabelPlacement)>[
        if (anchorHeight != null) (LabelPlacement p) => ok(p) && beside(p),
        ok,
      ];
  for (final bool Function(LabelPlacement) accept in passes) {
    for (final LabelSide side in <LabelSide>[preferred, other]) {
      for (double up = 0; ; up += IcebergMetrics.labelStep) {
        final LabelPlacement p = at(side, up);
        if (p.leader > IcebergMetrics.leaderMax + 1e-6) break;
        if (accept(p)) return p;
      }
    }
  }
  final LabelPlacement best = at(preferred, 0);
  return LabelPlacement(
    rect: best.rect,
    side: best.side,
    leaderFrom: best.leaderFrom,
    leaderTo: best.leaderTo,
    collides: true,
  );
}

/// Größe Mannys: sichtbare Figur und Trefferrand (wie
/// `MannyIllustration.tapInsets`: links, oben, rechts; unten nichts).
class MannyBox {
  const MannyBox({
    required this.width,
    required this.height,
    required this.feetFromTop,
    required this.insetX,
    required this.insetTop,
  });

  final double width;
  final double height;

  /// Abstand der Fußlinie von der Oberkante.
  final double feetFromTop;
  final double insetX;
  final double insetTop;
}

/// Lage Mannys: sichtbare Figur und Trefferfläche.
class MannyPlacement {
  const MannyPlacement({
    required this.rect,
    required this.hit,
    required this.lightSide,
    required this.collides,
  });

  final IceRect rect;
  final IceRect hit;

  /// Steht auf der Lichtseite (links ungespiegelt, rechts gespiegelt).
  final bool lightSide;
  final bool collides;

  MannyPlacement shift(double dx, double dy) => MannyPlacement(
    rect: rect.shift(dx, dy),
    hit: hit.shift(dx, dy),
    lightSide: lightSide,
    collides: collides,
  );
}

/// Manny neben dem aktuellen Knoten (E-V3-1, E-V3-4): auf der Lichtseite
/// (links, gespiegelt rechts), Füße auf Höhe der Unterkante des Knotens. Ist
/// dort kein Platz (Rand oder Abstand ≥ 8 dp zu anderen Tap-Zielen), rückt er
/// in 8-dp-Schritten weiter weg, dann auf die andere Seite.
MannyPlacement placeManny({
  required IcePoint anchor,
  required double anchorRadius,
  required MannyBox box,
  required bool mirrored,
  required double width,
  required List<IceRect> targets,
  bool Function(IcePoint feet)? standable,
}) {
  bool stands(MannyPlacement p) =>
      standable == null ||
      standable(
        IcePoint(
          (p.rect.left + p.rect.right) / 2,
          p.rect.bottom - (box.height - box.feetFromTop),
        ),
      );
  MannyPlacement at(bool left, double shift, [double lift = 0]) {
    final double gap = anchorRadius + IcebergMetrics.mannyAir + shift;
    final double x = left ? anchor.x - gap - box.width : anchor.x + gap;
    final double y = anchor.y + anchorRadius - box.feetFromTop - lift;
    final IceRect rect = IceRect(x, y, x + box.width, y + box.height);
    final IceRect hit = IceRect(
      rect.left - box.insetX,
      rect.top - box.insetTop,
      rect.right + box.insetX,
      rect.bottom,
    );
    return MannyPlacement(
      rect: rect,
      hit: hit,
      lightSide: left != mirrored,
      collides: false,
    );
  }

  bool ok(MannyPlacement p) =>
      p.hit.left >= -1e-6 &&
      p.hit.right <= width + 1e-6 &&
      stands(p) &&
      !targets.any(
        (IceRect t) => p.hit.overlaps(t.inflate(IcebergMetrics.targetGap)),
      );

  bool inside(MannyPlacement p) =>
      p.hit.left >= -1e-6 && p.hit.right <= width + 1e-6;
  bool touches(MannyPlacement p) =>
      targets.any((IceRect t) => p.hit.overlaps(t));
  bool covers(MannyPlacement p) => targets.any(
    (IceRect t) => p.rect.overlapsCircle(
      t.center,
      IcebergMetrics.nodeCurrentVisibleRadius,
    ),
  );

  final bool lightLeft = !mirrored;
  final List<MannyPlacement> all = <MannyPlacement>[
    for (final double lift in IcebergMetrics.mannyLifts)
      for (final bool left in <bool>[lightLeft, !lightLeft])
        for (
          double s = 0;
          s <= IcebergMetrics.mannyMaxShift + 1e-6;
          s += IcebergMetrics.mannyStep
        )
          at(left, s, lift),
  ];
  for (final MannyPlacement p in all) {
    if (ok(p)) return p;
  }
  // Kein Platz mit vollem Abstand (sehr schmale Szene oder viele Wochen):
  // im Bild, ohne fremde Treffer; sonst ohne einen Knoten zu verdecken.
  final MannyPlacement best =
      all
          .where((MannyPlacement p) => inside(p) && stands(p) && !touches(p))
          .firstOrNull ??
      all
          .where((MannyPlacement p) => inside(p) && stands(p) && !covers(p))
          .firstOrNull ??
      all.where((MannyPlacement p) => inside(p) && !covers(p)).firstOrNull ??
      all.where(inside).firstOrNull ??
      at(lightLeft, 0);
  return MannyPlacement(
    rect: best.rect,
    hit: best.hit,
    lightSide: best.lightSide,
    collides: true,
  );
}

/// Steht ein Punkt (Szenenkoordinaten bei Wasserlinie [waterline]) auf dem
/// Eis? Über der Wasserlinie innerhalb des Umrisses des Code-Eisbergs (er ist
/// schmaler als das Bild, also liegt der Punkt dann auch auf dem Bild), an
/// oder unter der Wasserlinie (Band an der Wasserlinie) immer.
bool icebergStandable(
  IcePoint p, {
  required double width,
  required double waterline,
  required bool mirrored,
}) {
  final double k = icebergScale(width);
  final double x = (mirrored ? width - p.x : p.x) / k;
  final double y = (p.y - waterline) / k;
  if (y >= -IcebergRoute.seaAboveWaterline) return true;
  final List<IcePt> poly = IcebergRoute.codeOutline;
  bool inside = false;
  for (int i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    final IcePt a = poly[i];
    final IcePt b = poly[j];
    if ((a.$2 > y) != (b.$2 > y) &&
        x < (b.$1 - a.$1) * (y - a.$2) / (b.$2 - a.$2) + a.$1) {
      inside = !inside;
    }
  }
  return inside;
}

/// Hit-Areas der Knoten (48 × 48): mittig um den Knoten, aber so weit (höchstens
/// bis der sichtbare Knoten am Rand der Fläche liegt) voneinander und von den
/// festen Flächen [fixed] (Fahne) weggerückt, dass zwischen ihnen 8 dp frei
/// bleiben, wo die Lage das zulässt (UI-V3-66). Wo es nicht reicht (viele
/// Wochen, schmale Szene), bleiben sie überlappend; dann gilt der Tipp dem
/// nächsten Mittelpunkt (E-V3-3).
List<IceRect> spreadNodeHits({
  required List<IcePoint> centers,
  required List<double> radii,
  List<IceRect> fixed = const <IceRect>[],
}) {
  const double half = IcebergMetrics.hit / 2;
  const double gap = IcebergMetrics.targetGap;
  final int n = centers.length;
  final List<double> dx = List<double>.filled(n, 0);
  final List<double> dy = List<double>.filled(n, 0);
  IceRect rectOf(int i) => IceRect.fromCenter(
    centers[i].shift(dx[i], dy[i]),
    IcebergMetrics.hit,
    IcebergMetrics.hit,
  );
  double limit(int i) => math.max(0, half - radii[i]);
  void nudge(int i, double ox, double oy) {
    final double l = limit(i);
    dx[i] = (dx[i] + ox).clamp(-l, l);
    dy[i] = (dy[i] + oy).clamp(-l, l);
  }

  (double, double) gaps(IceRect a, IceRect b) => (
    math.max(b.left - a.right, a.left - b.right),
    math.max(b.top - a.bottom, a.top - b.bottom),
  );

  for (int round = 0; round < 40; round++) {
    bool moved = false;
    for (int i = 0; i < n; i++) {
      for (int j = i + 1; j <= n - 1 + fixed.length; j++) {
        final IceRect a = rectOf(i);
        final bool other = j < n;
        final IceRect b = other ? rectOf(j) : fixed[j - n];
        final (double gx, double gy) = gaps(a, b);
        if (math.max(gx, gy) >= gap - 1e-6) continue;
        // Entlang der Achse mit dem größeren Abstand auseinanderrücken.
        final bool alongX = gx >= gy;
        final double need = gap - (alongX ? gx : gy) + 0.01;
        final double sign = alongX
            ? (a.center.x <= b.center.x ? -1 : 1)
            : (a.center.y <= b.center.y ? -1 : 1);
        final double share = other ? need / 2 : need;
        final double before = alongX ? dx[i] : dy[i];
        if (alongX) {
          nudge(i, sign * share, 0);
        } else {
          nudge(i, 0, sign * share);
        }
        if (other) {
          if (alongX) {
            nudge(j, -sign * share, 0);
          } else {
            nudge(j, 0, -sign * share);
          }
        }
        if ((alongX ? dx[i] : dy[i]) != before) moved = true;
      }
    }
    if (!moved) break;
  }
  return <IceRect>[for (int i = 0; i < n; i++) rectOf(i)];
}

/// Index des Tap-Ziels, dessen Treffer [tap] enthält und dessen Mittelpunkt am
/// nächsten liegt (E-V3-3); `null`, wenn keiner [tap] enthält.
int? nearestTarget({
  required List<IcePoint> centers,
  required List<IceRect> hits,
  required IcePoint tap,
}) {
  int? best;
  double bestD = double.infinity;
  for (int i = 0; i < centers.length; i++) {
    if (!hits[i].contains(tap)) continue;
    final double d = centers[i].distanceTo(tap);
    if (d < bestD) {
      bestD = d;
      best = i;
    }
  }
  return best;
}

/// Scroll-Ziel: der aktuelle Knoten ([anchorY], Szenenkoordinaten) steht in
/// der Mitte des sichtbaren Bereichs ([visibleHeight], von der Oberkante der
/// Szene bis zur Karte unten), soweit der Scrollweg es zulässt.
double icebergScrollOffset({
  required double anchorY,
  required double visibleHeight,
  required double contentHeight,
  required double pageHeight,
}) {
  final double max = math.max(0, contentHeight - pageHeight);
  return (anchorY - visibleHeight * IcebergMetrics.scrollAnchor).clamp(0, max);
}

/// Eingaben einer Szene.
class IcebergSceneSpec {
  const IcebergSceneSpec({
    required this.width,
    required this.topInset,
    required this.pageHeight,
    required this.bottomReserve,
    required this.weeks,
    required this.mirrored,
    this.currentNode,
    this.summitCurrent = false,
    this.labelWidth,
    this.labelHeight,
    this.labelAnchorHeight,
    this.manny,
    this.listHeight = 0,
  });

  /// Szenenbreite B.
  final double width;

  /// Oberkante der Szene in der Ansicht (Kopf plus Reiter).
  final double topInset;

  /// Höhe der Szenenfläche (unter den Reitern bis zum unteren Rand).
  final double pageHeight;

  /// Platz unten für Karte, Leiste und Abstände (von [pageHeight] abgezogen).
  final double bottomReserve;

  /// Wochen der Phase (0 bis 12).
  final int weeks;
  final bool mirrored;

  /// Index des aktuellen Wochenknotens (0-basiert); `null`, wenn keiner.
  final int? currentNode;

  /// Der Phasen-Abschluss ist heute dran (Manny an der Fahne).
  final bool summitCurrent;

  /// Größe des Labels; `null` = keine Labels (Liste ab 130 %).
  final double? labelWidth;
  final double? labelHeight;

  /// Höhe des einzeiligen Labels, wenn das Label auf zwei Zeilen umbricht
  /// (E-V3-7: Oberkante bleibt, der Rest wächst nach unten); `null` = mittig
  /// zum Tuch wie bisher.
  final double? labelAnchorHeight;

  /// Manny; `null` = nicht in diesem Reiter.
  final MannyBox? manny;

  /// Höhe der Meilenstein-Liste unter der Szene (0 = keine).
  final double listHeight;
}

/// Ergebnis: alles in Szenenkoordinaten (Ursprung unter den Reitern).
class IcebergSceneLayout {
  const IcebergSceneLayout({
    required this.width,
    required this.scale,
    required this.waterline,
    required this.image,
    required this.nodes,
    required this.nodeHits,
    required this.flag,
    required this.label,
    required this.manny,
    required this.listTop,
    required this.contentHeight,
    required this.visibleHeight,
    required this.scrollOffset,
    required this.mirrored,
  });

  final double width;
  final double scale;
  final double waterline;

  /// Bild ungespiegelt (siehe [icebergImageRect]).
  final IceRect image;
  final List<IcePoint> nodes;
  final List<IceRect> nodeHits;
  final SummitFlag flag;
  final LabelPlacement? label;
  final MannyPlacement? manny;

  /// Oberkante der Meilenstein-Liste (gilt nur mit Liste).
  final double listTop;

  /// Höhe des Scrollinhalts (mindestens die Seitenhöhe).
  final double contentHeight;

  /// Sichtbarer Bereich über der Karte unten.
  final double visibleHeight;

  /// Scroll-Ziel beim Öffnen.
  final double scrollOffset;
  final bool mirrored;

  /// Mittelpunkte aller Tap-Ziele: Knoten, dann die Fahne (Mitte des Tuchs).
  List<IcePoint> get targetCenters => <IcePoint>[...nodes, flag.cloth];
  List<IceRect> get targetHits => <IceRect>[...nodeHits, flag.hit];

  /// Index des getippten Ziels (Knoten 0…N−1, Fahne N) oder `null`.
  int? targetAt(IcePoint tap) =>
      nearestTarget(centers: targetCenters, hits: targetHits, tap: tap);

  /// Lage des aktuellen Ankers (Knoten oder Fahne) in Anteilen der sichtbaren
  /// Höhe nach dem Scroll-Ziel.
  double anchorFraction(IcePoint anchor) =>
      (anchor.y - scrollOffset) / visibleHeight;
}

/// Rechnet die Szene einer Phase (siehe Kopf der Datei).
IcebergSceneLayout layoutIcebergScene(IcebergSceneSpec s) {
  final double k = icebergScale(s.width);
  // 1. Alles relativ zur Wasserlinie 0.
  final List<IcePoint> nodes0 = icebergNodeCenters(
    weeks: s.weeks,
    width: s.width,
    waterline: 0,
    mirrored: s.mirrored,
  );
  final SummitFlag flag0 = summitFlag(
    icebergSummit(width: s.width, waterline: 0, mirrored: s.mirrored),
  );
  double radiusOf(int i) => i == s.currentNode
      ? IcebergMetrics.nodeCurrentVisibleRadius
      : IcebergMetrics.nodeVisibleRadius;
  final List<IceRect> hits0 = spreadNodeHits(
    centers: nodes0,
    radii: <double>[for (int i = 0; i < nodes0.length; i++) radiusOf(i)],
    fixed: <IceRect>[flag0.hit],
  );

  MannyPlacement? manny0;
  final MannyBox? box = s.manny;
  if (box != null) {
    final int? cur = s.currentNode;
    final bool onNode = cur != null && cur >= 0 && cur < nodes0.length;
    if (onNode || s.summitCurrent) {
      manny0 = placeManny(
        anchor: onNode ? nodes0[cur] : flag0.foot,
        anchorRadius: onNode
            ? IcebergMetrics.nodeCurrentRadius + IcebergMetrics.nodeBorder
            : IcebergMetrics.nodeVisibleRadius,
        box: box,
        mirrored: s.mirrored,
        width: s.width,
        targets: <IceRect>[...hits0, flag0.hit],
        standable: (IcePoint feet) => icebergStandable(
          feet,
          width: s.width,
          waterline: 0,
          mirrored: s.mirrored,
        ),
      );
    }
  }

  LabelPlacement? label0;
  final double? lw = s.labelWidth;
  final double? lh = s.labelHeight;
  if (lw != null && lh != null) {
    label0 = placeSummitLabel(
      flag: flag0,
      labelWidth: lw,
      labelHeight: lh,
      // Schattenseite: rechts ungespiegelt, links gespiegelt (E-V3-1, h6).
      preferred: s.mirrored ? LabelSide.left : LabelSide.right,
      width: s.width,
      anchorHeight: s.labelAnchorHeight,
      obstacles: LabelObstacles(
        circles: <(IcePoint, double)>[
          for (int i = 0; i < nodes0.length; i++)
            (nodes0[i], radiusOf(i) + IcebergMetrics.nodeBorder),
        ],
        rects: <IceRect>[?manny0?.rect],
      ),
    );
  }

  // 2. Oberster und unterster Inhalt relativ zur Wasserlinie.
  double top = math.min(flag0.bounds.top, flag0.hit.top);
  double bottom = flag0.bounds.bottom;
  // Mit den Hit-Areas: auch der Treffer bleibt frei von Reitern und Karte.
  for (int i = 0; i < nodes0.length; i++) {
    top = math.min(top, math.min(nodes0[i].y - radiusOf(i), hits0[i].top));
    bottom = math.max(
      bottom,
      math.max(nodes0[i].y + radiusOf(i), hits0[i].bottom),
    );
  }
  if (label0 != null) top = math.min(top, label0.rect.top);
  // Das nach unten wachsende Label (E-V3-7) zählt auch nach unten mit (bei
  // Phasen ohne Wochen kann es unter den Gipfel reichen).
  if (label0 != null && s.labelAnchorHeight != null) {
    bottom = math.max(bottom, label0.rect.bottom);
  }
  if (manny0 != null) {
    top = math.min(top, manny0.hit.top);
    bottom = math.max(bottom, manny0.rect.bottom);
  }
  final double list = s.listHeight > 0
      ? IcebergMetrics.targetGap + s.listHeight
      : 0;

  // 3. Wasserlinie: Vorgabe, nach oben bis die Karte frei bleibt, aber nie so
  // weit, dass der oberste Inhalt unter die Reiter rückt.
  final double ideal =
      (IcebergRoute.refWaterline + IcebergRoute.sceneShift) * k - s.topInset;
  final double fit =
      s.pageHeight - s.bottomReserve - IcebergMetrics.targetGap - bottom - list;
  final double lower = IcebergMetrics.topClearance - top;
  final double w = math.max(lower, math.min(ideal, fit));
  final double content = math.max(
    s.pageHeight,
    w + bottom + list + IcebergMetrics.targetGap + s.bottomReserve,
  );
  final double visible = math.max(1, s.pageHeight - s.bottomReserve);

  final List<IcePoint> nodes = <IcePoint>[
    for (final IcePoint p in nodes0) p.shift(0, w),
  ];
  final SummitFlag flag = summitFlag(flag0.foot.shift(0, w));
  final MannyPlacement? manny = manny0?.shift(0, w);
  final int? cur = s.currentNode;
  final IcePoint? anchor = cur != null && cur >= 0 && cur < nodes.length
      ? nodes[cur]
      : s.summitCurrent
      ? flag.foot
      : null;
  final double offset = anchor == null
      ? 0
      : icebergScrollOffset(
          anchorY: anchor.y,
          visibleHeight: visible,
          contentHeight: content,
          pageHeight: s.pageHeight,
        );
  return IcebergSceneLayout(
    width: s.width,
    scale: k,
    waterline: w,
    image: icebergImageRect(width: s.width, waterline: w),
    nodes: nodes,
    nodeHits: <IceRect>[for (final IceRect r in hits0) r.shift(0, w)],
    flag: flag,
    label: label0?.shift(0, w),
    manny: manny,
    listTop: w + bottom + IcebergMetrics.targetGap,
    contentHeight: content,
    visibleHeight: visible,
    scrollOffset: offset,
    mirrored: s.mirrored,
  );
}
