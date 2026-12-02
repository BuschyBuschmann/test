// Abgeleitete Farbrollen und Maße der geteilten Bausteine (U2a; V3-8 auf die
// v3-Bausteine gekürzt). Ablage der Brief-Werte (Plan 14, MINOR-6): keine neuen
// Design-Tokens, sondern Namen für Brief-Werte. Teils stehen sie schon
// in `tokens.dart`/`cura_metrics.dart`; einige Maße (z. B. 280, 140, 2,5,
// 100 ms) sind hier erstmals als Literale abgelegt und stammen aus den Briefs
// (Sprechblase 5.6, Fortschrittskreis, Snackbar-Takt). Außerhalb von
// `lib/theme/` gilt KONVENTIONEN Regel 1.
import 'package:flutter/painting.dart';

import 'cura_colors.dart';
import 'cura_metrics.dart';
import 'tokens.dart';

extension CuraColorRoles on CuraColors {
  /// Pressed: Überlagerung `text1` 10 % (Brief 3.5).
  Color get pressedOverlay =>
      text1.withValues(alpha: Palette.pressedOverlayAlpha);

  /// Griff des Sheets.
  Color get sheetHandle => text1.withValues(alpha: Palette.sheetHandleAlpha);
}

/// Maße einzelner Bausteine, soweit sie in `CuraSize`/`CuraSpace` fehlen.
abstract final class CuraComponent {
  /// Symbolgröße in Bedienelementen.
  static const double iconSize = 24;

  // Fortschrittskreis.
  static const double progressSize = 24;
  static const double progressStroke = 2.5;

  // Sprechblase (Brief 6).
  static const double bubbleMaxWidth = 280;
  static const double bubbleMinSideSpace = 140;
  static const double bubbleArrow = 8;
  static const double bubbleArrowBase = 16;

  // Dialog und Snackbar (Ergänzung 1, Abschnitt 2).
  static const double snackbarPadding = 16;
  static const Duration snackbarTick = Duration(milliseconds: 100);
  static const double snackbarActionPadding = CuraSpace.s3;
  static const double dialogPadding = CuraSpace.s6;
  static const double dialogGap = CuraSpace.s3;

  // Eingabefeld (`CuraTextField`).
  static const double fieldRadius = CuraRadius.card;
  static const double fieldGap = CuraSpace.s2;
}
