// `CuraCard` und `PressScale` (Design-Brief v3 3.4, 4): opake Fläche mit
// Haarlinie (Hoher Kontrast: 1,5 dp Rand), ohne Blur, ohne Verlauf. Hell hat
// nur schwebende Karten (`floating`) einen Schatten; Dunkel nie.
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_motion.dart';
import '../../theme/tokens.dart';

/// Fläche der Karte: `card` (Standard), `raised`, `lead` (Moos) oder `board`.
enum CuraCardTone { card, raised, lead, board }

class CuraCard extends StatelessWidget {
  const CuraCard({
    super.key,
    required this.child,
    this.tone = CuraCardTone.card,
    this.padding = const EdgeInsets.all(CuraSpace.s4),
    this.radius = CuraRadius.card,
    this.floating = false,
    this.borderColor,
    this.borderWidth,
  });

  final Widget child;
  final CuraCardTone tone;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// Schwebend (Sheet, Dialog, Eisberg-Karte): Schatten nach Brief 3.4.
  final bool floating;

  /// Eigene Randfarbe (z. B. `error` der Fehlerkarte), sonst Haarlinie.
  final Color? borderColor;

  /// Breite des Rands mit [borderColor] (Standard 1,5 dp).
  final double? borderWidth;

  static Color fillOf(CuraColors c, CuraCardTone tone) => switch (tone) {
    CuraCardTone.card => c.card,
    CuraCardTone.raised => c.raised,
    CuraCardTone.lead => c.lead,
    CuraCardTone.board => c.board,
  };

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final bool flat = tone == CuraCardTone.lead || tone == CuraCardTone.board;
    final Color? edge =
        borderColor ??
        (flat && !c.highContrast
            ? null
            : (tone == CuraCardTone.raised && !c.highContrast
                  ? null
                  : c.cardBorder));
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fillOf(c, tone),
        borderRadius: BorderRadius.circular(radius),
        border: edge == null
            ? null
            : Border.all(
                color: edge,
                width:
                    borderWidth ??
                    (borderColor != null || c.highContrast
                        ? CuraSize.controlBorder
                        : CuraSize.hairline),
              ),
        boxShadow: floating ? CuraShadow.floatingSmall(dark: c.isDark) : null,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Druck: Skalierung 0,98 in 120 ms (Brief 3.5); bei reduzierter Bewegung
/// ohne Zwischenschritt.
class PressScale extends StatelessWidget {
  const PressScale({super.key, required this.pressed, required this.child});

  final bool pressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final CuraMotion motion = CuraMotion.of(context);
    return AnimatedScale(
      scale: pressed ? MotionTokens.pressedScale : 1,
      duration: motion.duration(CuraMotion.fastDuration),
      curve: CuraMotion.easing,
      child: child,
    );
  }
}
