// `TokenField` (Brief E-V3-12, 4.6): Eingabefeld „Material hinzufügen“ mit
// Knopf „Hinzufügen“, darunter die Einträge als Chips. Enter fügt hinzu;
// Rückschritt in leerem Feld entfernt **nicht** den letzten Chip. Jeder Chip
// ist 32 dp hoch mit einer Trefferfläche von 48 dp und einem eigenen Ziel
// („Stuhl, entfernen“, Enter entfernt); die Chips brechen um. Darunter
// optional „Schon verwendet“ mit Vorschlägen (Tipp fügt hinzu). Die Fachlogik
// (Leerraum, Dubletten) liegt beim Aufrufer.
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'cura_buttons.dart';
import 'cura_pressable.dart';
import 'cura_text_field.dart';

/// Abstand zwischen Chips nebeneinander (Optik 16 dp).
const double _gap = CuraSpace.s4;

/// Abstand zwischen umgebrochenen Zeilen: Die Trefferflächen sind 48 dp hoch
/// und müssen sich um mindestens 8 dp unterscheiden (Matrix-Regel
/// „Abstand ≥ 8 dp“); optisch bleiben 16 + 8 dp zwischen den 32-dp-Chips.
const double _runGap = CuraSpace.s2;

class TokenField extends StatelessWidget {
  const TokenField({
    super.key,
    required this.label,
    required this.help,
    required this.addLabel,
    required this.controller,
    required this.items,
    required this.onAdd,
    required this.onRemove,
    required this.removeSemantics,
    this.focusNode,
    this.enabled = true,
    this.suggestionsTitle,
    this.suggestions = const <String>[],
    this.suggestionSemantics,
    this.listLabel,
  });

  final String label;

  /// Hilfe unter dem Feld („Zum Beispiel Stuhl oder Theraband“).
  final String help;
  final String addLabel;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final bool enabled;
  final List<String> items;

  /// Fügt den Text im Feld hinzu (Enter und Knopf).
  final ValueChanged<String> onAdd;
  final ValueChanged<String> onRemove;

  /// „Stuhl, entfernen“.
  final String Function(String item) removeSemantics;
  final String? suggestionsTitle;
  final List<String> suggestions;

  /// „Stuhl hinzufügen“ (Vorschlag-Chip).
  final String Function(String item)? suggestionSemantics;
  final String? listLabel;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    // Ab 150 % Schrift steht der Knopf in voller Breite unter dem Feld.
    final bool stacked =
        MediaQuery.textScalerOf(context).scale(CuraSize.textScaleUnit) >=
        CuraPhysioDim.tokenFieldStackFromScale;
    final Widget field = CuraTextField(
      label: label,
      controller: controller,
      focusNode: focusNode,
      enabled: enabled,
      readOnly: !enabled,
      textInputAction: TextInputAction.done,
      onSubmitted: enabled ? onAdd : null,
    );
    Widget addButton({required bool expand}) => SecondaryButton(
      label: addLabel,
      expand: expand,
      onPressed: enabled ? () => onAdd(controller.text) : null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (stacked) ...<Widget>[
          field,
          const SizedBox(height: CuraSpace.s2),
          addButton(expand: true),
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(child: field),
              const SizedBox(width: CuraSpace.s2),
              addButton(expand: false),
            ],
          ),
        const SizedBox(height: CuraSpace.s2),
        Text(help, style: t.secondary.copyWith(color: c.text2)),
        if (items.isNotEmpty) ...<Widget>[
          const SizedBox(height: CuraSpace.s3),
          Semantics(
            container: true,
            explicitChildNodes: true,
            label: listLabel,
            child: Wrap(
              spacing: _gap,
              runSpacing: _runGap,
              children: <Widget>[
                for (final String m in items)
                  _Chip(
                    key: ValueKey<String>('material-$m'),
                    text: m,
                    semanticLabel: removeSemantics(m),
                    icon: CuraIcons.close,
                    onPressed: enabled ? () => onRemove(m) : null,
                  ),
              ],
            ),
          ),
        ],
        if (suggestions.isNotEmpty && suggestionsTitle != null) ...<Widget>[
          const SizedBox(height: CuraSpace.s3),
          Text(suggestionsTitle!, style: t.secondary.copyWith(color: c.text2)),
          Wrap(
            spacing: _gap,
            runSpacing: _runGap,
            children: <Widget>[
              for (final String m in suggestions)
                _Chip(
                  key: ValueKey<String>('suggest-$m'),
                  text: m,
                  semanticLabel: suggestionSemantics?.call(m) ?? m,
                  icon: CuraIcons.plus,
                  onPressed: enabled ? () => onAdd(m) : null,
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.text,
    required this.semanticLabel,
    required this.icon,
    required this.onPressed,
  });

  final String text;
  final String semanticLabel;
  final CuraIconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return CuraPressable(
      onPressed: onPressed,
      semanticLabel: semanticLabel,
      ringRadius: CuraRadius.tile,
      builder: (BuildContext context, bool pressed) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CuraSize.touchTarget),
        child: Align(
          widthFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: CuraPhysioDim.chipVisible,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: pressed ? c.control : c.raised,
                borderRadius: BorderRadius.circular(CuraRadius.tile),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: CuraDim.chipPaddingH,
                  vertical: CuraSpace.s1,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        text,
                        style: t.secondary.copyWith(color: c.text1),
                      ),
                    ),
                    const SizedBox(width: CuraSpace.s2),
                    CuraIcon(icon, color: c.text2, size: CuraDim.metaTagIcon),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
