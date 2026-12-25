// `ExerciseImageView` (Brief E-V3-12, 1): ein Bild im Detail, in der Vorschau
// und im Bild-Panel. Volle Breite, Seitenverhältnis des Bildes, `contain` auf
// `raised`, Radius 12, höchstens [maxHeight] hoch (280 dp, im Panel 240 dp);
// Rand wie die Kachel, das Foto bleibt unverändert. Das Label („Bild 1 von 2:
// Ausgangsposition“) setzt der Aufrufer. Ladeflächen und Fehlerzustände des
// Patienten-Detail (F2-9c2) kommen von dort; ohne Bild gibt es keinen Block.
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';

class ExerciseImageView extends StatelessWidget {
  const ExerciseImageView({
    super.key,
    required this.image,
    required this.semanticLabel,
    this.maxHeight = CuraPhysioDim.imageViewMaxHeight,
  });

  final ImageProvider image;
  final String semanticLabel;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final BorderRadius shape = BorderRadius.circular(CuraRadius.card);
    return Semantics(
      container: true,
      image: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.raised,
          borderRadius: shape,
          border: Border.all(
            color: c.highContrast
                ? c.text1.withValues(alpha: CuraPhysioDim.imageBorderHcAlpha)
                : c.cardBorder,
            width: c.highContrast ? CuraSize.controlBorder : CuraSize.hairline,
          ),
        ),
        child: ClipRRect(
          borderRadius: shape,
          child: SizedBox(
            width: double.infinity,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: Image(
                image: image,
                fit: BoxFit.contain,
                gaplessPlayback: true,
                // Bis zum ersten Bild steht die Fläche schon in Ladehöhe (kein
                // Sprung); eine kaputte Datei zeigt den Rückfall, nie Leere.
                frameBuilder:
                    (
                      BuildContext context,
                      Widget child,
                      int? frame,
                      bool synchronous,
                    ) => frame == null && !synchronous
                    ? const SizedBox(height: CuraPhysioDim.imageLoadingHeight)
                    : child,
                errorBuilder:
                    (BuildContext context, Object error, StackTrace? stack) =>
                        SizedBox(
                          height: CuraPhysioDim.imageLoadingHeight,
                          child: Center(
                            child: CuraIcon(
                              CuraIcons.dumbbell,
                              color: c.highContrast ? c.text1 : c.text3,
                              size: CuraIconSize.row,
                            ),
                          ),
                        ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
