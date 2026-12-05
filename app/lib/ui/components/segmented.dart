// `Segmented` (Design-Brief v3 4): Rahmen `raised` Radius 10, Innenabstand 4;
// Segmente 40 dp sichtbar (Hit 48); gewählt `card` mit Schatten (hell) bzw.
// `ink`/`onInk` (dunkel). Rolle Radio-Gruppe: Zustand und „n von m“ stehen im
// Label (UI-V3-16), Pfeiltasten über den Fokus.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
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
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final bool vertical = _vertical(context, box.maxWidth, t);
        Widget cell(int i) => _Cell<T>(
          option: options[i],
          selected: options[i].value == value,
          index: i + 1,
          total: options.length,
          onSelected: () => onChanged(options[i].value),
          colors: c,
          type: t,
          vertical: vertical,
        );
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
            child: vertical
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (int i = 0; i < options.length; i++) cell(i),
                    ],
                  )
                : IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (int i = 0; i < options.length; i++)
                          Expanded(child: cell(i)),
                      ],
                    ),
                  ),
          ),
        );
      },
    );
  }

  /// Senkrechte Radio-Zeilen ab 130 % Schrift oder wenn ein Label nicht
  /// einzeilig in sein Segment passt: Ein Wort bricht nie in der Mitte um.
  bool _vertical(BuildContext context, double width, CuraTypography t) {
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    if (scaler.scale(CuraSize.textScaleUnit) >=
        CuraDim.segmentedVerticalFromScale) {
      return true;
    }
    final double cell =
        width / options.length -
        2 * CuraRadius.segmentPadding -
        2 * CuraSpace.s2;
    final TextDirection dir = Directionality.of(context);
    for (final SegmentedOption<T> o in options) {
      final TextPainter p = TextPainter(
        text: TextSpan(text: o.label, style: t.bodyStrong),
        textDirection: dir,
        textScaler: scaler,
      )..layout();
      final bool fits = p.width <= cell;
      p.dispose();
      if (!fits) return true;
    }
    return false;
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
    required this.vertical,
  });

  /// Senkrechte Zeile (56 dp, linksbündig, Haken am Ende) statt Segment.
  final bool vertical;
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
        // Senkrecht: 4 dp oben und unten außerhalb der Trefferfläche, damit
        // zwei Zeilen 8 dp Abstand haben (Zeile 56 dp).
        padding: EdgeInsets.symmetric(
          horizontal: CuraRadius.segmentPadding,
          vertical: vertical ? CuraRadius.segmentPadding : 0,
        ),
        child: CuraPressable(
          onPressed: onSelected,
          ringRadius: CuraRadius.segmentInner,
          builder: (BuildContext context, bool pressed) => ConstrainedBox(
            constraints: const BoxConstraints(minHeight: CuraSize.touchTarget),
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: vertical ? 0 : CuraRadius.segmentPadding,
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
                  boxShadow: selected && !dark && !c.highContrast
                      ? CuraShadow.floatingSmall(dark: false)
                      : null,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: vertical
                        ? CuraDim.segmentedRowVisible
                        : CuraDim.segmentVisible,
                  ),
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: vertical ? CuraSpace.s3 : CuraSpace.s2,
                      ),
                      child: vertical
                          ? Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    option.label,
                                    style:
                                        (selected ? type.bodyStrong : type.body)
                                            .copyWith(color: ink),
                                  ),
                                ),
                                if (selected) ...<Widget>[
                                  const SizedBox(width: CuraSpace.s2),
                                  CuraIcon(CuraIcons.check, color: ink),
                                ],
                              ],
                            )
                          : Text(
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
