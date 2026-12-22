// `PlanPhaseSection` (Ergänzung 6, 9.2): eine Phase des Plans als Karte
// (Radius 12, Haarlinie). Kopf: Nummer in Condensed (Signatur: gezählt wird),
// Titel `title`, darunter „N Wochen · M Übungen“; rechts der Marker „aktuelle
// Phase“ (Symbol und Wort in `leadText`, nur bei der aktuellen Phase) und der
// Knopf „Phase bearbeiten“ (48 dp). Der Kopf ist Überschrift Ebene 2 für den
// Screenreader („Phase 1, Aufbau, 6 Wochen, aktuelle Phase“). Darunter die
// Positionen ([children]), eine Zeile bei leerer Phase und „Übung hinzufügen“.
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'cura_card.dart';
import 'cura_icon_button.dart';

class PlanPhaseSection extends StatelessWidget {
  const PlanPhaseSection({
    super.key,
    required this.number,
    required this.title,
    required this.meta,
    required this.headingLabel,
    required this.children,
    this.current = false,
    this.currentLabel = '',
    this.emptyText,
    this.onEdit,
    this.editLabel = '',
    this.editFocusNode,
    this.footer,
  });

  final int number;
  final String title;

  /// „6 Wochen · 5 Übungen“.
  final String meta;

  /// Screenreader-Label des Kopfes.
  final String headingLabel;
  final bool current;

  /// „aktuelle Phase“.
  final String currentLabel;

  /// Die Positionen der Phase.
  final List<Widget> children;

  /// Text bei leerer Phase („Noch keine Übungen in dieser Phase“).
  final String? emptyText;

  /// „Phase bearbeiten“ (48 dp); `null` = nur lesen.
  final VoidCallback? onEdit;
  final String editLabel;
  final FocusNode? editFocusNode;

  /// Zeile unter den Positionen („Übung hinzufügen“).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return CuraCard(
      padding: const EdgeInsets.all(CuraSpace.s3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Semantics(
                  container: true,
                  header: true,
                  headingLevel: 2,
                  label: headingLabel,
                  excludeSemantics: true,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      SizedBox(
                        width: CuraPhysioDim.planPhaseNumber,
                        child: Text(
                          number.toString(),
                          style: t.rowNumber.copyWith(color: c.text1),
                        ),
                      ),
                      const SizedBox(width: CuraSpace.s2),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              title,
                              style: t.title.copyWith(color: c.text1),
                            ),
                            Text(
                              meta,
                              style: t.secondary.copyWith(color: c.text2),
                            ),
                            if (current)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: CuraSpace.s1,
                                ),
                                child: _CurrentMarker(
                                  label: currentLabel,
                                  color: c.leadText,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (onEdit != null)
                CuraIconButton(
                  icon: CuraIcons.edit,
                  tooltip: editLabel,
                  focusNode: editFocusNode,
                  onPressed: onEdit,
                ),
            ],
          ),
          const SizedBox(height: CuraSpace.s2),
          if (children.isEmpty && emptyText != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: CuraSpace.s2),
              child: Text(
                emptyText!,
                style: t.secondary.copyWith(color: c.text2),
              ),
            ),
          ...children,
          if (footer != null) ...<Widget>[
            const SizedBox(height: CuraSpace.s2),
            footer!,
          ],
        ],
      ),
    );
  }
}

/// „aktuelle Phase“: Symbol `play` (16 dp) und Wort in `leadText`.
class _CurrentMarker extends StatelessWidget {
  const _CurrentMarker({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final CuraTypography t = CuraTypography.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CuraIcon(CuraIcons.play, color: color, size: CuraDim.inlineStartIcon),
        const SizedBox(width: CuraSpace.s1),
        Flexible(
          child: Text(
            label,
            style: t.meta.copyWith(color: color, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
