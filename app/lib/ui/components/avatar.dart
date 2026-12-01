// `Avatar` (Design-Brief v3 4): Kreis 40 oder 48 dp, Fläche `raised`, mit
// Initialen (`bodyStrong`, wachsen bis 130 %) oder dem Kopf von Manny
// (`kopf.png`). Keine Personenfotos, kein Halo, keine Scheibe (Brief 6).
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'manny.dart';

class Avatar extends StatelessWidget {
  const Avatar({super.key, this.initials, this.size = CuraDim.avatarSmall})
    : assert(initials != null && initials != ''),
      isManny = false;

  /// Manny: Kopf auf `raised`.
  const Avatar.manny({super.key, this.size = CuraDim.avatarSmall})
    : initials = null,
      isManny = true;

  final String? initials;
  final bool isManny;
  final double size;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.raised,
            shape: BoxShape.circle,
            border: c.highContrast
                ? Border.all(color: c.control, width: CuraSize.controlBorder)
                : null,
          ),
          child: ClipOval(
            child: Center(
              child: isManny
                  ? MannyIllustration(
                      height: size,
                      crop: MannyCrop.head,
                      excludeSemantics: true,
                    )
                  : MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                        textScaler: MediaQuery.textScalerOf(context)
                            .clamp(maxScaleFactor: CuraDim.avatarMaxScale),
                      ),
                      child: Text(
                        initials!,
                        style: t.bodyStrong.copyWith(color: c.text1),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
