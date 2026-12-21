// `PainSlider` (Design-Brief v3 4, Ergänzung 5, 3.3): Schmerz 0 bis 10 in der
// Fläche `raised` (Radius 12, Innenabstand 16). Oben die Zahl als Text
// „Schmerz: 3 von 10“ (`cardTitle`; vor der ersten Wahl „noch nicht gewählt“ in
// `text2`), darunter `−`, die Spur und `+`, darunter die Endbeschriftungen.
// Spur 8 dp `control`, Füllung links vom Griff `text1`, Griff `ink` mit Rand
// 2 dp `page` (vor der Wahl gedämpft: Rand `control`); ein Ton, kein Verlauf,
// kein Farbwechsel nach Wert. Der Wert steht immer als Zahl und Text, nie nur
// als Position.
//
// Bedienung ohne Ziehen: `−` und `+` (je 48 × 48) ändern um 1 (vor der Wahl:
// `+` setzt 1, `−` setzt 0), Tippen auf die Spur setzt den Wert, Pfeiltasten am
// Griff ändern um 1, Seite hoch/runter um 2. Ziehen am Griff geht zusätzlich.
// Die Zahl springt (kein Hochzählen). Screenreader: Slider mit dem Label
// „Schmerz, 3 von 10“, Schrittweite 1; keine Ansage pro Tipp.
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'cura_pressable.dart';
import 'focus_ring.dart';

class PainSlider extends StatefulWidget {
  const PainSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.focusNode,
  });

  /// 0 bis 10; `null` = noch keine Wahl.
  final int? value;
  final ValueChanged<int> onChanged;
  final FocusNode? focusNode;

  @override
  State<PainSlider> createState() => _PainSliderState();
}

class _PainSliderState extends State<PainSlider> {
  static const int _max = CuraCheckupDim.painMax;
  bool _focusVisible = false;

  int _clamp(int v) => v < 0 ? 0 : (v > _max ? _max : v);

  void _set(int v) {
    final int next = _clamp(v);
    if (next != widget.value) widget.onChanged(next);
  }

  void _step(int delta) {
    final int? v = widget.value;
    if (v == null) {
      // Vor der Wahl setzt `+` auf 1 und `−` auf 0 (Ergänzung 5, 3.3).
      _set(delta > 0 ? 1 : 0);
      return;
    }
    _set(v + delta);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final LogicalKeyboardKey k = event.logicalKey;
    int? delta;
    if (k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.arrowUp) {
      delta = 1;
    } else if (k == LogicalKeyboardKey.arrowLeft ||
        k == LogicalKeyboardKey.arrowDown) {
      delta = -1;
    } else if (k == LogicalKeyboardKey.pageUp) {
      delta = CuraCheckupDim.painPageStep;
    } else if (k == LogicalKeyboardKey.pageDown) {
      delta = -CuraCheckupDim.painPageStep;
    }
    if (delta == null) return KeyEventResult.ignored;
    _step(delta);
    return KeyEventResult.handled;
  }

  /// Wert zu einer waagrechten Lage in der Spur (Mitte des Griffs).
  int _valueAt(double dx, double width) {
    const double inset = CuraCheckupDim.painThumb * CuraDim.half;
    final double span = math.max(1, width - 2 * inset);
    final double f = ((dx - inset) / span).clamp(0.0, 1.0);
    return (f * _max).round();
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final int? v = widget.value;
    final double scale = MediaQuery.textScalerOf(context)
        .scale(CuraSize.textScaleUnit);
    final bool stackButtons = scale >= CuraCheckupDim.stackFromScale;
    final bool narrow =
        MediaQuery.sizeOf(context).width < CuraCheckupDim.stackBelowWidth;

    final Widget number = MediaQuery.withClampedTextScaling(
      maxScaleFactor: CuraCheckupDim.painNumberMaxScale,
      child: Text(
        v == null ? S.dcPainNone : S.dcPainValue(v),
        style: t.cardTitle.copyWith(color: v == null ? c.text2 : c.text1),
      ),
    );

    Widget stepButton({
      required CuraIconData icon,
      required String label,
      required int delta,
    }) => CuraPressable(
      onPressed: () => _step(delta),
      semanticLabel: label,
      tooltip: label,
      ringRadius: CuraRadius.control,
      builder: (BuildContext context, bool pressed) => SizedBox.square(
        dimension: CuraSize.touchTarget,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: pressed ? c.raised : c.card,
            borderRadius: BorderRadius.circular(CuraRadius.control),
            border: Border.all(color: c.control, width: CuraDim.choiceBorder),
          ),
          child: Center(child: CuraIcon(icon, color: c.text1)),
        ),
      ),
    );
    final Widget minus = stepButton(
      icon: CuraIcons.minus,
      label: S.dcPainMinus,
      delta: -1,
    );
    final Widget plus = stepButton(
      icon: CuraIcons.plus,
      label: S.dcPainPlus,
      delta: 1,
    );

    final Widget track = LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double width = box.maxWidth;
        const double inset = CuraCheckupDim.painThumb * CuraDim.half;
        final double span = math.max(0, width - 2 * inset);
        final double thumbX = inset + span * (v ?? 0) / _max;
        const double trackTop =
            (CuraSize.touchTarget - CuraCheckupDim.painTrack) * CuraDim.half;
        final Widget bar = Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Positioned(
              left: inset,
              right: inset,
              top: trackTop,
              height: CuraCheckupDim.painTrack,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.control,
                  borderRadius: BorderRadius.circular(
                    CuraCheckupDim.painTrack * CuraDim.half,
                  ),
                ),
              ),
            ),
            if (v != null && v > 0)
              Positioned(
                left: inset,
                width: thumbX - inset,
                top: trackTop,
                height: CuraCheckupDim.painTrack,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.text1,
                    borderRadius: BorderRadius.circular(
                      CuraCheckupDim.painTrack * CuraDim.half,
                    ),
                  ),
                ),
              ),
            for (int i = 0; i <= _max; i++)
              Positioned(
                left:
                    inset +
                    span * i / _max -
                    CuraCheckupDim.painTickWidth * CuraDim.half,
                top:
                    trackTop +
                    CuraCheckupDim.painTrack +
                    CuraSpace.s1 * CuraDim.half,
                width: CuraCheckupDim.painTickWidth,
                height: CuraCheckupDim.painTickHeight,
                child: ColoredBox(color: c.control),
              ),
            Positioned(
              left: thumbX - CuraCheckupDim.painThumb * CuraDim.half,
              top:
                  (CuraSize.touchTarget - CuraCheckupDim.painThumb) *
                  CuraDim.half,
              width: CuraCheckupDim.painThumb,
              height: CuraCheckupDim.painThumb,
              child: FocusRing(
                focused: _focusVisible,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: v == null ? c.card : c.ink,
                    border: Border.all(
                      // Rand in `control` (3:1 gegen die Fläche, hell, dunkel
                      // und HC); ein Rand in `page` hätte 1,1:1 (Matrix).
                      color: c.control,
                      width: CuraCheckupDim.painThumbBorder,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
        return Semantics(
          container: true,
          slider: true,
          label: v == null ? S.dcPainSemantics(null) : S.dcPainName,
          value: v == null ? null : S.dcPainValueSpoken(v),
          // Am Rand bleibt der Wert stehen (die Schritte klemmen), das Paar
          // aus Wert und Schrittwerten muss vollständig sein.
          increasedValue: v == null
              ? null
              : S.dcPainValueSpoken(v >= _max ? v : v + 1),
          decreasedValue: v == null
              ? null
              : S.dcPainValueSpoken(v <= 0 ? v : v - 1),
          onIncrease: () => _step(1),
          onDecrease: () => _step(-1),
          excludeSemantics: true,
          child: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onKeyEvent: _onKey,
            child: FocusableActionDetector(
              focusNode: widget.focusNode,
              mouseCursor: SystemMouseCursors.click,
              onShowFocusHighlight: (bool v) {
                if (_focusVisible != v && mounted) {
                  setState(() => _focusVisible = v);
                }
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (TapDownDetails d) =>
                    _set(_valueAt(d.localPosition.dx, width)),
                onHorizontalDragUpdate: (DragUpdateDetails d) =>
                    _set(_valueAt(d.localPosition.dx, width)),
                child: SizedBox(height: CuraSize.touchTarget, child: bar),
              ),
            ),
          ),
        );
      },
    );

    final Widget controls = stackButtons
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              track,
              const SizedBox(height: CuraSpace.s2),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[minus, plus],
              ),
            ],
          )
        : Row(
            children: <Widget>[
              minus,
              const SizedBox(width: CuraSpace.s2),
              Expanded(child: track),
              const SizedBox(width: CuraSpace.s2),
              plus,
            ],
          );

    final Widget low = Text(
      S.dcPainLow,
      style: t.meta.copyWith(color: c.text2),
    );
    final Widget high = Text(
      S.dcPainHigh,
      textAlign: narrow ? TextAlign.start : TextAlign.end,
      style: t.meta.copyWith(color: c.text2),
    );
    final Widget ends = narrow || stackButtons
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[low, high],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: low),
              const SizedBox(width: CuraSpace.s2),
              Expanded(child: high),
            ],
          );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.raised,
        borderRadius: BorderRadius.circular(CuraRadius.card),
        border: c.highContrast
            ? Border.all(color: c.control, width: CuraSize.controlBorder)
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.all(CuraSpace.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            ExcludeSemantics(child: number),
            const SizedBox(height: CuraSpace.s2),
            controls,
            const SizedBox(height: CuraSpace.s2),
            ends,
          ],
        ),
      ),
    );
  }
}
