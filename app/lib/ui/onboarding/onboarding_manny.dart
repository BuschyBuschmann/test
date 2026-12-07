// Manny mit Sprechblase im Onboarding (Design-Brief v3 6, 7.1): Manny `normal`
// 112 dp breit über der Karte, immer linksbündig zur Inhaltsspalte; die Blase
// rechts daneben mit Pfeil nach links; bleiben rechts weniger als 140 dp, steht
// die Blase oberhalb (Pfeil nach unten). Manny ist hier nicht antippbar (kein
// Chat-Einstieg im Onboarding), ohne Halo und ohne Scheibe. Manny zeigt die
// gewählte Variante.
import 'package:flutter/widgets.dart';

import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_roles.dart';
import '../components/manny.dart';
import '../components/manny_bubble.dart';

class OnboardingManny extends StatelessWidget {
  const OnboardingManny({
    super.key,
    required this.text,
    required this.bubbleVisible,
    this.onCloseBubble,
    this.pose = MannyPose.neutral,
  });

  /// Höhe der 112 dp breiten Figur (Verhältnis der Leinwand 158 : 193).
  static const double height =
      CuraDim.mannyOnboardingWidth *
      CuraSize.mannyBodyHeight /
      CuraSize.mannyBodyWidth;

  /// Name-Schritt: Begrüßen, sonst Standard.
  final MannyPose pose;
  final String text;
  final bool bubbleVisible;

  /// `null`: die Blase hat kein X (Code-Schritt, M-2).
  final VoidCallback? onCloseBubble;

  @override
  Widget build(BuildContext context) {
    final Size manny = MannyIllustration.sizeFor(MannyCrop.full, height);
    final Widget figure = MannyIllustration(height: height, pose: pose);
    if (!bubbleVisible) {
      return Align(alignment: Alignment.topLeft, child: figure);
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final BubbleArrow arrow = MannyBubble.arrowFor(
          box.maxWidth - manny.width,
        );
        if (arrow == BubbleArrow.left) {
          final Widget row = Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              figure,
              Flexible(
                child: MannyBubble(text: text, onClose: onCloseBubble),
              ),
            ],
          );
          return Align(alignment: Alignment.topLeft, child: row);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            MannyBubble(
              text: text,
              onClose: onCloseBubble,
              arrow: BubbleArrow.down,
              arrowOffset: (manny.width - CuraComponent.bubbleArrowBase) / 2,
            ),
            figure,
          ],
        );
      },
    );
  }
}
