// Maße und Alphas der v3-Basiskomponenten (Design-Brief v3 4, 3.3; V3-2).
// Ablage der Brief-Werte, die `cura_metrics.dart` nicht schon nennt. Außerhalb
// von `lib/theme/` gilt KONVENTIONEN Regel 1.
abstract final class CuraDim {
  /// Hälfte (Radius einer Segmentleiste = halbe Höhe).
  static const double half = 0.5;

  // Knöpfe (Brief 4): Start-Feld 40 dp, Symbol 20 dp.
  static const double startBox = 40;
  static const double buttonPaddingH = 16;
  static const double buttonGap = 12;

  // Haken-Feld der Wahlkarte (24) und der Gesichter-Kachel (20), Haken 16.
  static const double checkField = 24;
  static const double checkFieldSmall = 20;
  static const double checkGlyph = 16;

  // Rand der Wahlkarte: 2 dp, gewählt 3 dp.
  static const double choiceBorder = 2;
  static const double choiceBorderSelected = 3;
  static const double choiceInset = 8;

  // Segmented: sichtbare Segmenthöhe 40 dp (Hit 48).
  static const double segmentVisible = 40;

  // Leiste: Balken 32 × 3 dp, Symbol 24, Zähler-Feld mindestens 18 dp.
  static const double navBarWidth = 32;
  static const double navBarHeight = 3;
  static const double navBadge = 18;
  static const double navContentMin = 56;
  static const double navLabelMaxScale = 1.3;

  // Avatar 40/48 dp, Initialen wachsen bis 130 %.
  static const double avatarSmall = 40;
  static const double avatarLarge = 48;
  static const double avatarMaxScale = 1.3;

  // Hinweiskarte: Symbolfeld 32 dp.
  static const double noticeIconField = 32;

  // Chips: sichtbar 32 dp, Hit 48.
  static const double chipHeight = 32;
  static const double chipPaddingH = 10;

  // Tafel: Haarlinien zwischen den Zellen `onLead` 14 %, offene Segmente
  // `onLead` 30 % (Brief 3.1, 4).
  static const double boardDividerAlpha = 0.14;
  static const double openOnLeadAlpha = 0.30;
  static const double boardPaddingTop = 16;
  static const double starUnderSegment = 12;

  // Termin- und Einstellungszeile: Symbol 20 dp.
  static const double rowIcon = 20;

  // Gesichter der Bewertungsskala (Brief 4): 32 dp, Strich 1,75 dp, Augen
  // 2,5 dp, bei Hohem Kontrast Strich 2,25 dp.
  static const double faceSize = 32;
  static const double faceStroke = 1.75;
  static const double faceStrokeHc = 2.25;

  // Zeilen: Zahl `rowLabel` 28, Bildkachel 48 (Brief 4).
  static const double imageTile = 48;
}
