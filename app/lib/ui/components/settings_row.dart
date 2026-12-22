// `SettingsRow` (Design-Brief v3 3.3, 7.11): Einstellungs- und Profilzeile,
// mindestens 56 dp, Radius 10, Titel `body`, Wert `secondary` rechts, Pfeil
// bei Zeilen, die weiterführen. Hit-Area die ganze Zeile.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'cura_pressable.dart';

class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.title,
    this.value,
    this.icon,
    this.onPressed,
    this.semanticLabel,
    this.focusNode,
    this.stackLongValue = false,
  });

  final String title;

  /// Aktueller Wert („Automatisch“).
  final String? value;
  final CuraIconData? icon;

  /// `null` = reine Anzeige ohne Pfeil.
  final VoidCallback? onPressed;
  final String? semanticLabel;

  /// Für die Fokusrückgabe nach einem Sheet (Brief 9).
  final FocusNode? focusNode;

  /// Passen Titel und Wert nicht in eine Zeile, steht der Wert linksbündig
  /// unter dem Titel statt rechts umzubrechen (Physio, Zeile „Akte“).
  final bool stackLongValue;

  /// Breite von [text] in einer Zeile.
  static double _lineWidth(BuildContext context, String text, TextStyle style) {
    final TextPainter p = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final double w = p.width.ceilToDouble() + 1;
    p.dispose();
    return w;
  }

  /// Titel und Wert brauchen zusammen mehr als eine Zeile von [width].
  bool _stacks(BuildContext context, CuraTypography t, double width) {
    if (!stackLongValue || value == null) return false;
    final double free =
        width -
        (icon == null ? 0 : CuraDim.rowIcon + CuraSpace.s3) -
        (onPressed == null ? 0 : CuraSpace.s2 + CuraIconSize.row) -
        CuraSpace.s3;
    final double valueWidth = _lineWidth(context, value!, t.secondary);
    return valueWidth > width * CuraDim.settingsValueMaxShare ||
        _lineWidth(context, title, t.body) + valueWidth > free;
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final Widget row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: CuraSize.settingsRow),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CuraSpace.s4,
          vertical: CuraSpace.s2,
        ),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final bool stacked = _stacks(context, t, box.maxWidth);
            final Widget name = Text(
              title,
              style: t.body.copyWith(color: c.text1),
            );
            return Row(
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  CuraIcon(icon!, color: c.text1, size: CuraDim.rowIcon),
                  const SizedBox(width: CuraSpace.s3),
                ],
                // Der Titel nimmt den Rest; der Wert steht rechtsbündig direkt
                // vor dem Pfeil (höchstens die halbe Zeile), alle Pfeile stehen
                // so in einer Spalte.
                Expanded(
                  child: stacked
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            name,
                            Text(
                              value!,
                              style: t.secondary.copyWith(color: c.text2),
                            ),
                          ],
                        )
                      : name,
                ),
                if (value != null && !stacked) ...<Widget>[
                  const SizedBox(width: CuraSpace.s3),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: box.maxWidth * CuraDim.settingsValueMaxShare,
                    ),
                    child: Text(
                      value!,
                      textAlign: TextAlign.end,
                      style: t.secondary.copyWith(color: c.text2),
                    ),
                  ),
                ],
                if (onPressed != null) ...<Widget>[
                  const SizedBox(width: CuraSpace.s2),
                  CuraIcon(CuraIcons.chevronRight, color: c.text2),
                ],
              ],
            );
          },
        ),
      ),
    );
    if (onPressed == null) {
      return Semantics(
        container: true,
        label:
            semanticLabel ??
            (value == null ? title : S.labelWithValue(title, value!)),
        excludeSemantics: true,
        child: row,
      );
    }
    return CuraPressable(
      onPressed: onPressed,
      focusNode: focusNode,
      ringRadius: CuraRadius.control,
      semanticLabel:
          semanticLabel ??
          (value == null ? title : S.labelWithValue(title, value!)),
      builder: (BuildContext context, bool pressed) => DecoratedBox(
        decoration: BoxDecoration(
          color: pressed ? c.raised : null,
          borderRadius: BorderRadius.circular(CuraRadius.control),
        ),
        child: row,
      ),
    );
  }
}
