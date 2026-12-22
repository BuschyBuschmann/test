// `WarnMarker` (Ergänzung 6, 1.1, 6.1): Marker für offene Warnzeichen in
// Liste und Patientenseite. Rand 2 dp `text1` (auch im Hohen Kontrast),
// Radius 6, Höhe mindestens 28, Fahne 16 dp und Text `meta` 600 in `text1`.
// Nie Farbe als Träger: Symbol und Wort; kein Rot, Grün oder Kupfer, keine
// Zahl, kein Messwert. Der Text bricht um (nie abgeschnitten). Kein Knopf.
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';

class WarnMarker extends StatelessWidget {
  const WarnMarker({
    super.key,
    required this.label,
    this.semanticLabel,
    this.excludeSemantics = false,
  });

  /// Sichtbarer Text („Warnzeichen: Schmerz hoch“, in der Tabelle ohne
  /// Präfix).
  final String label;

  /// Screenreader-Text, wenn er vom sichtbaren abweicht (Tabelle: mit
  /// Präfix).
  final String? semanticLabel;

  /// Der Marker gehört zu einer Zeile, die ihn in ihrem eigenen Label liest.
  final bool excludeSemantics;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final Widget marker = ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: CuraPhysioDim.warnMarkerHeight,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(CuraRadius.tile),
          border: Border.all(
            color: c.text1,
            width: CuraPhysioDim.warnMarkerBorder,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: CuraSpace.s2,
            vertical: CuraSpace.s1,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              CuraIcon(
                CuraIcons.flag,
                color: c.text1,
                size: CuraPhysioDim.warnMarkerIcon,
              ),
              const SizedBox(width: CuraSpace.s1),
              Flexible(
                child: Text(
                  label,
                  style: t.meta.copyWith(
                    color: c.text1,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (excludeSemantics) return ExcludeSemantics(child: marker);
    return Semantics(
      container: true,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: marker,
    );
  }
}
