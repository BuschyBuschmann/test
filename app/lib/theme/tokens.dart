// Rohwerte der Design-Tokens. Es gilt [Moss] (Design-Brief v3 3.1,
// Hell/Dunkel/Hoher Kontrast), [TypeScale] (3.2, Barlow) und [MotionTokens]
// (3.5); der Himmel über dem Eisberg steht in `sky_tokens.dart`. Abstände,
// Radien und Größen liegen in `cura_metrics.dart`. Außerhalb von `lib/theme/` gilt KONVENTIONEN
// Regel 1.
import 'package:flutter/animation.dart';

/// Kleine Alpha-Werte der Zustände (Brief v3 3.5): Druck-Überlagerung und
/// Griff des Sheets. Alle Farben stehen in [Moss].
abstract final class Palette {
  static const double sheetHandleAlpha = 0.28;
  static const double pressedOverlayAlpha = 0.10; // Pressed: text1 10 %
}

/// Farbwerte „Moos“ (Brief v3 3.1): hell und dunkel, dazu die Werte des Hohen
/// Kontrasts (3.6). Alphas als Anteil 0..1. Die Rollen heißen wie im Brief;
/// `CuraColors` baut daraus die Varianten.
abstract final class Moss {
  // --- Moos hell ---------------------------------------------------------------
  static const Color pageLight = Color(0xFFFAFAF7);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color raisedLight = Color(0xFFEFEEE9);
  static const Color text1Light = Color(0xFF161614);
  static const Color text2Light = Color(0xFF4B4A45);
  static const Color text3Light = Color(0xFF6A6862);
  static const Color controlLight = Color(0xFF8A877F);
  static const Color leadLight = Color(0xFF4B5A1C);
  static const Color leadStrongLight = Color(0xFF3B4716);
  static const Color leadTextLight = Color(0xFF4B5A1C);
  static const Color boardNumLight = Color(0xFFFFFFFF);
  static const Color boardText2Light = Color(0xFFE4EBC9);
  static const Color inkLight = Color(0xFF161614);
  static const Color onInkLight = Color(0xFFFFFFFF);
  static const Color rewardTextLight = Color(0xFFA4521C);
  static const Color errorLight = Color(0xFFB3261E);
  static const Color catPhysioLight = Color(0xFF2D5B87);
  static const Color catArztLight = Color(0xFF6B4A7A);
  static const Color scrimLight = Color(0xFF161614);
  static const double scrimLightAlpha = 0.45;
  static const double hairLightAlpha = 0.10;

  // --- Moos dunkel ---------------------------------------------------------------
  static const Color pageDark = Color(0xFF12120F);
  static const Color cardDark = Color(0xFF1D1C19);
  static const Color raisedDark = Color(0xFF282724);
  static const Color text1Dark = Color(0xFFF2F0EA);
  static const Color text2Dark = Color(0xFFB4B1A8);
  static const Color text3Dark = Color(0xFF918E85);
  static const Color controlDark = Color(0xFF787469);
  static const Color leadDark = Color(0xFF5C6E22);
  static const Color leadTextDark = Color(0xFF9DB25A);
  static const Color boardDark = Color(0xFF1D1C19);
  static const Color boardNumDark = Color(0xFF9DB25A);
  static const Color boardText2Dark = Color(0xFFB4B1A8);
  static const Color inkDark = Color(0xFFF2F0EA);
  static const Color onInkDark = Color(0xFF12120F);
  static const Color rewardTextDark = Color(0xFFE8955A);
  static const Color errorDark = Color(0xFFFF8A80);
  static const Color catPhysioDark = Color(0xFF8FB4DA);
  static const Color catArztDark = Color(0xFFCFA8DD);
  static const Color scrimDark = Color(0xFF000000);
  static const double scrimDarkAlpha = 0.60;
  static const double hairDarkAlpha = 0.09;

  // --- In beiden Themen gleich ----------------------------------------------------
  static const Color onLead = Color(0xFFFFFFFF);

  /// Kachel und Module des QR-Codes: Schwarz auf Weiß in jedem Thema, damit
  /// jeder Scanner den Code liest (Brief E-V3-10, 7.3).
  static const Color qrTile = Color(0xFFFFFFFF);
  static const Color qrModule = Color(0xFF000000);
  static const Color onLead2 = Color(0xFFE4EBC9);

  /// Kupfer: nur auf `ink`-Feld (hell) bzw. `raised`/`card` (dunkel).
  static const Color reward = Color(0xFFE8955A);

  /// Tinte auf einer Kupferfläche (7,7:1).
  static const Color onReward = Color(0xFF161614);

  // --- Hoher Kontrast (3.6) --------------------------------------------------------
  /// `control` wird `text1` 70 % (≥ 4,5:1), Kartenrand `text1` 40 % in 1,5 dp.
  static const double controlHcAlpha = 0.70;
  static const double cardBorderHcAlpha = 0.40;
}

/// Beschreibung eines Textstils (Brief v3 3.2). Größe und Zeilenhöhe in sp.
class TypeSpec {
  const TypeSpec(
    this.family,
    this.size,
    this.lineHeight,
    this.weight, {
    this.letterSpacingEm = 0,
    this.maxTextScale,
  });

  final String family;
  final double size;
  final double lineHeight;
  final int weight;
  final double letterSpacingEm;

  /// Höchste Systemschrift-Skalierung, mit der dieser Stil mitwächst (Brief
  /// 3.2: nur `boardNumber`, `counter`, `cardTitle` bis 1,3). `null`: wächst
  /// bis 200 % und mehr mit.
  final double? maxTextScale;
}

/// Textstile des Briefs v3, 3.2: Barlow und Barlow Condensed (SIL OFL 1.1,
/// statische TTF), Gewichte 400 bis 600, keine Kursive, Ziffern tabellarisch.
abstract final class TypeScale {
  static const String barlow = 'Barlow';
  static const String barlowCondensed = 'BarlowCondensed';

  /// Untergrenzen aus Brief 3.2: nichts unter 13 sp, Gewichte 400 bis 600.
  static const double minFontSize = 13;
  static const int minFontWeight = 400;
  static const int maxFontWeight = 600;

  /// Grenze der Skalierung für `boardNumber`, `counter`, `cardTitle` und die
  /// Leistenlabels (Brief 3.2).
  static const double limitedTextScale = 1.3;

  // --- Condensed (Zahlen, Titel) ---------------------------------------------
  static const TypeSpec boardNumber = TypeSpec(
    barlowCondensed,
    56,
    56,
    600,
    maxTextScale: limitedTextScale,
  );

  /// Tafelzahlen bei 320 dp Breite (AN-1, Brief 9: 44 sp).
  static const TypeSpec boardNumberCompact = TypeSpec(
    barlowCondensed,
    44,
    44,
    600,
    maxTextScale: limitedTextScale,
  );

  /// Zahl im Abschluss (Brief 3.2: „Abschluss 44/48“).
  static const TypeSpec resultNumber = TypeSpec(
    barlowCondensed,
    44,
    48,
    600,
    maxTextScale: limitedTextScale,
  );
  static const TypeSpec counter = TypeSpec(
    barlowCondensed,
    96,
    96,
    600,
    maxTextScale: limitedTextScale,
  );
  static const TypeSpec titleXL = TypeSpec(barlowCondensed, 36, 40, 600);
  static const TypeSpec cardTitle = TypeSpec(
    barlowCondensed,
    40,
    44,
    600,
    maxTextScale: limitedTextScale,
  );
  static const TypeSpec title = TypeSpec(barlowCondensed, 24, 28, 600);
  static const TypeSpec rowLabel = TypeSpec(barlowCondensed, 20, 24, 600);

  /// Nummern der Übungsliste (Brief 3.2: 28/28).
  static const TypeSpec rowNumber = TypeSpec(barlowCondensed, 28, 28, 600);

  // --- Barlow (Text) ----------------------------------------------------------
  static const TypeSpec heading = TypeSpec(barlow, 17, 22, 600);
  static const TypeSpec body = TypeSpec(barlow, 16, 22, 400);
  static const TypeSpec bodyStrong = TypeSpec(barlow, 16, 22, 500);
  static const TypeSpec button = TypeSpec(barlow, 17, 22, 600);
  static const TypeSpec secondary = TypeSpec(barlow, 14, 20, 400);
  static const TypeSpec meta = TypeSpec(barlow, 13, 16, 500);

  // --- Zusatz-Tokens aus den Komponenten des Briefs (Plan AN-1) -----------------
  // Zeilenhöhen, die der Brief nicht nennt, sind Annahmen (Größe + 4).

  /// `MapLabel`: Titel 15/20 (`heading`-Familie), Zeile 2 13/16.
  static const TypeSpec mapLabelTitle = TypeSpec(barlow, 15, 20, 600);
  static const TypeSpec mapLabelLine = TypeSpec(barlow, 13, 16, 400);

  /// `StatCell`-Einheit: Condensed 18/20, 500.
  static const TypeSpec statUnit = TypeSpec(barlowCondensed, 18, 20, 500);

  /// `FinaleCard`: Zahl 28 (Zeilenhöhe Annahme 32).
  static const TypeSpec finaleNumber = TypeSpec(barlowCondensed, 28, 32, 600);

  /// Session: Gesamtzeit Condensed 20 (Zeilenhöhe Annahme 24).
  static const TypeSpec sessionTotal = TypeSpec(barlowCondensed, 20, 24, 600);

  /// `CodeField`: Condensed 28 (Zeilenhöhe Annahme 32).
  static const TypeSpec codeField = TypeSpec(barlowCondensed, 28, 32, 600);

  /// Physio-Kernwert: Condensed 26 (Zeilenhöhe Annahme 30).
  static const TypeSpec physioValue = TypeSpec(barlowCondensed, 26, 30, 600);

  // --- Weitere Stile ------------------------------------------------------------

  /// Sprechblase von Manny (14,5/20).
  static const TypeSpec bubble = TypeSpec(barlow, 14.5, 20, 400);

  /// Zustandswort neben einem Schalter („An“, „Aus“): 16/22, 600.
  static const TypeSpec stateLabel = TypeSpec(barlow, 16, 22, 600);
}

/// Bewegung (Brief v3 3.5): **eine** Kurve, drei Dauern, Feier höchstens
/// 1200 ms; keine Federn, Hüpfer oder Dauerschleifen.
abstract final class MotionTokens {
  /// Druck, Umschalter.
  static const Duration fast = Duration(milliseconds: 120);

  /// Menüs, Sheets erscheinen.
  static const Duration base = Duration(milliseconds: 200);

  /// Eintritt, Fortschritt füllt sich.
  static const Duration slow = Duration(milliseconds: 320);

  /// Obergrenze der Feier insgesamt.
  static const Duration celebrate = Duration(milliseconds: 1200);

  /// Die Zahl der Tafel zählt höchstens so lange hoch.
  static const Duration countUp = Duration(milliseconds: 600);

  /// Die eine Kurve der App: `Cubic(0.22, 1, 0.36, 1)`.
  static const Curve curve = Cubic(0.22, 1, 0.36, 1);

  /// Druck-Skalierung (Brief 3.5).
  static const double pressedScale = 0.98;

  /// Der Himmel wird im Hintergrund minütlich neu berechnet
  /// (nie animiert).
  static const Duration worldTick = Duration(minutes: 1);

  // Fortschrittskreis eines laufenden Vorgangs: sichtbar erst nach dieser
  // Verzögerung (Erratum E-3, Löschen-Dialog UI-52).
  static const Duration busyDelay = Duration(milliseconds: 300);

  // Reduzierte Bewegung: höchstens `fast`.
  static const Duration reducedMax = fast;
  // Schiebung Onboarding-Seitenwechsel und Vollbild-Routen (dp).
  static const double routeSlide = 24;
  // Schiebung Sprechblase, Snackbar (dp).
  static const double bubbleSlide = 8;
}

abstract final class SnackbarTokens {
  /// Brief v2, 4: „Eingetragen. Rückgängig“ bleibt 6 s stehen.
  static const Duration standard = Duration(seconds: 6);
  static const Duration short = Duration(seconds: 4);
  static const Duration medium = Duration(seconds: 5);
  static const Duration long = Duration(seconds: 8);
  // Aktion rutscht ab dieser Textskalierung unter den Text (Ergänzung 1, 4).
  static const double actionBelowTextScale = 1.3;
}
