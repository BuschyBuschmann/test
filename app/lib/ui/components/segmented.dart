// `Segmented` (Design-Brief v3 4): Rahmen `raised` Radius 10, Innenabstand 4;
// Segmente 40 dp sichtbar (Hit 48); gewählt `card` mit Schatten (hell) bzw.
// `ink`/`onInk` (dunkel). Rolle Radio-Gruppe: Zustand und „n von m“ stehen im
// Label (UI-V3-16), Pfeiltasten über den Fokus.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'cura_pressable.dart';

class SegmentedOption<T> {
  const SegmentedOption({required this.value, required this.label});

  final T value;
  final String label;
}

class Segmented<T> extends StatelessWidget {
  const Segmented({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.groupLabel,
  }) : assert(options.length >= 2);

  final List<SegmentedOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;

  /// Gruppenlabel für den Screenreader („Thema“).
  final String? groupLabel;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: groupLabel,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.raised,
          borderRadius: BorderRadius.circular(CuraRadius.segmentFrame),
          border: c.highContrast
              ? Border.all(color: c.control, width: CuraSize.controlBorder)
              : null,
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < options.length; i++)
                Expanded(
                  child: _Cell<T>(
                    option: options[i],
                    selected: options[i].value == value,
                    index: i + 1,
                    total: options.length,
                    onSelected: () => onChanged(options[i].value),
                    colors: c,
                    type: t,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Cell<T> extends StatelessWidget {
  const _Cell({
    required this.option,
    required this.selected,
    required this.index,
    required this.total,
    required this.onSelected,
    required this.colors,
    required this.type,
  });

  final SegmentedOption<T> option;
  final bool selected;
  final int index;
  final int total;
  final VoidCallback onSelected;
  final CuraColors colors;
  final CuraTypography type;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = colors;
    final bool dark = c.isDark;
    final Color? fill = selected ? (dark ? c.ink : c.card) : null;
    final Color ink = selected ? (dark ? c.onInk : c.text1) : c.text2;
    return Semantics(
      container: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      label: S.choiceCardLabel(option.label, selected, index, total),
      onTap: onSelected,
      excludeSemantics: true,
      // Die Trefferfläche endet an der sichtbaren Kante des Segments: zwischen
      // zwei Segmenten bleiben 8 dp (Brief 3.3), am Rand des Rahmens 4 dp.
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CuraRadius.segmentPadding,
        ),
        child: CuraPressable(
          onPressed: onSelected,
          ringRadius: CuraRadius.segmentInner,
          builder: (BuildContext context, bool pressed) => ConstrainedBox(
            constraints: const BoxConstraints(minHeight: CuraSize.touchTarget),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: CuraRadius.segmentPadding,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(CuraRadius.segmentInner),
                  border: selected && c.highContrast
                      ? Border.all(
                          color: c.text1,
                          width: CuraSize.controlBorder,
                        )
                      : null,
                  boxShadow: selected && !dark && c.shadowsEnabled
                      ? CuraShadow.floatingSmall(dark: false)
                      : null,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: CuraDim.segmentVisible,
                  ),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: CuraSpace.s2,
                      ),
                      child: Text(
                        option.label,
                        textAlign: TextAlign.center,
                        style: (selected ? type.bodyStrong : type.body)
                            .copyWith(color: ink),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
