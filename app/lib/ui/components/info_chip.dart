// `InfoChip` (Design-Brief v3 4, 3.3): Chip mit Symbol und Wort/Zahl (Streak,
// Freeze, „Wartet auf Verbindung“). Radius 6, sichtbar 32 dp; mit [onPressed]
// Hit-Area 48 dp. Der Status trägt immer Symbol **und** Text, nie nur Farbe.
// Die Streak-Flamme steht auf hellen Chips in `leadText`, im dunklen Thema in
// `reward` (Brief 3.1, UI-V3-6).
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'cura_pressable.dart';

/// Neutral (Fläche `raised`), auf der Tafel (Fläche der Tafel getönt) oder
/// wartend („Wartet auf Verbindung“: neutral, `text2` mit Pausensymbol und Rand
/// `control`, kein Fehlerrot; E-V3-6).
enum InfoChipTone { neutral, board, waiting }

class InfoChip extends StatelessWidget {
  const InfoChip({
    super.key,
    this.icon,
    required this.label,
    this.tone = InfoChipTone.neutral,
    this.iconColor,
    this.iconSize,
    this.onPressed,
    this.semanticLabel,
  });

  /// `null` nur bei reinen Beziehungen ohne Status („Leichtere Variante von …“):
  /// dort trägt das Wort allein, ein allgemeines Info-Symbol sagt nichts.
  final CuraIconData? icon;
  final String label;
  final InfoChipTone tone;

  /// Farbe des Symbols, sonst die Textfarbe (Flamme: `leadText`/`reward`).
  final Color? iconColor;

  /// Symbolgröße, sonst die Standardgröße (inline 16 dp: „gekürzt“).
  final double? iconSize;
  final VoidCallback? onPressed;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final (Color fill, Color ink, Color? edge) = switch (tone) {
      InfoChipTone.neutral => (c.raised, c.text1, null),
      InfoChipTone.board => (
        c.isDark
            ? c.raised
            : c.onLead.withValues(alpha: CuraDim.boardDividerAlpha),
        c.isDark ? c.text1 : c.onLead,
        // HC: Rand in `onLead`, nicht `control` (dunkel auf Moos: 1,94:1).
        c.highContrast && !c.isDark ? c.onLead : null,
      ),
      InfoChipTone.waiting => (c.card, c.text2, c.control),
    };
    final Widget chip = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: CuraDim.chipHeight),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(CuraRadius.tile),
          border: edge != null || c.highContrast
              ? Border.all(
                  color: edge ?? c.control,
                  width: CuraSize.controlBorder,
                )
              : null,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: CuraDim.chipPaddingH,
            vertical: CuraSpace.s1,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (icon != null) ...<Widget>[
                CuraIcon(
                  icon!,
                  color: iconColor ?? ink,
                  size: iconSize ?? CuraIconSize.row,
                ),
                const SizedBox(width: CuraSpace.s1 + CuraSpace.s1),
              ],
              Flexible(
                child: Text(label, style: t.bodyStrong.copyWith(color: ink)),
              ),
            ],
          ),
        ),
      ),
    );
    if (onPressed == null) {
      return Semantics(
        container: true,
        label: semanticLabel ?? label,
        excludeSemantics: true,
        child: chip,
      );
    }
    return CuraPressable(
      onPressed: onPressed,
      ringRadius: CuraRadius.tile,
      semanticLabel: semanticLabel ?? label,
      builder: (BuildContext context, bool pressed) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CuraSize.touchTarget),
        child: Center(widthFactor: 1, child: chip),
      ),
    );
  }
}
