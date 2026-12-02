// `MannyIllustration` und `MannyAvatar` (Design-Brief v2, Ergänzung 1, 6.1 bis
// 6.6): Manny aus den **finalen PNG-Grafiken** beider Varianten (`brille/`,
// `ohne/`; Posen `normal`, `freudig`, `traurig` und `kopf`). Es gibt keinen
// gezeichneten Platzhalter mehr. Die Figur wird nie umgefärbt, gedreht,
// gespiegelt oder verzerrt (`BoxFit.contain`, quadratische bzw. feste
// Seitenverhältnisse der Leinwand).
//
// Die Variante kommt aus dem Zustand (`AppState.mannyLook`) und gilt in jeder
// Pose und an jeder Stelle; ohne `AppScope` (Bausteintests, Vorschau) gilt die
// Vorbelegung „Mit Brille“. Anlass -> Bild steht zentral in
// `lib/logic/manny_occasions.dart` (`mannyImageFor`). Flutter wählt die
// Dichte-Variante (`2.0x/`, `3.0x/`) selbst; kein Bild wird größer als seine
// Leinwand in dp dargestellt (Körper 158 × 193 dp, Kopf 110 dp).
//
// Brief v3 6: keine Tönung, kein Schatten, kein Rahmen, kein Halo und keine
// Scheibe um Manny. Der **Kopf** (`MannyCrop.head`) ist nie kleiner als 40 dp.
//
// Diese Datei enthält keine Animation (Regel 9): Hüpfen und Wippen gehören zu
// den Feier-Momenten und kommen mit ihnen; bei „Bewegung reduzieren“ ist Manny
// ohnehin statisch (V2-26, V2-74).
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/manny_look.dart';
import '../../logic/manny_occasions.dart';
import '../../state/app_scope.dart';
import '../../theme/cura_metrics.dart';

export '../../logic/manny_occasions.dart' show MannyPose;

enum MannyCrop { full, head }

/// Die Variante, die an [context] gilt: aus dem Zustand, sonst die
/// Vorbelegung.
MannyLook mannyLookOf(BuildContext context) =>
    AppScope.maybeOf(context)?.state.mannyLook ?? MannyLook.defaultLook;

class MannyIllustration extends StatelessWidget {
  const MannyIllustration({
    super.key,
    required this.height,
    this.pose = MannyPose.neutral,
    this.crop = MannyCrop.full,
    this.look,
    this.onTap,
    this.excludeSemantics = false,
  }) : assert(height > 0),
       assert(
         crop == MannyCrop.full
             ? height <= CuraSize.mannyBodyHeight
             : height >= CuraSize.mannyHeadMin &&
                   height <= CuraSize.mannyHeadCanvas,
         'Manny: Körper höchstens 193 dp hoch, Kopf zwischen 40 und 110 dp.',
       );

  /// Höhe der Leinwand in dp (Pfad 88, Onboarding 120, Auswahlkarten bis 190);
  /// beim Kopf zugleich die Breite.
  final double height;
  final MannyPose pose;
  final MannyCrop crop;

  /// Variante; ohne Angabe die gewählte (`AppState.mannyLook`).
  final MannyLook? look;

  /// Nur auf dem Pfad gesetzt: Tipp auf die Figur (plus 8 dp Rand, mindestens
  /// 48 × 48 dp, unten an der Fußlinie) öffnet den Chat. Ohne Wert ist Manny
  /// nicht antippbar (`IgnorePointer`). Manny hat nie eine eigene Fokusstation.
  final VoidCallback? onTap;

  /// Bild-Label ausblenden (Knopf, Avatar und Zeile tragen ihr eigenes Label).
  final bool excludeSemantics;

  /// Zusätzlicher Platz um die Figur, wenn Manny tippbar ist: links, rechts und
  /// oben der Trefferrand bzw. so viel, dass das Mindestquadrat Platz hat;
  /// unten nichts (Fußlinie). Der Besitzer rechnet damit beim Platzieren.
  static EdgeInsets tapInsets(
    Size size, {
    double margin = CuraSize.mannyHitMargin,
    double minSide = CuraSize.touchTarget,
  }) {
    final double x = margin > (minSide - size.width) / 2
        ? margin
        : (minSide - size.width) / 2;
    final double top = margin > minSide - size.height
        ? margin
        : minSide - size.height;
    return EdgeInsets.fromLTRB(x, top, x, 0);
  }

  /// Größe in dp für eine Leinwandhöhe: Körper im Verhältnis 158 : 193, Kopf
  /// quadratisch.
  static Size sizeFor(MannyCrop crop, double height) => crop == MannyCrop.head
      ? Size(height, height)
      : Size(
          height * CuraSize.mannyBodyWidth / CuraSize.mannyBodyHeight,
          height,
        );

  /// Abstand der Fußlinie von der Oberkante der Leinwand (unten bleibt ein
  /// Rand von 8 dp bei 193 dp Leinwandhöhe).
  static double feetFromTop(double height) =>
      height *
      (CuraSize.mannyBodyHeight - CuraSize.mannyBottomMargin) /
      CuraSize.mannyBodyHeight;

  /// Bild der Anlass-Pose (Körper) bzw. der Kopf.
  MannyImage get image =>
      crop == MannyCrop.head ? MannyImage.kopf : mannyImageFor(pose);

  @override
  Widget build(BuildContext context) {
    final MannyLook variant = look ?? mannyLookOf(context);
    final Size size = sizeFor(crop, height);
    final bool tappable = onTap != null;
    // Tippbar: Die Fläche wird um [tapInsets] größer, damit der 8-dp-Rand und
    // das 48-dp-Mindestquadrat auch außerhalb der Figur (und der Bildgrenze)
    // Treffer liefern (Flutter trifft nur innerhalb der Box).
    final EdgeInsets insets = tappable ? tapInsets(size) : EdgeInsets.zero;
    Widget art = Image.asset(
      mannyAssetPath(variant, image),
      width: size.width,
      height: size.height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      excludeFromSemantics: true,
    );
    if (tappable) {
      art = ExcludeFocus(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: onTap,
          child: Padding(padding: insets, child: art),
        ),
      );
    } else {
      art = IgnorePointer(child: art);
    }
    if (excludeSemantics) return ExcludeSemantics(child: art);
    return Semantics(label: S.mannyImageLabel, image: true, child: art);
  }
}
