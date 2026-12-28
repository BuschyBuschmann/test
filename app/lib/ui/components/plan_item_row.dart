// `PlanItemRow` (Ergänzung 6, 9.2): eine Position im Plan-Editor, mindestens
// 64 dp. Links der Ziehgriff (48 dp, [handle]) und bei breiter Plan-Spalte
// (ab 560 dp) „Nach oben“ und „Nach unten“ als Symbolknöpfe (48 dp), zwischen
// allen Zielen 8 dp (E-V3-10a Nr. 1), daneben der Text (Name `bodyStrong`,
// Zeile 2 die gesetzten Werte, Zeile 3 Chips) mit Chevron als **ein** Ziel,
// das die Position öffnet. Eine Verletzung steht nie nur in Farbe: Rand 2 dp
// `error` plus Symbol und Text in der Fehlerzeile. Die gewählte Zeile
// (Rechner, rechte Spalte zeigt ihre Position) trägt Fläche `raised` und einen
// Balken 3 dp links in `text1`; eine gegriffene Zeile einen Rand 3 dp `text1`.
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'cura_icon_button.dart';
import 'cura_pressable.dart';
import 'field_hint.dart';

class PlanItemRow extends StatelessWidget {
  const PlanItemRow({
    super.key,
    required this.name,
    required this.valuesLine,
    required this.semanticLabel,
    required this.onOpen,
    this.handle,
    this.chips = const <Widget>[],
    this.issueText,
    this.selected = false,
    this.grabbed = false,
    this.indent = false,
    this.onMoveUp,
    this.onMoveDown,
    this.moveUpLabel = '',
    this.moveDownLabel = '',
    this.showMoveButtons = false,
    this.focusNode,
    this.customActions,
  });

  final String name;

  /// Zeile 2: nur die gesetzten Werte.
  final String valuesLine;

  /// Screenreader-Label der ganzen Zeile (Name, Werte, Chips, Position,
  /// Fehler).
  final String semanticLabel;
  final VoidCallback onOpen;

  /// Ziehgriff (`PlanMoveHandle`, ggf. in einem `ReorderableDragStartListener`);
  /// `null` = nur lesen.
  final Widget? handle;

  /// Chips der Zeile 3 (Freischaltung, Variante).
  final List<Widget> chips;

  /// Kurzer Fehlertext der Zeile 3; `null` = keine Verletzung.
  final String? issueText;
  final bool selected;
  final bool grabbed;

  /// Leichtere Variante direkt unter ihrer Basisübung: nur der Text ist 16 dp
  /// eingerückt, Griff und Pfeile bleiben in ihren Spalten.
  final bool indent;

  /// Pfeile in der Zeile (Plan-Spalte ab 560 dp); `null` = nicht möglich (deaktiviert).
  final bool showMoveButtons;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final String moveUpLabel;
  final String moveDownLabel;
  final FocusNode? focusNode;
  final Map<CustomSemanticsAction, VoidCallback>? customActions;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool bordered = issueText != null || grabbed;
    final Color? edge = grabbed
        ? c.text1
        : (issueText != null ? c.error : null);
    final Widget text = CuraPressable(
      onPressed: onOpen,
      focusNode: focusNode,
      semanticLabel: semanticLabel,
      customSemanticsActions: customActions,
      ringRadius: CuraRadius.control,
      builder: (BuildContext context, bool pressed) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CuraPhysioDim.planRowMin),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: CuraSpace.s2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(name, style: t.bodyStrong.copyWith(color: c.text1)),
                    Text(
                      valuesLine,
                      style: t.secondary.copyWith(color: c.text2),
                    ),
                    if (chips.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: CuraSpace.s1),
                        child: Wrap(
                          spacing: CuraSpace.s2,
                          runSpacing: CuraSpace.s1,
                          children: chips,
                        ),
                      ),
                    if (issueText != null) FieldHint(text: issueText!),
                  ],
                ),
              ),
              const SizedBox(width: CuraSpace.s2),
              CuraIcon(CuraIcons.chevronRight, color: c.text2),
              const SizedBox(width: CuraSpace.s2),
            ],
          ),
        ),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: selected ? c.raised : null,
        borderRadius: BorderRadius.circular(CuraRadius.control),
        border: bordered
            ? Border.all(
                color: edge!,
                width: grabbed
                    ? CuraDim.choiceBorderSelected
                    : CuraSize.controlBorder,
              )
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          if (selected)
            SizedBox(
              width: CuraPhysioDim.sideNavBarWidth,
              height: CuraPhysioDim.planRowMin,
              child: DecoratedBox(decoration: BoxDecoration(color: c.text1)),
            ),
          if (handle != null) ...<Widget>[
            handle!,
            const SizedBox(width: CuraSpace.s2),
          ],
          if (showMoveButtons) ...<Widget>[
            CuraIconButton(
              icon: CuraIcons.arrowUp,
              tooltip: moveUpLabel,
              onPressed: onMoveUp,
              color: onMoveUp == null ? c.text3 : null,
            ),
            const SizedBox(width: CuraSpace.s2),
            CuraIconButton(
              icon: CuraIcons.arrowDown,
              tooltip: moveDownLabel,
              onPressed: onMoveDown,
              color: onMoveDown == null ? c.text3 : null,
            ),
            const SizedBox(width: CuraSpace.s2),
          ],
          if (handle == null && !showMoveButtons)
            const SizedBox(width: CuraSpace.s2),
          Expanded(
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                start: indent ? CuraPhysioDim.planRowIndent : 0,
              ),
              child: text,
            ),
          ),
        ],
      ),
    );
  }
}
