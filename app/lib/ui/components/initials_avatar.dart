// `InitialsAvatar`: Kreis mit Initialen, ohne Manny-Kopf. Der Physio-Bereich
// nutzt ihn statt `Avatar`, damit er Manny und den Patienten-Zustand nicht
// (auch nicht transitiv) importiert (Ergänzung 6: „ohne Manny“, Regel 24).
// Aussehen wie `Avatar` mit Initialen (Fläche `raised`, `bodyStrong`, Schrift
// wächst bis 130 %, im Hohen Kontrast ein Rand); für den Screenreader stumm.
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';

class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({
    super.key,
    required this.initials,
    this.size = CuraDim.avatarSmall,
  }) : assert(initials != '');

  final String initials;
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
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: MediaQuery.textScalerOf(context)
                      .clamp(maxScaleFactor: CuraDim.avatarMaxScale),
                ),
                child: Text(
                  initials,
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
