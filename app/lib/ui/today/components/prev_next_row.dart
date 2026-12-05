// Zeile „Vorige / Nächste“ unter der Übungskarte: nebeneinander, links und
// rechts am Rand; passen beide nicht in eine Zeile (große Schrift), bricht
// „Nächste“ in eine zweite Zeile um und steht dort **rechtsbündig** (ein
// `Wrap` mit `spaceBetween` setzt ein einzelnes Kind je Zeile nach links).

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Genau zwei Kinder: das erste links, das zweite rechts; bei Platzmangel
/// untereinander (erstes links oben, zweites rechts darunter).
class PrevNextRow extends MultiChildRenderObjectWidget {
  const PrevNextRow({super.key, required super.children, this.runSpacing = 0})
    : assert(children.length == 2);

  /// Abstand zwischen den Zeilen beim Umbruch.
  final double runSpacing;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPrevNext(runSpacing);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {
    (renderObject as _RenderPrevNext).runSpacing = runSpacing;
  }
}

class _PrevNextData extends ContainerBoxParentData<RenderBox> {}

class _RenderPrevNext extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PrevNextData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PrevNextData> {
  _RenderPrevNext(this._runSpacing);

  double _runSpacing;
  set runSpacing(double v) {
    if (v == _runSpacing) return;
    _runSpacing = v;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PrevNextData) child.parentData = _PrevNextData();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _layout(constraints, ChildLayoutHelper.dryLayoutChild);

  @override
  void performLayout() {
    size = _layout(constraints, ChildLayoutHelper.layoutChild, place: true);
  }

  Size _layout(
    BoxConstraints constraints,
    Size Function(RenderBox, BoxConstraints) layoutChild, {
    bool place = false,
  }) {
    final RenderBox first = firstChild!;
    final RenderBox second = childAfter(first)!;
    final BoxConstraints loose = BoxConstraints(maxWidth: constraints.maxWidth);
    final Size a = layoutChild(first, loose);
    final Size b = layoutChild(second, loose);
    final bool oneRow = a.width + b.width <= constraints.maxWidth + 0.01;
    final double width = constraints.maxWidth;
    final double height = oneRow
        ? math.max(a.height, b.height)
        : a.height + _runSpacing + b.height;
    if (place) {
      (first.parentData! as _PrevNextData).offset = Offset(
        0,
        oneRow ? (height - a.height) / 2 : 0,
      );
      (second.parentData! as _PrevNextData).offset = Offset(
        width - b.width,
        oneRow ? (height - b.height) / 2 : a.height + _runSpacing,
      );
    }
    return constraints.constrain(Size(width, height));
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      getMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _layout(
    BoxConstraints(maxWidth: width),
    (RenderBox c, BoxConstraints k) => c.getDryLayout(k),
  ).height;

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) {
    double w = 0;
    visitChildren((RenderObject c) {
      w += (c as RenderBox).getMaxIntrinsicWidth(height);
    });
    return w;
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
