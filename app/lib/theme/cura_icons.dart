// `CuraIcons`: das eine Icon-Set der App (Design-Brief v3 4, Unslop-Vorgabe 3;
// Plan RF-N1). Eigene Vektorpfade im 24er-Raster, Linienstil (Lucide-Geometrie:
// runde Enden und Ecken, keine Füllung), **Strich 1,75 dp** unabhängig von der
// Größe; Größen 20 dp (Zeilen, Chips) und 24 dp (Leiste). Die Farbe kommt von
// der Textrolle der Stelle, an der das Symbol steht. Keine Emojis, kein
// Icon-Font, kein neues Paket.
//
// Die Pfade sind selbst gezeichnet (kein Lucide-Quelltext übernommen); ein
// Lizenzeintrag ist deshalb nicht nötig. Ein Symbol hat Pfade (SVG-Teilmenge:
// M L H V C S Q A Z, absolut und relativ) und Kreise. Mit `filled: true`
// füllt [CuraIcon] zusätzlich die als füllbar markierten Formen (Start-Dreieck,
// Stern, Fahne), z. B. den Kupferstern auf einem `ink`-Feld.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Größen und Strich des Sets.
abstract final class CuraIconSize {
  /// Zeilen und Chips.
  static const double row = 20;

  /// Leiste.
  static const double nav = 24;

  /// Raster der Pfade.
  static const double grid = 24;

  /// Strichstärke in dp (Brief 4: „Linie 1,75 dp“), bei jeder Größe gleich.
  static const double stroke = 1.75;

  /// Obergrenze der mit der Systemschrift mitwachsenden Symbolgröße.
  static const double maxScaled = 40;
}

@immutable
class _Circle {
  const _Circle(this.cx, this.cy, this.r);
  final double cx;
  final double cy;
  final double r;
}

/// Ein Symbol: Pfade und Kreise auf dem 24er-Raster.
class CuraIconData {
  CuraIconData._(this.name, this._paths, this._circles, this.fillable);

  /// Kennung (für Tests und Tafeln).
  final String name;
  final List<String> _paths;
  final List<_Circle> _circles;

  /// Die Formen dieses Symbols, die bei `filled: true` gefüllt werden
  /// (alle Pfade und Kreise), sonst nur Linie.
  final bool fillable;

  /// Der Pfad auf dem 24er-Raster (einmal berechnet).
  late final Path path24 = _build();

  Path _build() {
    final Path p = Path();
    for (final String d in _paths) {
      _appendSvg(p, d);
    }
    for (final _Circle c in _circles) {
      p.addOval(Rect.fromCircle(center: Offset(c.cx, c.cy), radius: c.r));
    }
    return p;
  }
}

CuraIconData _icon(
  String name,
  List<String> paths, {
  List<(double, double, double)> circles = const <(double, double, double)>[],
  bool fillable = false,
}) => CuraIconData._(name, paths, <_Circle>[
  for (final (double, double, double) c in circles) _Circle(c.$1, c.$2, c.$3),
], fillable);

CuraIconData _face(List<String> mouth, {bool happyEyes = false}) => _icon(
  'face',
  <String>[
    ...mouth,
    if (happyEyes) ...<String>[
      'M8 10.2c.3-1 1.7-1 2 0',
      'M14 10.2c.3-1 1.7-1 2 0',
    ] else ...<String>['M9 9.5h.01', 'M15 9.5h.01'],
  ],
  circles: const <(double, double, double)>[(12, 12, 10)],
);

/// Das Set. Die Namen sind die Namen der Stellen, nicht der Formen.
abstract final class CuraIcons {
  static final CuraIconData check = _icon('check', <String>['M20 6L9 17l-5-5']);
  static final CuraIconData close = _icon('close', <String>[
    'M18 6L6 18',
    'M6 6l12 12',
  ]);
  static final CuraIconData chevronRight = _icon('chevronRight', <String>[
    'M9 18l6-6-6-6',
  ]);
  static final CuraIconData chevronLeft = _icon('chevronLeft', <String>[
    'M15 18l-6-6 6-6',
  ]);
  static final CuraIconData chevronDown = _icon('chevronDown', <String>[
    'M6 9l6 6 6-6',
  ]);
  static final CuraIconData chevronUp = _icon('chevronUp', <String>[
    'M18 15l-6-6-6 6',
  ]);
  static final CuraIconData arrowLeft = _icon('arrowLeft', <String>[
    'M19 12H5',
    'M12 19l-7-7 7-7',
  ]);
  static final CuraIconData arrowUp = _icon('arrowUp', <String>[
    'M12 19V5',
    'M5 12l7-7 7 7',
  ]);
  static final CuraIconData plus = _icon('plus', <String>[
    'M5 12h14',
    'M12 5v14',
  ]);
  static final CuraIconData minus = _icon('minus', <String>['M5 12h14']);

  /// Start-Dreieck (mit `filled: true` auf `lead`).
  static final CuraIconData play = _icon('play', <String>[
    'M7 4.5L19.5 12L7 19.5z',
  ], fillable: true);
  static final CuraIconData star = _icon('star', <String>[
    'M12 2.5l2.95 5.98 6.6.96-4.78 4.65 1.13 6.57L12 17.56l-5.9 3.1 1.13-6.57L2.45 9.44l6.6-.96z',
  ], fillable: true);
  static final CuraIconData trophy = _icon('trophy', <String>[
    'M7 3.5h10V10a5 5 0 0 1-10 0z',
    'M7 5.5H4.5v1.5A3 3 0 0 0 7.5 10',
    'M17 5.5h2.5v1.5a3 3 0 0 1-3 3',
    'M12 15v3.5',
    'M8.5 20.5h7',
    'M9.5 18.5h5',
  ], fillable: true);
  static final CuraIconData flag = _icon('flag', <String>[
    'M5.5 21.5V3',
    'M5.5 4h12.5l-2.5 4 2.5 4H5.5',
  ], fillable: true);
  static final CuraIconData lock = _icon('lock', <String>[
    'M6.5 11h11a1.5 1.5 0 0 1 1.5 1.5v7a1.5 1.5 0 0 1-1.5 1.5h-11A1.5 1.5 0 0 1 5 19.5v-7A1.5 1.5 0 0 1 6.5 11z',
    'M8 11V7.5a4 4 0 0 1 8 0V11',
  ]);

  // Ziele der Leiste.
  static final CuraIconData route = _icon(
    'route',
    <String>['M8.5 19H15a3.5 3.5 0 0 0 0-7H9a3.5 3.5 0 0 1 0-7h6.5'],
    circles: <(double, double, double)>[(6, 19, 2.5), (18, 5, 2.5)],
  );
  static final CuraIconData today = _icon('today', <String>[
    'M6 4h12a2.5 2.5 0 0 1 2.5 2.5v12A2.5 2.5 0 0 1 18 21H6a2.5 2.5 0 0 1-2.5-2.5v-12A2.5 2.5 0 0 1 6 4z',
    'M3.5 9.5h17',
    'M8 2.5v3',
    'M16 2.5v3',
    'M9 15l2 2 4-4',
  ]);
  static final CuraIconData chat = _icon('chat', <String>[
    'M20.5 15.5a2 2 0 0 1-2 2H8.5L3.5 21.5V5.5a2 2 0 0 1 2-2h13a2 2 0 0 1 2 2z',
  ]);
  static final CuraIconData user = _icon(
    'user',
    <String>['M4.5 21v-1a5.5 5.5 0 0 1 5.5-5.5h4a5.5 5.5 0 0 1 5.5 5.5v1'],
    circles: <(double, double, double)>[(12, 7.5, 4)],
  );

  // Hinweise und Zustände.
  static final CuraIconData info = _icon(
    'info',
    <String>['M12 16.5v-5', 'M12 7.8h.01'],
    circles: <(double, double, double)>[(12, 12, 9.5)],
  );
  static final CuraIconData alertTriangle = _icon('alertTriangle', <String>[
    'M10.4 4.2L2.4 18a2 2 0 0 0 1.7 3h15.8a2 2 0 0 0 1.7-3l-8-13.8a2 2 0 0 0-3.2 0z',
    'M12 9.5v4',
    'M12 17.2h.01',
  ]);
  static final CuraIconData checkCircle = _icon(
    'checkCircle',
    <String>['M8 12.2l2.8 2.8L16 9.5'],
    circles: <(double, double, double)>[(12, 12, 9.5)],
  );
  static final CuraIconData help = _icon(
    'help',
    <String>[
      'M9.3 9.3a2.8 2.8 0 0 1 5.4 1c0 1.9-2.7 2.5-2.7 4.2',
      'M12 17.8h.01',
    ],
    circles: <(double, double, double)>[(12, 12, 9.5)],
  );
  static final CuraIconData sync = _icon('sync', <String>[
    'M20.5 12a8.5 8.5 0 0 0-14.6-5.9L3.5 8.5',
    'M3.5 3.5v5h5',
    'M3.5 12a8.5 8.5 0 0 0 14.6 5.9l2.4-2.4',
    'M20.5 20.5v-5h-5',
  ]);
  static final CuraIconData wifiOff = _icon('wifiOff', <String>[
    'M2.5 2.5l19 19',
    'M5 12.5a10 10 0 0 1 5-2.7',
    'M2 8.8a15 15 0 0 1 4.4-2.8',
    'M19 12.5a10 10 0 0 0-3-2.3',
    'M22 8.8a15 15 0 0 0-8.5-3.7',
    'M8.5 16.2a5 5 0 0 1 7 0',
    'M12 20h.01',
  ]);
  static final CuraIconData pause = _icon('pause', <String>[
    'M8 5v14',
    'M16 5v14',
  ]);

  // Handlungen.
  static final CuraIconData mic = _icon('mic', <String>[
    'M12 2.5a3 3 0 0 0-3 3V12a3 3 0 0 0 6 0V5.5a3 3 0 0 0-3-3z',
    'M19 10.5V12a7 7 0 0 1-14 0v-1.5',
    'M12 19v2.5',
  ]);
  static final CuraIconData send = _icon('send', <String>[
    'M21.5 2.5L11 13',
    'M21.5 2.5l-6.5 19-4-8.5-8.5-4z',
  ]);
  static final CuraIconData skip = _icon('skip', <String>[
    'M20.5 6.5V12H15',
    'M3.5 18a9 9 0 0 1 9-9 9 9 0 0 1 6.4 2.7l1.6 1.3',
  ]);
  static final CuraIconData trash = _icon('trash', <String>[
    'M3.5 6h17',
    'M18.5 6v13.5a2 2 0 0 1-2 2h-9a2 2 0 0 1-2-2V6',
    'M8.5 6V4.5a2 2 0 0 1 2-2h3a2 2 0 0 1 2 2V6',
    'M10 10.5v6',
    'M14 10.5v6',
  ]);
  static final CuraIconData swap = _icon('swap', <String>[
    'M16.5 3.5l4 4-4 4',
    'M20.5 7.5h-17',
    'M7.5 12.5l-4 4 4 4',
    'M3.5 16.5h17',
  ]);
  static final CuraIconData edit = _icon('edit', <String>[
    'M16.5 3.5a2.1 2.1 0 0 1 3 3L7.5 18.5l-4.5 1.5 1.5-4.5z',
    'M14.5 5.5l3 3',
  ]);
  static final CuraIconData pin = _icon('pin', <String>[
    'M12 16.5v5',
    'M9 3.5h6l-.8 6.2 3.3 3.3v2H6.5v-2l3.3-3.3z',
  ]);

  // Kategorien und Belohnung.
  static final CuraIconData calendar = _icon('calendar', <String>[
    'M6 4h12a2.5 2.5 0 0 1 2.5 2.5v12A2.5 2.5 0 0 1 18 21H6a2.5 2.5 0 0 1-2.5-2.5v-12A2.5 2.5 0 0 1 6 4z',
    'M3.5 9.5h17',
    'M8 2.5v3',
    'M16 2.5v3',
  ]);
  static final CuraIconData clock = _icon(
    'clock',
    <String>['M12 7v5l3.2 1.8'],
    circles: <(double, double, double)>[(12, 12, 9.5)],
  );
  static final CuraIconData heartPulse = _icon('heartPulse', <String>[
    'M12 20.5l-7.3-7.4A5.4 5.4 0 0 1 12 5.3a5.4 5.4 0 0 1 7.3 7.8z',
    'M3.5 12.5h4l1.5-3 3 6 1.5-3h4',
  ]);
  static final CuraIconData stethoscope = _icon(
    'stethoscope',
    <String>[
      'M6.5 3.5h-1.5a1.5 1.5 0 0 0-1.5 1.5v4a5 5 0 0 0 10 0V5a1.5 1.5 0 0 0-1.5-1.5H11',
      'M8.5 14a6 6 0 0 0 11.5 2.2V13',
    ],
    circles: <(double, double, double)>[(20, 11, 2)],
  );
  static final CuraIconData dumbbell = _icon('dumbbell', <String>[
    'M6.5 6.5v11',
    'M17.5 6.5v11',
    'M3.5 9v6',
    'M20.5 9v6',
    'M6.5 12h11',
  ]);
  static final CuraIconData hourglass = _icon('hourglass', <String>[
    'M6 2.5h12',
    'M6 21.5h12',
    'M7.5 2.5v4.2a5 5 0 0 0 1.5 3.6L12 12l3-1.7a5 5 0 0 0 1.5-3.6V2.5',
    'M7.5 21.5v-4.2a5 5 0 0 1 1.5-3.6L12 12l3 1.7a5 5 0 0 1 1.5 3.6v4.2',
  ]);
  static final CuraIconData snowflake = _icon('snowflake', <String>[
    'M12 2.5v19',
    'M2.5 12h19',
    'M5.3 5.3l13.4 13.4',
    'M18.7 5.3L5.3 18.7',
    'M9.5 4.5L12 6.5l2.5-2',
    'M9.5 19.5L12 17.5l2.5 2',
    'M4.5 9.5L6.5 12l-2 2.5',
    'M19.5 9.5L17.5 12l2 2.5',
  ]);
  static final CuraIconData flame = _icon('flame', <String>[
    'M12 21.5a6.5 6.5 0 0 0 6.5-6.5c0-3-1.9-4.9-3.2-7.2-.9-1.6-1.4-3-1.6-4.8-1.9 1.2-3.2 3-3.9 5.1C9 9.6 8 10.6 7.2 11.8 6.4 13 5.5 14 5.5 15A6.5 6.5 0 0 0 12 21.5z',
    'M12 21.5a2.8 2.8 0 0 0 2.8-2.8c0-1.4-1.2-2.4-2.8-4.2-1.6 1.8-2.8 2.8-2.8 4.2a2.8 2.8 0 0 0 2.8 2.8z',
  ]);
  static final CuraIconData cross = _icon('cross', <String>[
    'M9.5 3.5h5v6h6v5h-6v6h-5v-6h-6v-5h6z',
  ]);

  // Gesichter der Bewertungsskala (Brief v3 4): Kreis, zwei Punkt-Augen, ein
  // Mund; Stufe 5 mit Bogen-Augen. Nur die Form trägt die Stufe, nie Farbe.
  static final CuraIconData face1 = _face(<String>[
    'M8 17c1-2.5 2.5-3.5 4-3.5s3 1 4 3.5',
  ]);
  static final CuraIconData face2 = _face(<String>[
    'M8.5 16c1-1 2.2-1.5 3.5-1.5s2.5.5 3.5 1.5',
  ]);
  static final CuraIconData face3 = _face(<String>['M8.5 15.5h7']);
  static final CuraIconData face4 = _face(<String>[
    'M8.5 14c1 1 2.2 1.5 3.5 1.5s2.5-.5 3.5-1.5',
  ]);
  static final CuraIconData face5 = _face(<String>[
    'M7.5 13.5c1 2.5 2.7 3.5 4.5 3.5s3.5-1 4.5-3.5',
  ], happyEyes: true);

  /// Die fünf Gesichter, Stufe 1 bis 5.
  static final List<CuraIconData> faces = <CuraIconData>[
    face1,
    face2,
    face3,
    face4,
    face5,
  ];

  // Physio-Bereich (Brief E-V3-10, 1.2). Bewusst **nicht** in [all]: die
  // Bauteil-Tafel (Golden `components_*`) bleibt byte-gleich; die Symbole
  // stehen in [physio] und werden vor ihrem ersten Golden (F2-7e) aufgenommen.
  static final CuraIconData users = _icon(
    'users',
    <String>[
      'M2.5 20.5v-.5a5 5 0 0 1 5-5h3a5 5 0 0 1 5 5v.5',
      'M16 3.9a3.5 3.5 0 0 1 0 6.7',
      'M21.5 20.5v-.5a5 5 0 0 0-3.5-4.8',
    ],
    circles: <(double, double, double)>[(9, 7.5, 3.5)],
  );
  static final CuraIconData search = _icon(
    'search',
    <String>['M20.5 20.5l-4.5-4.5'],
    circles: <(double, double, double)>[(11, 11, 7)],
  );
  static final CuraIconData eye = _icon(
    'eye',
    <String>['M2 12s3.7-7 10-7 10 7 10 7-3.7 7-10 7-10-7-10-7z'],
    circles: <(double, double, double)>[(12, 12, 3)],
  );
  static final CuraIconData eyeOff = _icon('eyeOff', <String>[
    'M9.9 5.2A9.6 9.6 0 0 1 12 5c6.3 0 10 7 10 7a17 17 0 0 1-2.8 3.6',
    'M6.5 6.6A16.6 16.6 0 0 0 2 12s3.7 7 10 7a9.7 9.7 0 0 0 5.3-1.6',
    'M9.9 9.9a3 3 0 0 0 4.2 4.2',
    'M3 3l18 18',
  ]);
  static final CuraIconData share = _icon(
    'share',
    <String>['M8.6 13.5l6.8 4', 'M15.4 6.5l-6.8 4'],
    circles: <(double, double, double)>[(18, 5, 3), (6, 12, 3), (18, 19, 3)],
  );
  static final CuraIconData copy = _icon('copy', <String>[
    'M10 9h10a1 1 0 0 1 1 1v10a1 1 0 0 1-1 1H10a1 1 0 0 1-1-1V10a1 1 0 0 1 1-1z',
    'M5 15H4a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1h10a1 1 0 0 1 1 1v1',
  ]);
  static final CuraIconData grip = _icon('grip', <String>[
    'M9 6h.01',
    'M15 6h.01',
    'M9 12h.01',
    'M15 12h.01',
    'M9 18h.01',
    'M15 18h.01',
  ]);
  static final CuraIconData arrowDown = _icon('arrowDown', <String>[
    'M12 5v14',
    'M19 12l-7 7-7-7',
  ]);
  static final CuraIconData logOut = _icon('logOut', <String>[
    'M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4',
    'M16 17l5-5-5-5',
    'M21 12H9',
  ]);

  /// Die neun Symbole des Physio-Bereichs (Tests, spätere Tafel).
  static final List<CuraIconData> physio = <CuraIconData>[
    users,
    search,
    eye,
    eyeOff,
    share,
    copy,
    grip,
    arrowDown,
    logOut,
  ];

  /// Alle Symbole (Tafel, Tests).
  static final List<CuraIconData> all = <CuraIconData>[
    check,
    close,
    chevronRight,
    chevronLeft,
    chevronDown,
    chevronUp,
    arrowLeft,
    arrowUp,
    plus,
    minus,
    play,
    star,
    trophy,
    flag,
    lock,
    route,
    today,
    chat,
    user,
    info,
    alertTriangle,
    checkCircle,
    help,
    sync,
    wifiOff,
    pause,
    mic,
    send,
    skip,
    trash,
    swap,
    edit,
    pin,
    calendar,
    clock,
    heartPulse,
    stethoscope,
    dumbbell,
    hourglass,
    snowflake,
    flame,
    cross,
  ];
}

/// Zeichnet ein [CuraIconData] in der Farbe [color]. Das Symbol trägt keine
/// Semantik, außer [semanticLabel] ist gesetzt (der Text kommt aus
/// `strings_de.dart`); sonst ist es für den Screenreader ausgeblendet, weil
/// die Stelle ihr eigenes Label hat.
class CuraIcon extends StatelessWidget {
  const CuraIcon(
    this.data, {
    super.key,
    required this.color,
    this.size = CuraIconSize.row,
    this.filled = false,
    this.semanticLabel,
    this.stroke = CuraIconSize.stroke,
    this.scaleWithText = true,
    this.maxScaled = CuraIconSize.maxScaled,
  });

  final CuraIconData data;

  /// Strichstärke (Hoher Kontrast der Gesichter: 2,25 dp).
  final double stroke;
  final Color color;
  final double size;

  /// Zusätzlich füllen (nur bei füllbaren Symbolen: Start-Dreieck, Stern,
  /// Pokal, Fahne).
  final bool filled;
  final String? semanticLabel;

  /// Das Symbol wächst mit der Systemschrift (höchstens bis
  /// [CuraIconSize.maxScaled], nie unter [size]).
  final bool scaleWithText;

  /// Obergrenze der mitwachsenden Kantenlänge (Standard
  /// [CuraIconSize.maxScaled]).
  final double maxScaled;

  /// Tatsächliche Kantenlänge bei der Systemschrift des [context].
  static double scaledSize(
    BuildContext context,
    double size, {
    double maxScaled = CuraIconSize.maxScaled,
  }) =>
      MediaQuery.textScalerOf(context)
          .scale(size)
          .clamp(size, math.max(size, maxScaled));

  @override
  Widget build(BuildContext context) {
    final double scaled = scaleWithText
        ? scaledSize(context, size, maxScaled: maxScaled)
        : size;
    final Widget paint = SizedBox.square(
      dimension: scaled,
      child: CustomPaint(
        painter: _IconPainter(data, color, filled && data.fillable, stroke),
      ),
    );
    if (semanticLabel == null) return ExcludeSemantics(child: paint);
    return Semantics(label: semanticLabel, image: true, child: paint);
  }
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.data, this.color, this.filled, this.stroke);

  final double stroke;

  final CuraIconData data;
  final Color color;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.width / CuraIconSize.grid;
    final Path path = data.path24.transform(
      Matrix4.diagonal3Values(scale, scale, 1).storage,
    );
    if (filled) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.fill
          ..color = color,
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.data != data ||
      old.color != color ||
      old.filled != filled ||
      old.stroke != stroke;
}

// ---------------------------------------------------------------------------
// SVG-Pfade (Teilmenge)
// ---------------------------------------------------------------------------

final RegExp _token = RegExp(r'[MmLlHhVvCcSsQqAaZz]|-?(?:\d+\.?\d*|\.\d+)');

void _appendSvg(Path p, String d) {
  final List<String> t = _token
      .allMatches(d)
      .map((RegExpMatch m) => m.group(0)!)
      .toList();
  int i = 0;
  double x = 0;
  double y = 0;
  double sx = 0;
  double sy = 0;
  double lastCx = 0;
  double lastCy = 0;
  String cmd = 'M';
  bool isCmd(String s) => RegExp(r'^[A-Za-z]$').hasMatch(s);
  double num() => double.parse(t[i++]);
  while (i < t.length) {
    if (isCmd(t[i])) cmd = t[i++];
    final bool rel = cmd == cmd.toLowerCase();
    final String c = cmd.toUpperCase();
    switch (c) {
      case 'M':
        final double nx = num() + (rel ? x : 0);
        final double ny = num() + (rel ? y : 0);
        p.moveTo(nx, ny);
        x = sx = nx;
        y = sy = ny;
        cmd = rel ? 'l' : 'L';
      case 'L':
        final double nx = num() + (rel ? x : 0);
        final double ny = num() + (rel ? y : 0);
        p.lineTo(nx, ny);
        x = nx;
        y = ny;
      case 'H':
        final double nx = num() + (rel ? x : 0);
        p.lineTo(nx, y);
        x = nx;
      case 'V':
        final double ny = num() + (rel ? y : 0);
        p.lineTo(x, ny);
        y = ny;
      case 'C':
        final double x1 = num() + (rel ? x : 0);
        final double y1 = num() + (rel ? y : 0);
        final double x2 = num() + (rel ? x : 0);
        final double y2 = num() + (rel ? y : 0);
        final double nx = num() + (rel ? x : 0);
        final double ny = num() + (rel ? y : 0);
        p.cubicTo(x1, y1, x2, y2, nx, ny);
        lastCx = x2;
        lastCy = y2;
        x = nx;
        y = ny;
      case 'S':
        final double x2 = num() + (rel ? x : 0);
        final double y2 = num() + (rel ? y : 0);
        final double nx = num() + (rel ? x : 0);
        final double ny = num() + (rel ? y : 0);
        p.cubicTo(2 * x - lastCx, 2 * y - lastCy, x2, y2, nx, ny);
        lastCx = x2;
        lastCy = y2;
        x = nx;
        y = ny;
      case 'Q':
        final double x1 = num() + (rel ? x : 0);
        final double y1 = num() + (rel ? y : 0);
        final double nx = num() + (rel ? x : 0);
        final double ny = num() + (rel ? y : 0);
        p.quadraticBezierTo(x1, y1, nx, ny);
        x = nx;
        y = ny;
      case 'A':
        final double rx = num();
        final double ry = num();
        final double rot = num();
        final bool large = num() != 0;
        final bool sweep = num() != 0;
        final double nx = num() + (rel ? x : 0);
        final double ny = num() + (rel ? y : 0);
        p.arcToPoint(
          Offset(nx, ny),
          radius: Radius.elliptical(rx, ry),
          rotation: rot * math.pi / 180,
          largeArc: large,
          clockwise: sweep,
        );
        x = nx;
        y = ny;
      case 'Z':
        p.close();
        x = sx;
        y = sy;
    }
  }
}

// ---------------------------------------------------------------------------
// Gesichter der Bewertungsskala (Brief 4, Nutzerentscheidung 2026-11-30)
// ---------------------------------------------------------------------------

/// Fünf gezeichnete Linien-Gesichter auf dem 32er-Raster: Kreis, zwei
/// Punkt-Augen (Stufe 5: kleine Bögen), Mund als eine Linie. Stufen 1 „sehr
/// schlecht“ (Mund stark nach unten) bis 5 „sehr gut“ (stark nach oben). Keine
/// Füllung, keine Farbe je Stufe: Die Stufen unterscheiden sich nur über die
/// Form.
abstract final class CuraRatingFaces {
  static const double grid = 32;
  static const double stroke = 1.75;
  static const double strokeHighContrast = 2.25;

  /// Durchmesser der Augen bei 32 dp.
  static const double eyeDiameter = 2.5;

  static const double _cx = 16;
  static const double _cy = 16;
  static const double _r = 14;

  static const List<String> _mouth = <String>[
    'M9.5 23.5Q16 16 22.5 23.5',
    'M10.5 22.5Q16 19 21.5 22.5',
    'M10.5 21H21.5',
    'M10.5 19.5Q16 23 21.5 19.5',
    'M9.5 18Q16 27 22.5 18',
  ];

  /// Linie (Kreis und Mund, bei Stufe 5 die Augenbögen) für [level] 1 bis 5.
  static Path line(int level) {
    assert(level >= 1 && level <= 5);
    final Path p = Path()
      ..addOval(Rect.fromCircle(center: const Offset(_cx, _cy), radius: _r));
    _appendSvg(p, _mouth[level - 1]);
    if (level == 5) {
      _appendSvg(p, 'M8.8 13.5a2.4 2.4 0 0 1 4.8 0');
      _appendSvg(p, 'M18.4 13.5a2.4 2.4 0 0 1 4.8 0');
    }
    return p;
  }

  /// Punkt-Augen (Stufen 1 bis 4), gefüllt; bei Stufe 5 leer.
  static List<Offset> eyes(int level) => level == 5
      ? const <Offset>[]
      : const <Offset>[Offset(11, 13), Offset(21, 13)];
}

/// Linien-Gesicht [level] (1 bis 5) in [color]. Der Strich wächst mit der
/// Größe ([size]/32); bei Hohem Kontrast ([highContrast]) 2,25 dp bei 32 dp.
class CuraRatingFace extends StatelessWidget {
  const CuraRatingFace({
    super.key,
    required this.level,
    required this.color,
    this.size = CuraRatingFaces.grid,
    this.highContrast = false,
  }) : assert(level >= 1 && level <= 5);

  final int level;
  final Color color;
  final double size;
  final bool highContrast;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _FacePainter(level, color, highContrast)),
      ),
    );
  }
}

class _FacePainter extends CustomPainter {
  const _FacePainter(this.level, this.color, this.highContrast);

  final int level;
  final Color color;
  final bool highContrast;

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.width / CuraRatingFaces.grid;
    final Path path = CuraRatingFaces.line(level)
        .transform(Matrix4.diagonal3Values(scale, scale, 1).storage);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth =
            (highContrast
                ? CuraRatingFaces.strokeHighContrast
                : CuraRatingFaces.stroke) *
            scale
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
    final Paint fill = Paint()..color = color;
    for (final Offset e in CuraRatingFaces.eyes(level)) {
      canvas.drawCircle(
        e * scale,
        CuraRatingFaces.eyeDiameter / 2 * scale,
        fill,
      );
    }
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.level != level ||
      old.color != color ||
      old.highContrast != highContrast;
}
