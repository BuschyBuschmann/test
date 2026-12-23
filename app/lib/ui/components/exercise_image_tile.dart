// `ExerciseImageTile` und `ExerciseImageBox` (Brief E-V3-12, 1 und 8): die
// Bildfläche einer Übung. Die Kachel ist ein Quadrat von 48 dp (Radius 10,
// Rand Haarlinie `cardBorder`, im Hohen Kontrast 1,5 dp `text1` 40 %); das
// Foto steht unverändert darin (`cover`, kein Filter, keine Tönung, kein
// Verlauf). **Ohne Bild, beim Laden und bei Fehlern** steht die Fläche `card`
// mit `dumbbell` in `text3` (Hoher Kontrast `text1`): der Rückfall der Session,
// nie eine leere Fläche. Die Bilder kommen als `ImageProvider` vom Aufrufer
// (`lib/ui/components/` kennt kein Backend-Paket); ohne Provider erscheint nur
// der Rückfall. Die Kachel ist für den Screenreader ausgeblendet (der Name
// steht daneben).
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';

/// Rahmen eines Übungsbildes (Rand, Radius, Rückfall). [image] `null` = Rückfall.
class ExerciseImageBox extends StatelessWidget {
  const ExerciseImageBox({
    super.key,
    this.image,
    this.fit = BoxFit.cover,
    this.radius = CuraRadius.control,
    this.iconSize = CuraIconSize.row,
    this.background,
  });

  final ImageProvider? image;
  final BoxFit fit;
  final double radius;
  final double iconSize;

  /// Fläche hinter dem Foto bzw. dem Rückfall (Standard `card`).
  final Color? background;

  Widget _fallback(CuraColors c) => Center(
    child: CuraIcon(
      CuraIcons.dumbbell,
      color: c.highContrast ? c.text1 : c.text3,
      size: iconSize,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final BorderRadius shape = BorderRadius.circular(radius);
    final Widget inner = image == null
        ? _fallback(c)
        : Image(
            image: image!,
            fit: fit,
            gaplessPlayback: true,
            errorBuilder: (
              BuildContext context,
              Object error,
              StackTrace? stack,
            ) => _fallback(c),
            frameBuilder: (
              BuildContext context,
              Widget child,
              int? frame,
              bool synchronous,
            ) => frame == null && !synchronous ? _fallback(c) : child,
          );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background ?? c.card,
        borderRadius: shape,
        border: Border.all(
          color: c.highContrast
              ? c.text1.withValues(alpha: CuraPhysioDim.imageBorderHcAlpha)
              : c.cardBorder,
          width: c.highContrast ? CuraSize.controlBorder : CuraSize.hairline,
        ),
      ),
      child: ClipRRect(borderRadius: shape, child: inner),
    );
  }
}

class ExerciseImageTile extends StatelessWidget {
  const ExerciseImageTile({
    super.key,
    this.image,
    this.size = CuraDim.imageTile,
  });

  final ImageProvider? image;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: ExerciseImageBox(image: image),
    ),
  );
}
