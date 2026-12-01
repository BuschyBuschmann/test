// Zeitwahl als drei Felder (Design-Brief v3 7.3): 10 · 20 · 30 Min, je 48 dp
// hoch, Abstand 8 dp; gewählt `ink`/`onInk`, sonst `card` mit Haarlinie. Rolle
// Radio-Gruppe: Zustand und „n von m“ stehen im Label (wie `Segmented`).
import 'package:flutter/widgets.dart';

import '../../../l10n/strings_de.dart';
import '../../../theme/cura_colors.dart';
import '../../../theme/cura_metrics.dart';
import '../../../theme/cura_typography.dart';
import '../../components/cura_pressable.dart';

class TimeFields extends StatelessWidget {
  const TimeFields({
    super.key,
    required this.choices,
    required this.selected,
    required this.onSelected,
  });

  final List<int> choices;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: S.timeChoiceGroup,
      child: Row(
        children: <Widget>[
          for (int i = 0; i < choices.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: CuraSpace.s2),
            Expanded(
              child: Semantics(
                container: true,
                inMutuallyExclusiveGroup: true,
                checked: choices[i] == selected,
                label: S.choiceCardLabel(
                  S.timeChoiceText(choices[i]),
                  choices[i] == selected,
                  i + 1,
                  choices.length,
                ),
                onTap: () => onSelected(choices[i]),
                excludeSemantics: true,
                child: CuraPressable(
                  onPressed: () => onSelected(choices[i]),
                  ringRadius: CuraRadius.control,
                  builder: (BuildContext context, bool pressed) =>
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: CuraSize.touchTarget,
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: choices[i] == selected ? c.ink : c.card,
                            borderRadius: BorderRadius.circular(
                              CuraRadius.control,
                            ),
                            border: choices[i] == selected
                                ? null
                                : Border.all(
                                    color: c.highContrast
                                        ? c.control
                                        : c.cardBorder,
                                    width: c.highContrast
                                        ? CuraSize.controlBorder
                                        : CuraSize.hairline,
                                  ),
                          ),
                          child: Center(
                            child: Text(
                              S.timeChoiceText(choices[i]),
                              textAlign: TextAlign.center,
                              style:
                                  (choices[i] == selected
                                          ? t.bodyStrong
                                          : t.body)
                                      .copyWith(
                                        color: choices[i] == selected
                                            ? c.onInk
                                            : c.text1,
                                      ),
                            ),
                          ),
                        ),
                      ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
