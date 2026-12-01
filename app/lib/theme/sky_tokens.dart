// Himmel über dem Eisberg (Design-Brief v3 3.7, E-V3-1): vier Phasen ohne
// Mischung. Der Himmel hängt nicht vom Thema ab; er ist der Moment des Pfads.
// Hier stehen nur Farbwerte; welche Phase gilt, bestimmt `skyPhaseAt` in
// `lib/logic/world_time.dart`. Die Farben über dem Bild (Route, Knoten, Fahnen,
// Meer) sind ebenfalls themenunabhängig und liegen deshalb hier und nicht in
// `CuraColors` (Plan AN-2).
//
// Verläufe sind nur hier und im Eisberg-Painter erlaubt (Brief 3.1: Tonverläufe
// innerhalb eines Farbtons).

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart';

import '../logic/world_time.dart';

/// Werte einer Himmelsphase.
@immutable
class SkyPhaseTokens {
  const SkyPhaseTokens({
    required this.top,
    required this.bottom,
    required this.title,
    required this.subtitle,
    this.tint,
    this.tintAlpha = 0,
    this.darken = false,
  });

  /// Himmel oben (im Hohen Kontrast die einzige Farbe).
  final Color top;

  /// Himmel unten.
  final Color bottom;

  /// Titel über dem Himmel.
  final Color title;

  /// Untertitel über dem Himmel.
  final Color subtitle;

  /// Bildtönung über der Illustration (`null`: keine).
  final Color? tint;
  final double tintAlpha;

  /// Nacht: Bild und Meer werden um 28 % abgedunkelt (Multiplikation mit
  /// [SkyTokens.nightModulate], E-V3-1).
  final bool darken;

  /// Himmelsverlauf oben → unten; im Hohen Kontrast einfarbig (3.6).
  LinearGradient gradient({bool highContrast = false}) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[top, highContrast ? top : bottom],
  );
}

abstract final class SkyTokens {
  static const SkyPhaseTokens morning = SkyPhaseTokens(
    top: Color(0xFFF7EFE6),
    bottom: Color(0xFFEADBC9),
    title: Color(0xFF161614),
    subtitle: Color(0xFF4B4A45),
    tint: Color(0xFFF6D2B0),
    tintAlpha: 0.12,
  );

  static const SkyPhaseTokens midday = SkyPhaseTokens(
    top: Color(0xFFEEF5FA),
    bottom: Color(0xFFD3E5F0),
    title: Color(0xFF161614),
    subtitle: Color(0xFF4B4A45),
  );

  static const SkyPhaseTokens evening = SkyPhaseTokens(
    top: Color(0xFFF1E4E0),
    bottom: Color(0xFFD9C3C0),
    title: Color(0xFF161614),
    subtitle: Color(0xFF4B4A45),
    tint: Color(0xFFE8B4A8),
    tintAlpha: 0.14,
  );

  static const SkyPhaseTokens night = SkyPhaseTokens(
    top: Color(0xFF0E1726),
    bottom: Color(0xFF263B53),
    title: Color(0xFFF2F0EA),
    subtitle: Color(0xFFB4BCC8),
    darken: true,
  );

  static SkyPhaseTokens of(WorldPhase phase) => switch (phase) {
    WorldPhase.morning => morning,
    WorldPhase.midday => midday,
    WorldPhase.evening => evening,
    WorldPhase.night => night,
  };

  /// Alle vier Phasen in der Reihenfolge des Tageslaufs.
  static const List<SkyPhaseTokens> all = <SkyPhaseTokens>[
    morning,
    midday,
    evening,
    night,
  ];

  /// Nacht: `ColorFilter.mode(#B8B8BC, BlendMode.modulate)` (Abdunkeln um
  /// 28 %; 45 % war zu dunkel für die Route, E-V3-1).
  static const Color nightModulate = Color(0xFFB8B8BC);

  // --- Meer im Code (E-V3-1): Tonverlauf in einem Farbton ----------------------
  static const Color seaTop = Color(0xFF0B4F8A);
  static const Color seaBottom = Color(0xFF062C52);

  /// Meer der Phase (nachts gleich abgedunkelt wie das Bild).
  static Color seaTopFor(WorldPhase phase) =>
      phase == WorldPhase.night ? _modulate(seaTop) : seaTop;
  static Color seaBottomFor(WorldPhase phase) =>
      phase == WorldPhase.night ? _modulate(seaBottom) : seaBottom;

  /// Meer als Verlauf von der Wasserlinie nach unten; Hoher Kontrast
  /// einfarbig.
  static LinearGradient seaGradient(
    WorldPhase phase, {
    bool highContrast = false,
  }) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[
      seaTopFor(phase),
      highContrast ? seaTopFor(phase) : seaBottomFor(phase),
    ],
  );

  // --- Route, Knoten, Fahnen über dem Bild (E-V3-1, Brief 4) -------------------
  /// Erledigte Route 4 dp auf 8 dp weißer Unterlage; Knoten erledigt, aktuell.
  static const Color routeDone = Color(0xFF4B5A1C);

  /// Unterlage, Knotenrand erledigt, Fläche offener Knoten.
  static const Color underlay = Color(0xFFFFFFFF);

  /// Kommende Route über dem Bild: gestrichelt 2,5 dp (2/7) auf 6 dp weißer
  /// Unterlage mit 70 % Deckkraft; Rand und Zahl offener Knoten.
  static const Color routeUpcomingImage = Color(0xFF40566A);
  static const double routeUpcomingUnderlayAlpha = 0.70;

  /// Kommende Route des Code-Rückfalls.
  static const Color routeUpcomingCode = Color(0xFF3F6E93);

  /// Rand offener Knoten (Brief 4, 3,4:1 auf Eis) und Fahne offen.
  static const Color iceEdge = Color(0xFF6F8FA8);
  static const Color campFlagOpenBorder = Color(0xFF5A6E81);
  static const Color summitFlagBorder = Color(0xFF17222C);

  /// Rand des aktuellen Knotens und der heutigen Fahne, Rand im Hohen Kontrast.
  static const Color nodeCurrentBorder = Color(0xFF161614);

  /// Label über dem Himmel: immer weiße Plakette mit dunklem Text.
  static const Color labelPlaque = Color(0xFFFFFFFF);
  static const Color labelText = Color(0xFF161614);

  static Color _modulate(Color c) => Color.from(
    alpha: c.a,
    red: c.r * nightModulate.r,
    green: c.g * nightModulate.g,
    blue: c.b * nightModulate.b,
  );
}
