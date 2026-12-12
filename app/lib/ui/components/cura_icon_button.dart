// `CuraIconButton` (Design-Brief v3 4, 3.3): runder Symbolknopf mit
// Hit-Area 48 × 48 dp, Symbol aus `CuraIcons` in `text1`. Gedrückt und im
// Fokus wechselt die Fläche (`card` → `raised`, Brief 3.5); bei Hohem
// Kontrast trägt der Knopf einen Rand. Der Tooltip ist zugleich das Label für
// den Screenreader. Ersetzt `HeaderIconButton` (v2, Material-Symbole) in den
// Bereichen, die auf v3 stehen.
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import 'cura_pressable.dart';

class CuraIconButton extends StatelessWidget {
  const CuraIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.autofocus = false,
    this.focusNode,
    this.outlined = false,
    this.color,
  });

  final CuraIconData icon;

  /// Tooltip und Screenreader-Label („Zurück“, „Schließen“).
  final String tooltip;
  final VoidCallback? onPressed;
  final bool autofocus;
  final FocusNode? focusNode;

  /// Dauerhafter Rand `control` (Mikrofon-Knopf); sonst nur bei Hohem Kontrast.
  final bool outlined;

  /// Symbolfarbe; `null` = `text1` (Standard). Ein deaktivierter Knopf kann so
  /// leiser gezeichnet werden (`text3`).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    return CuraPressable(
      onPressed: onPressed,
      semanticLabel: tooltip,
      tooltip: tooltip,
      autofocus: autofocus,
      focusNode: focusNode,
      ringRadius: CuraRadius.pill,
      builder: (BuildContext context, bool pressed) {
        return SizedBox.square(
          dimension: CuraSize.touchTarget,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: pressed ? c.raised : null,
              border: outlined || c.highContrast
                  ? Border.all(color: c.control, width: CuraSize.controlBorder)
                  : null,
            ),
            child: Center(
              child: CuraIcon(
                icon,
                color: color ?? c.text1,
                size: CuraIconSize.nav,
                semanticLabel: null,
              ),
            ),
          ),
        );
      },
    );
  }
}
