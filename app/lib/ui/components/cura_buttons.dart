// `PrimaryButton`, `SecondaryButton`, `CuraTextButton` (Design-Brief v3 4).
// Alle Knöpfe teilen den Radius 10. Primär 56 dp (`ink`/`onInk`), sekundär
// 48 dp (`raised`/`text1`), Text 48 dp ohne Fläche (`text2`). Druck 0,98,
// Fokusring über `CuraPressable`. Der Text bricht um, statt abzuschneiden;
// Höhen sind Mindesthöhen.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'cura_card.dart';
import 'cura_pressable.dart';

/// Primärknopf. Mit [start] die Variante „Start“ (Heute A): links ein Feld
/// 40 dp in `lead` mit Start-Dreieck, rechts optional [meta].
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.start = false,
    this.meta,
    this.semanticLabel,
    this.expand = true,
    this.compact = false,
  });

  final String label;

  /// `null` = deaktiviert (Fläche `raised`, Text `text3`, Rand `control`).
  final VoidCallback? onPressed;
  final bool start;
  final String? meta;
  final String? semanticLabel;

  /// Volle Breite (Standard) oder nur so breit wie der Inhalt.
  final bool expand;

  /// 48 dp hoch (Check-up-Einstieg „Los“).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool enabled = onPressed != null;
    final Color fill = enabled ? c.ink : c.raised;
    final Color ink = enabled ? c.onInk : c.text3;
    return CuraPressable(
      onPressed: onPressed,
      ringRadius: CuraRadius.control,
      semanticLabel:
          semanticLabel ??
          (meta == null ? label : S.labelWithValue(label, meta!)),
      builder: (BuildContext context, bool pressed) => PressScale(
        pressed: pressed,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: compact
                ? CuraSize.secondaryButton
                : CuraSize.primaryButton,
            minWidth: expand ? double.infinity : CuraSize.touchTarget,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(CuraRadius.control),
              border: enabled
                  ? null
                  : Border.all(color: c.control, width: CuraSize.controlBorder),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: start ? CuraSpace.s2 : CuraDim.buttonPaddingH,
                vertical: CuraSpace.s2,
              ),
              child: Row(
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: start
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: <Widget>[
                  if (start) ...<Widget>[
                    SizedBox.square(
                      dimension: CuraDim.startBox,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: c.lead,
                          borderRadius: BorderRadius.circular(CuraRadius.tile),
                        ),
                        child: Center(
                          child: CuraIcon(
                            CuraIcons.play,
                            color: c.onLead,
                            filled: true,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: CuraDim.buttonGap),
                  ],
                  Flexible(
                    fit: start ? FlexFit.tight : FlexFit.loose,
                    child: Text(
                      label,
                      textAlign: start ? TextAlign.start : TextAlign.center,
                      style: t.button.copyWith(color: ink),
                    ),
                  ),
                  if (start && meta != null) ...<Widget>[
                    const SizedBox(width: CuraDim.buttonGap),
                    Flexible(
                      child: Text(
                        meta!,
                        textAlign: TextAlign.end,
                        style: t.secondary.copyWith(color: ink),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sekundärknopf: `raised`, Text `text1`, mindestens 48 dp.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.semanticLabel,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final CuraIconData? icon;
  final String? semanticLabel;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool enabled = onPressed != null;
    final Color ink = enabled ? c.text1 : c.text3;
    return CuraPressable(
      onPressed: onPressed,
      ringRadius: CuraRadius.control,
      semanticLabel: semanticLabel ?? label,
      builder: (BuildContext context, bool pressed) => PressScale(
        pressed: pressed,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: CuraSize.secondaryButton,
            minWidth: expand ? double.infinity : CuraSize.touchTarget,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: c.raised,
              borderRadius: BorderRadius.circular(CuraRadius.control),
              border: c.highContrast || !enabled
                  ? Border.all(color: c.control, width: CuraSize.controlBorder)
                  : null,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: CuraDim.buttonPaddingH,
                vertical: CuraSpace.s2,
              ),
              child: Row(
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (icon != null) ...<Widget>[
                    CuraIcon(icon!, color: ink),
                    const SizedBox(width: CuraSpace.s2),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: t.button.copyWith(color: ink),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Textknopf („Heute nicht“, „Später“): ohne Fläche, Text `text2`, 48 dp.
class CuraTextButton extends StatelessWidget {
  const CuraTextButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return CuraPressable(
      onPressed: onPressed,
      ringRadius: CuraRadius.control,
      semanticLabel: semanticLabel ?? label,
      builder: (BuildContext context, bool pressed) => PressScale(
        pressed: pressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: CuraSize.touchTarget,
            minWidth: CuraSize.touchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CuraSpace.s3,
              vertical: CuraSpace.s2,
            ),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: t.bodyStrong.copyWith(color: c.text2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
