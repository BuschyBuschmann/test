// Painter des Eisbergs (Design-Brief v3 3.7, 4, 7.6; E-V3-1, E-V3-3, E-V3-4):
// Himmel, Meer, Code-Eisberg (Rückfall und Hoher Kontrast), Route mit
// Knoten (`RouteNode`) und Gipfelfahne (`CampFlag`) sowie die Scholle des
// Reiters „Ziel“. Verläufe sind hier erlaubt (Brief 3.1: Tonverläufe innerhalb
// eines Farbtons; Plan 9). Alle Farben stehen in [IcebergColors] bzw.
// `SkyTokens`; sie hängen nicht vom Thema ab, weil das Eis hell bleibt.
import 'dart:ui' show PathMetric;

import 'package:flutter/rendering.dart';

import '../logic/world_time.dart' show WorldPhase;
import 'cura_colors.dart';
import 'cura_icons.dart';
import 'iceberg_route.dart';
import 'sky_tokens.dart';

/// Farben über Himmel, Bild und Meer (themenunabhängig, Plan AN-2).
abstract final class IcebergColors {
  /// Plakette über dem Himmel (Label, Chips, Ausblick): immer weiß mit
  /// dunklem Text (Brief 3.7).
  static const Color plaque = SkyTokens.labelPlaque;
  static const Color plaqueText = SkyTokens.labelText;

  /// Zeile 2 der Plakette und Leitlinie: `text2` hell.
  static Color get plaqueText2 => CuraColors.light.text2;

  /// Leitlinie vom Label zur Fahne: liegt auf dem Himmel, deshalb in der
  /// Untertitelfarbe der Phase (tags `text2` hell, nachts hell; ≥ 3:1).
  static Color leaderOn(WorldPhase phase) => SkyTokens.of(phase).subtitle;

  /// Mast der Gipfelfahne vor dem Himmel: tags `#17222C`, nachts hell.
  static Color mastOn(WorldPhase phase) => SkyTokens.of(phase).darken
      ? SkyTokens.of(phase).subtitle
      : SkyTokens.summitFlagBorder;

  /// Rand im Hohen Kontrast für Labels und Knoten (2 dp, Brief 3.6).
  static const Color hcEdge = SkyTokens.nodeCurrentBorder;

  // Code-Eisberg (b2): Lichtseite, Schattenseite, Facetten, Kanten.
  static const Color litTop = Color(0xFFFFFFFF);
  static const Color litBottom = Color(0xFFE9F2F8);
  static const Color shadeTop = Color(0xFFB7D3E6);
  static const Color shadeBottom = Color(0xFF8DB7D4);
  static const List<Color> litFacets = <Color>[
    Color(0xFFF1F6FA),
    Color(0xFFF6FAFC),
    Color(0xFFF3F8FB),
    Color(0xFFEDF4F9),
  ];
  static const List<Color> shadeFacets = <Color>[
    Color(0xFFA6C8DF),
    Color(0xFFC6DCEB),
    Color(0xFF9FC2DB),
    Color(0xFFB3D0E4),
  ];
  static const Color snow = Color(0xFFFFFFFF);
  static const Color snowEdge = Color(0xFFDCEAF3);
  static const Color outline = Color(0xFF6E9CBF);
  static const Color underwaterTop = Color(0xD95FA3CF);
  static const Color underwaterBottom = Color(0x000E5A97);
  static const Color foam = Color(0xE6FFFFFF);

  // Scholle (E-V3-4, h6).
  static const Color floeTop = Color(0xFFFFFFFF);
  static const Color floeSide = Color(0xFFBFDDF0);
  static const Color floeEdge = Color(0xFF6E9CBF);
}

/// Strichstärken des Code-Eisbergs und der Scholle.
abstract final class IcebergStrokes {
  static const double outline = 1.25;
  static const double snowEdge = 1;
  static const double foam = 2.5;
}

/// Himmel der Tageszeit: voll flächig, Tonverlauf oben → unten; im Hohen
/// Kontrast einfarbig (obere Farbe, Brief 3.6). Kein Übergang zwischen den
/// Phasen (3.7): ein neuer Himmel zeichnet sofort.
class SkyPainter extends CustomPainter {
  const SkyPainter({required this.phase, required this.highContrast});

  final WorldPhase phase;
  final bool highContrast;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect r = Offset.zero & size;
    canvas.drawRect(
      r,
      Paint()
        ..shader = SkyTokens.of(phase)
            .gradient(highContrast: highContrast)
            .createShader(r),
    );
  }

  @override
  bool shouldRepaint(SkyPainter old) =>
      old.phase != phase || old.highContrast != highContrast;
}

/// Meer im Code (E-V3-1): ab [top] bis zum unteren Rand, Tonverlauf in einem
/// Farbton; nachts abgedunkelt wie das Bild, im Hohen Kontrast einfarbig.
class SeaPainter extends CustomPainter {
  const SeaPainter({
    required this.top,
    required this.phase,
    required this.highContrast,
  });

  final double top;
  final WorldPhase phase;
  final bool highContrast;

  @override
  void paint(Canvas canvas, Size size) {
    if (top >= size.height) return;
    final Rect r = Rect.fromLTRB(0, top, size.width, size.height);
    canvas.drawRect(
      r,
      Paint()
        ..shader = SkyTokens.seaGradient(
          phase,
          highContrast: highContrast,
        ).createShader(r),
    );
  }

  @override
  bool shouldRepaint(SeaPainter old) =>
      old.top != top || old.phase != phase || old.highContrast != highContrast;
}

Offset _pt(IcePt p, double k, double waterline) =>
    Offset(p.$1 * k, waterline + p.$2 * k);

Path _poly(List<IcePt> pts, double k, double waterline) {
  final Path path = Path()
    ..moveTo(_pt(pts.first, k, waterline).dx, _pt(pts.first, k, waterline).dy);
  for (final IcePt p in pts.skip(1)) {
    final Offset o = _pt(p, k, waterline);
    path.lineTo(o.dx, o.dy);
  }
  return path..close();
}

/// Code-Eisberg (Brief 7.6, Rückfall und Hoher Kontrast): Form aus b2, so
/// gesetzt, dass Gipfel und Wasserlinie auf denen des Bildes liegen
/// (`iceberg_route.dart`). Gezeichnet **ungespiegelt**; die Ansicht spiegelt
/// gerade Phasen mit `Transform.flip`. Im Hohen Kontrast ohne Verläufe.
class CodeIcebergPainter extends CustomPainter {
  const CodeIcebergPainter({
    required this.waterline,
    required this.highContrast,
  });

  final double waterline;
  final bool highContrast;

  @override
  void paint(Canvas canvas, Size size) {
    final double k = size.width / IcebergRoute.refWidth;
    final double w = waterline;
    // Unterwasserteil.
    final List<IcePt> u = IcebergRoute.codeUnderwater;
    final Path under = Path()..moveTo(_pt(u[0], k, w).dx, _pt(u[0], k, w).dy);
    for (int i = 1; i + 2 < u.length; i += 3) {
      final Offset a = _pt(u[i], k, w);
      final Offset b = _pt(u[i + 1], k, w);
      final Offset c = _pt(u[i + 2], k, w);
      under.cubicTo(a.dx, a.dy, b.dx, b.dy, c.dx, c.dy);
    }
    under.close();
    final Rect ub = under.getBounds();
    canvas.drawPath(
      under,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            IcebergColors.underwaterTop,
            highContrast
                ? IcebergColors.underwaterTop
                : IcebergColors.underwaterBottom,
          ],
        ).createShader(ub),
    );

    // Über Wasser: Lichtseite, Schattenseite und Facetten im Umriss.
    final Path body = _poly(IcebergRoute.codeOutline, k, w);
    final Rect bb = body.getBounds();
    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          colors: <Color>[
            IcebergColors.litTop,
            highContrast ? IcebergColors.litTop : IcebergColors.litBottom,
          ],
        ).createShader(bb),
    );
    canvas.save();
    canvas.clipPath(body);
    canvas.drawPath(
      _poly(IcebergRoute.codeShade, k, w),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            IcebergColors.shadeTop,
            highContrast ? IcebergColors.shadeTop : IcebergColors.shadeBottom,
          ],
        ).createShader(bb),
    );
    for (int i = 0; i < IcebergRoute.codeLitFacets.length; i++) {
      canvas.drawPath(
        _poly(IcebergRoute.codeLitFacets[i], k, w),
        Paint()..color = IcebergColors.litFacets[i],
      );
    }
    for (int i = 0; i < IcebergRoute.codeShadeFacets.length; i++) {
      canvas.drawPath(
        _poly(IcebergRoute.codeShadeFacets[i], k, w),
        Paint()..color = IcebergColors.shadeFacets[i],
      );
    }
    canvas.restore();
    for (final List<IcePt> s in IcebergRoute.codeSnow) {
      final Path p = _poly(s, k, w);
      canvas.drawPath(p, Paint()..color = IcebergColors.snow);
      canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = IcebergStrokes.snowEdge
          ..color = IcebergColors.snowEdge,
      );
    }
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = IcebergStrokes.outline
        ..strokeJoin = StrokeJoin.round
        ..color = IcebergColors.outline,
    );
    // Schaumlinie an der Wasserlinie.
    canvas.drawLine(
      Offset(IcebergRoute.codeOutline.first.$1 * k, w),
      Offset(IcebergRoute.codeOutline.last.$1 * k, w),
      Paint()
        ..strokeWidth = IcebergStrokes.foam
        ..strokeCap = StrokeCap.round
        ..color = IcebergColors.foam,
    );
  }

  @override
  bool shouldRepaint(CodeIcebergPainter old) =>
      old.waterline != waterline || old.highContrast != highContrast;
}

/// Scholle im Reiter „Ziel“ (E-V3-4): Code-Polygon wie der Rückfall, Mitte bei
/// [centerX], Meereslinie bei [seaLine].
class FloePainter extends CustomPainter {
  const FloePainter({required this.seaLine, required this.centerX});

  final double seaLine;
  final double centerX;

  @override
  void paint(Canvas canvas, Size size) {
    final double k = size.width / IcebergRoute.refWidth;
    canvas.save();
    canvas.translate(centerX - IcebergRoute.floeCenterX * k, 0);
    canvas.drawPath(
      _poly(IcebergRoute.floeSide, k, seaLine),
      Paint()..color = IcebergColors.floeSide,
    );
    final Path top = _poly(IcebergRoute.floeTop, k, seaLine);
    canvas.drawPath(top, Paint()..color = IcebergColors.floeTop);
    canvas.drawPath(
      top,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = IcebergStrokes.outline
        ..color = IcebergColors.floeEdge,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(FloePainter old) =>
      old.seaLine != seaLine || old.centerX != centerX;
}

/// Aussehen eines Wochenknotens (Brief 4, E-V3-1); `skipped` ist „ausgelassen“
/// (E-V3-7, 3.2): weiß, Rand 2 dp gestrichelt `#40566A`, ↷ statt der Zahl.
enum NodeLook { done, current, open, skipped }

/// Aussehen der Gipfelfahne (E-V3-2, E-V3-4); `skipped`: Abschluss
/// ausgelassen (E-V3-7, 3.3): Tuch weiß mit gestricheltem Rand 1,5 dp.
enum FlagLook { open, today, done, skipped }

/// Strichmaße für „ausgelassen“ (E-V3-7, 2: wie `DashedBorder`): bei 2 dp
/// Stärke Strich 4,5 / Lücke 3, bei 1,5 dp Strich 3 / Lücke 2,5. Das Muster
/// wird auf den Umfang gleichmäßig verteilt (keine Stoßstelle).
abstract final class IcebergSkipDash {
  static const double nodeOn = 4.5;
  static const double nodeOff = 3;
  static const double clothOn = 3;
  static const double clothOff = 2.5;

  /// ↷ im Knoten (statt der Wochenzahl).
  static const double nodeGlyph = 14;
}

/// Zeichnet [path] gestrichelt (Strich [on], Lücke [off]); die Zahl der
/// Striche wird gerundet und das Muster auf jede Kontur gleichmäßig gedehnt.
void drawEvenDashes(
  Canvas canvas,
  Path path,
  Paint paint, {
  required double on,
  required double off,
}) {
  for (final PathMetric m in path.computeMetrics()) {
    final double len = m.length;
    if (len <= 0) continue;
    final int n = (len / (on + off)).round().clamp(1, 1 << 20);
    final double period = len / n;
    final double dash = period * on / (on + off);
    for (int i = 0; i < n; i++) {
      final double s = i * period;
      canvas.drawPath(m.extractPath(s, s + dash), paint);
    }
  }
}

/// Ist der Routenabschnitt von Punkt [i] zu [i] + 1 (Punkte: Knoten, dann
/// der Gipfel) durchgezogen? Nur wenn beide Enden begangen sind (erledigt
/// oder aktuell, Fahne erledigt oder heute; UI-V3-89). `skipped` gilt wie
/// `open` als nicht begangen: ein ausgelassenes Stück ist nie durchgezogen.
/// Bei fortlaufendem Fortschritt ist das vordere Ende immer begangen, wenn
/// das hintere es ist; erst ein ausgelassener Knoten davor ändert etwas.
bool routeSegmentSolid(List<NodeLook> looks, FlagLook flag, int i) {
  bool reached(int j) => j < looks.length
      ? looks[j] != NodeLook.open && looks[j] != NodeLook.skipped
      : flag != FlagLook.open && flag != FlagLook.skipped;
  return reached(i) && reached(i + 1);
}

/// Route, Knoten und Gipfelfahne (E-V3-1): erledigte Route 4 dp `#4B5A1C` auf
/// 8 dp weißer Unterlage, kommende gestrichelt 2,5 dp (2/7) auf 6 dp weißer
/// Unterlage (70 %); Knoten erledigt 24 dp gefüllt mit weißer Zahl und
/// weißem Rand, aktuell 28 dp mit Rand `#161614` und weißem Außenrand, offen
/// weiß mit Rand und Zahl `#40566A` (über dem Code-Eisberg Rand `#6F8FA8`).
/// Im Hohen Kontrast tragen alle Knoten 2 dp Rand `#161614` (3.6).
class RoutePainter extends CustomPainter {
  const RoutePainter({
    required this.nodes,
    required this.looks,
    required this.numbers,
    required this.summit,
    required this.flag,
    required this.onImage,
    required this.highContrast,
    required this.numberStyle,
    this.mastColor = SkyTokens.summitFlagBorder,
  });

  /// Mast der Gipfelfahne: steht vor dem Himmel; nachts in der hellen
  /// Untertitelfarbe ([IcebergColors.mastOn]).
  final Color mastColor;

  final List<Offset> nodes;
  final List<NodeLook> looks;
  final List<String> numbers;

  /// Fuß der Gipfelfahne.
  final Offset summit;
  final FlagLook flag;

  /// Über dem Bild (sonst Code-Eisberg).
  final bool onImage;
  final bool highContrast;
  final TextStyle numberStyle;

  bool _solid(int i) => routeSegmentSolid(looks, flag, i);

  @override
  void paint(Canvas canvas, Size size) {
    final List<Offset> pts = <Offset>[...nodes, summit];
    final Color upcoming = onImage
        ? SkyTokens.routeUpcomingImage
        : SkyTokens.routeUpcomingCode;
    // Unterlagen zuerst, damit sich Segmente nicht gegenseitig überdecken.
    for (int i = 0; i + 1 < pts.length; i++) {
      final bool done = _solid(i);
      canvas.drawLine(
        pts[i],
        pts[i + 1],
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = done
              ? IcebergMetrics.routeDoneUnderlay
              : IcebergMetrics.routeUpcomingUnderlay
          ..color = done
              ? SkyTokens.underlay
              : SkyTokens.underlay.withValues(
                  alpha: SkyTokens.routeUpcomingUnderlayAlpha,
                ),
      );
    }
    for (int i = 0; i + 1 < pts.length; i++) {
      final bool done = _solid(i);
      if (done) {
        canvas.drawLine(
          pts[i],
          pts[i + 1],
          Paint()
            ..strokeCap = StrokeCap.round
            ..strokeWidth = IcebergMetrics.routeDone
            ..color = SkyTokens.routeDone,
        );
      } else {
        _dashed(canvas, pts[i], pts[i + 1], upcoming);
      }
    }
    _flag(canvas);
    for (int i = 0; i < nodes.length; i++) {
      _node(canvas, nodes[i], looks[i], numbers[i], upcoming);
    }
  }

  void _dashed(Canvas canvas, Offset a, Offset b, Color color) {
    final Offset d = b - a;
    final double len = d.distance;
    if (len <= 0) return;
    final Offset u = d / len;
    final Paint p = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = IcebergMetrics.routeUpcoming
      ..color = color;
    for (
      double s = 0;
      s < len;
      s += IcebergMetrics.dashOn + IcebergMetrics.dashOff
    ) {
      final double e = (s + IcebergMetrics.dashOn).clamp(0, len);
      canvas.drawLine(a + u * s, a + u * e, p);
    }
  }

  void _node(
    Canvas canvas,
    Offset c,
    NodeLook look,
    String number,
    Color upcoming,
  ) {
    if (look == NodeLook.skipped) {
      _skippedNode(canvas, c);
      return;
    }
    final double r = look == NodeLook.current
        ? IcebergMetrics.nodeCurrentRadius
        : IcebergMetrics.nodeRadius;
    const double b = IcebergMetrics.nodeBorder;
    final Color fill;
    final Color edge;
    final Color text;
    switch (look) {
      case NodeLook.done:
        fill = SkyTokens.routeDone;
        edge = highContrast ? IcebergColors.hcEdge : SkyTokens.underlay;
        text = SkyTokens.underlay;
      case NodeLook.current:
        fill = SkyTokens.routeDone;
        edge = SkyTokens.nodeCurrentBorder;
        text = SkyTokens.underlay;
      case NodeLook.open:
      case NodeLook.skipped: // eigene Darstellung in [_skippedNode]
        fill = SkyTokens.underlay;
        edge = highContrast
            ? IcebergColors.hcEdge
            : onImage
            ? SkyTokens.routeUpcomingImage
            : SkyTokens.iceEdge;
        text = SkyTokens.routeUpcomingImage;
    }
    if (look == NodeLook.current) {
      canvas.drawCircle(c, r + b + b, Paint()..color = SkyTokens.underlay);
    }
    canvas.drawCircle(c, r + b, Paint()..color = edge);
    canvas.drawCircle(c, r, Paint()..color = fill);
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: number,
        style: numberStyle.copyWith(color: text),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    tp.dispose();
  }

  /// Knoten „ausgelassen“ (E-V3-7, 3.2): 24 dp weiß, Rand 2 dp gestrichelt
  /// `#40566A` (Hoher Kontrast `#161614`, Strichmuster bleibt), ↷ 14 dp in
  /// der Randfarbe statt der Wochenzahl. Die weiße Fläche reicht unter den
  /// Rand: Die Lücken sind weiß, jeder Strich steht so unabhängig von Bild,
  /// Code-Eisberg und Meer auf Weiß (7,6:1, Hoher Kontrast 18:1).
  void _skippedNode(Canvas canvas, Offset c) {
    const double r = IcebergMetrics.nodeRadius;
    const double b = IcebergMetrics.nodeBorder;
    final Color edge = highContrast
        ? IcebergColors.hcEdge
        : SkyTokens.routeUpcomingImage;
    canvas.drawCircle(c, r + b, Paint()..color = SkyTokens.underlay);
    drawEvenDashes(
      canvas,
      Path()..addOval(Rect.fromCircle(center: c, radius: r + b / 2)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = b
        ..color = edge,
      on: IcebergSkipDash.nodeOn,
      off: IcebergSkipDash.nodeOff,
    );
    const double g = IcebergSkipDash.nodeGlyph;
    const double k = g / CuraIconSize.grid;
    final Path glyph = CuraIcons.skip.path24
        .transform(Matrix4.diagonal3Values(k, k, 1).storage)
        .shift(c - const Offset(g / 2, g / 2));
    canvas.drawPath(
      glyph,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = CuraIconSize.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = edge,
    );
  }

  void _flag(Canvas canvas) {
    final Offset top = summit.translate(0, -IcebergMetrics.mastHeight);
    canvas.drawLine(
      summit,
      top,
      Paint()
        ..strokeWidth = IcebergMetrics.mast
        ..strokeCap = StrokeCap.round
        ..color = mastColor,
    );
    const double w = IcebergMetrics.clothWidth;
    const double h = IcebergMetrics.clothHeight;
    final Path cloth = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(top.dx + w, top.dy)
      ..lineTo(top.dx + w - IcebergMetrics.clothNotch, top.dy + h / 2)
      ..lineTo(top.dx + w, top.dy + h)
      ..lineTo(top.dx, top.dy + h)
      ..close();
    final Color fill = flag == FlagLook.open || flag == FlagLook.skipped
        ? SkyTokens.underlay
        : SkyTokens.routeDone;
    final Color edge = flag == FlagLook.done
        ? SkyTokens.routeDone
        : flag == FlagLook.today
        ? SkyTokens.nodeCurrentBorder
        : SkyTokens.summitFlagBorder;
    if (flag == FlagLook.today) {
      // Weißer Außenrand wie beim aktuellen Knoten.
      canvas.drawPath(
        cloth,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = IcebergMetrics.nodeBorder * 3
          ..color = SkyTokens.underlay,
      );
    }
    canvas.drawPath(cloth, Paint()..color = fill);
    if (flag == FlagLook.skipped) {
      // Abschluss ausgelassen (E-V3-7, 3.3): Rand 1,5 dp gestrichelt (3/2,5).
      drawEvenDashes(
        canvas,
        cloth,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = IcebergMetrics.clothBorder
          ..color = highContrast ? IcebergColors.hcEdge : edge,
        on: IcebergSkipDash.clothOn,
        off: IcebergSkipDash.clothOff,
      );
      return;
    }
    canvas.drawPath(
      cloth,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = flag == FlagLook.today
            ? IcebergMetrics.nodeBorder
            : IcebergMetrics.clothBorder
        ..color = highContrast ? IcebergColors.hcEdge : edge,
    );
  }

  @override
  bool shouldRepaint(RoutePainter old) =>
      old.nodes != nodes ||
      old.looks != looks ||
      old.numbers != numbers ||
      old.summit != summit ||
      old.flag != flag ||
      old.onImage != onImage ||
      old.highContrast != highContrast ||
      old.mastColor != mastColor ||
      old.numberStyle != numberStyle;
}
