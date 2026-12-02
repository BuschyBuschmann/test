// Koordinaten des Eisbergs (Design-Brief v3 7.6, Errata E-V3-1, E-V3-3,
// E-V3-4): Stationen, Gipfel, Bildplatzierung, Code-Form des Rückfalls und die
// Scholle des Reiters „Ziel“. **Reine Daten ohne Flutter-Import**: Die
// Geometrie in `lib/logic/iceberg_layout.dart` liest sie (Konvention 3, Regel
// 7 der Code-Regeln), der Painter in `iceberg_painter.dart` zeichnet damit.
//
// Bezugssystem: Szenenbreite 390 dp (Referenz), Wasserlinie bei 516 dp
// (E-V3-1, ohne den Versatz von E-V3-4). Alle Punkte sind in dp bei dieser
// Referenz angegeben; `y` zählt **relativ zur Wasserlinie** (negativ = darüber).
// Die Geometrie skaliert linear mit `B / 390`.
//
// **Stationen:** die Tabellenpunkte aus E-V3-1 (Spalte „Bildschirm (dp)“). Die
// Prozentwerte derselben Tabelle ergeben bei Wasserlinie 516 dp Punkte, die bis
// 4,4 dp tiefer liegen; Maßstab ist die dp-Spalte (UI-V3-43: N = 12 liegt
// höchstens 4 dp neben den Tabellenpunkten). Kleinster direkter Abstand aller
// Paare inklusive Gipfel: 32,6 dp (Station 10 zu 11).
//
// **Code-Rückfall:** Die Form aus `v4-src/b2-eisberg-pfad.html`, so gestaucht
// und versetzt, dass Gipfel und Wasserlinie auf denen des Bildes liegen. Damit
// tragen beide Formen dieselben Stationen (`routeCode` = `routeImage`), und
// die Abstandsregel gilt für beide mit demselben Test.

/// Ein Punkt in dp bei Referenzbreite (x ab linkem Rand, y relativ zur
/// Wasserlinie).
typedef IcePt = (double, double);

abstract final class IcebergRoute {
  /// Referenzbreite der Szene (dp).
  static const double refWidth = 390;

  /// Wasserlinie der Referenz ohne Versatz (E-V3-1).
  static const double refWaterline = 516;

  /// Versatz unter den Reitern (E-V3-4): Wasserlinie bei 546 dp bei 390 × 844.
  static const double sceneShift = 30;

  /// Bildbreite = 1,628 × B, linke Kante −0,256 × B (E-V3-1).
  static const double imageWidthFactor = 1.628;
  static const double imageLeftFactor = -0.256;

  /// Seitenverhältnis des Bildes (1024 × 1536).
  static const double imageAspect = 1.5;

  /// Wasserlinie im Bild: y 845 von 1536.
  static const double imageWaterline = 845 / 1536;

  /// Meer ab Wasserlinie − 4 dp (E-V3-1).
  static const double seaAboveWaterline = 4;

  /// Stationen 1 bis 12 (E-V3-1, dp-Spalte; y relativ zur Wasserlinie 516).
  static const List<IcePt> stations = <IcePt>[
    (67, 501 - refWaterline),
    (142, 499 - refWaterline),
    (198, 486 - refWaterline),
    (160, 447 - refWaterline),
    (98, 437 - refWaterline),
    (105, 402 - refWaterline),
    (148, 380 - refWaterline),
    (210, 375 - refWaterline),
    (136, 340 - refWaterline),
    (191, 318 - refWaterline),
    (216, 297 - refWaterline),
    (191, 260 - refWaterline),
  ];

  /// Gipfel (Fahne des Phasen-Abschlusses, E-V3-4).
  static const IcePt summit = (210, 215 - refWaterline);

  /// Stationen über dem Bild und über dem Code-Rückfall (siehe Kopf).
  static const List<IcePt> routeImage = stations;
  static const List<IcePt> routeCode = stations;

  // --- Code-Rückfall (b2, gestaucht: x + 4, y über Wasser × 0,81) ------------
  // Umriss über Wasser im Uhrzeigersinn ab links an der Wasserlinie.
  static const List<IcePt> codeOutline = <IcePt>[
    (20, 0),
    (38, -38.9),
    (62, -71.3),
    (58, -89.1),
    (90, -111.8),
    (122, -121.5),
    (144, -165.2),
    (170, -207.4),
    (192, -264.1),
    (210, -299.7),
    (226, -280.3),
    (244, -262.4),
    (262, -218.7),
    (286, -184.7),
    (310, -165.2),
    (332, -121.5),
    (348, -82.6),
    (366, -38.9),
    (382, 0),
  ];

  /// Schattenseite (rechts vom Grat).
  static const List<IcePt> codeShade = <IcePt>[
    (210, -299.7),
    (218, -239.8),
    (230, -175.0),
    (236, -102.1),
    (248, 3.2),
    (404, 3.2),
    (404, -320.8),
  ];

  /// Helle Facetten der Lichtseite (je ein Dreieck oder Viereck).
  static const List<List<IcePt>> codeLitFacets = <List<IcePt>>[
    <IcePt>[(122, -121.5), (170, -207.4), (190, -142.6), (154, -102.1)],
    <IcePt>[(38, -38.9), (90, -111.8), (124, -61.6), (84, 3.2), (20, 3.2)],
    <IcePt>[(170, -207.4), (210, -299.7), (218, -239.8), (200, -175.0)],
    <IcePt>[(154, -102.1), (190, -142.6), (230, -102.1), (194, -45.4)],
  ];

  /// Facetten der Schattenseite in Tonstufen.
  static const List<List<IcePt>> codeShadeFacets = <List<IcePt>>[
    <IcePt>[(218, -239.8), (244, -262.4), (262, -218.7), (234, -191.2)],
    <IcePt>[
      (234, -191.2),
      (286, -184.7),
      (310, -165.2),
      (266, -126.4),
      (232, -142.6),
    ],
    <IcePt>[(266, -126.4), (332, -121.5), (348, -82.6), (294, -61.6)],
    <IcePt>[(294, -61.6), (366, -38.9), (382, 3.2), (304, 3.2)],
  ];

  /// Schnee auf den Simsen der Lichtseite.
  static const List<List<IcePt>> codeSnow = <List<IcePt>>[
    <IcePt>[
      (204, -291.6),
      (210, -299.7),
      (226, -280.3),
      (220, -278.6),
      (214, -288.4),
    ],
    <IcePt>[
      (58, -89.1),
      (90, -111.8),
      (122, -121.5),
      (120, -116.6),
      (94, -106.9),
      (64, -85.9),
    ],
    <IcePt>[(286, -184.7), (310, -165.2), (306, -163.6), (284, -178.7)],
  ];

  /// Unterwasserteil (Kubik-Bézier wie b2, unter Wasser ungestaucht): Start,
  /// dann je drei Punkte (Kontrollpunkt 1, Kontrollpunkt 2, Ende).
  static const List<IcePt> codeUnderwater = <IcePt>[
    (20, 0),
    (-2, 44),
    (-8, 104),
    (24, 148),
    (84, 204),
    (304, 210),
    (366, 156),
    (406, 110),
    (402, 44),
    (382, 0),
  ];

  // --- Scholle im Reiter „Ziel“ (E-V3-4, `h6-eisberg-je-phase`) -------------
  // y relativ zur Meereslinie des Reiters.
  static const List<IcePt> floeTop = <IcePt>[
    (120, 8),
    (170, -14),
    (250, -16),
    (290, 6),
    (250, 20),
    (150, 22),
  ];
  static const List<IcePt> floeSide = <IcePt>[
    (150, 22),
    (250, 20),
    (246, 32),
    (156, 34),
  ];

  /// Oberkante der Scholle (für Mannys Füße) relativ zur Meereslinie.
  static const double floeStand = -14;

  /// Mitte der Scholle (x) bei Referenzbreite.
  static const double floeCenterX = 205;
}

/// Maße der Route, Knoten, Fahne, Labels und Manny (Brief 4, 7.6, E-V3-1,
/// E-V3-3) in dp bei Referenzbreite. Knoten und Treffer skalieren **nicht** mit
/// der Breite (Zielgrößen), die Lage schon.
abstract final class IcebergMetrics {
  /// Knoten offen und erledigt: 24 dp, aktuell 28 dp, je mit Rand 2 dp; der
  /// aktuelle zusätzlich 2 dp weißer Außenrand.
  static const double nodeRadius = 12;
  static const double nodeCurrentRadius = 14;
  static const double nodeBorder = 2;

  /// Sichtbarer Radius inklusive Rand (Abstandsregel E-V3-3: 14 bzw. 16 dp).
  static const double nodeVisibleRadius = nodeRadius + nodeBorder;
  static const double nodeCurrentVisibleRadius =
      nodeCurrentRadius + nodeBorder + nodeBorder;

  /// Kleinster Mittelpunktabstand bei 390 dp (E-V3-3), skaliert mit B / 390.
  static const double minCenterDistance = 32;

  /// Hit-Area je Knoten (48 × 48; dürfen sich überlappen, E-V3-3).
  static const double hit = 48;

  /// Mindestabstand zwischen Tap-Zielen (UI-V3-66) für Manny und Fahne.
  static const double targetGap = 8;

  /// Route: erledigt 4 dp auf 8 dp weißer Unterlage; kommend 2,5 dp
  /// gestrichelt (2/7) auf 6 dp Unterlage.
  static const double routeDone = 4;
  static const double routeDoneUnderlay = 8;
  static const double routeUpcoming = 2.5;
  static const double routeUpcomingUnderlay = 6;
  static const double dashOn = 2;
  static const double dashOff = 7;

  /// Fahne: Mast 2 dp, 34 dp hoch; Tuch 20 × 12 dp am oberen Ende.
  static const double mast = 2;
  static const double mastHeight = 34;
  static const double clothWidth = 20;
  static const double clothHeight = 12;
  static const double clothNotch = 5;
  static const double clothBorder = 1.5;

  /// Label: Abstand Leitlinie (Start) 12 dp, höchstens 24 dp; Schritte 8 dp
  /// nach oben; Rand zum Bildschirm 8 dp; oberster Inhalt 8 dp unter den
  /// Reitern.
  static const double leaderStart = 12;
  static const double leaderMax = 24;
  static const double labelStep = 8;
  static const double edge = 8;
  static const double topClearance = 8;

  /// Manny neben dem Knoten: 4 dp Luft, dann in 8-dp-Schritten
  /// weiter weg (bis 96 dp), bis Treffer und Abstand passen.
  static const double mannyAir = 4;
  static const double mannyStep = 8;
  static const double mannyMaxShift = 96;

  /// Höhenlagen der Füße relativ zur Unterkante des Knotens, in dieser
  /// Reihenfolge versucht (positiv = höher): erst auf Knotenhöhe, dann etwas
  /// tiefer, dann höher bis zum nächsten Sims (nie frei im Himmel).
  static const List<double> mannyLifts = <double>[
    0,
    -16,
    16,
    32,
    48,
    -32,
    64,
    80,
  ];

  /// Scroll-Ziel: Mitte (50 %), zulässig 40 bis 60 % (Brief 7.6).
  static const double scrollAnchor = 0.5;
  static const double scrollAnchorMin = 0.4;
  static const double scrollAnchorMax = 0.6;
}
