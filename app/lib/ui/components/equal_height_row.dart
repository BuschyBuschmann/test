// `EqualHeightRow` (Brief E-V3-11, 2.1): Zeile der Kachelübersicht, deren
// Kinder gleich hoch sind. Anders als `IntrinsicHeight` verträgt sie Kinder mit
// `LayoutBuilder`: Das Kind wird zuerst mit offener Höhe gemessen, danach mit
// der größten Höhe fest gesetzt. Die Breiten ergeben sich aus [flex] und [gap].
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

class EqualHeightRow extends MultiChildRenderObjectWidget {
  const EqualHeightRow({
    super.key,
    required this.flex,
    required this.gap,
    required super.children,
  });

  /// Anteil je Kind (gleiche Länge wie [children]).
  final List<int> flex;

  /// Abstand zwischen den Kindern.
  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderEqualHeightRow(flex: flex, gap: gap);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderEqualHeightRow renderObject,
  ) {
    renderObject
      ..flex = flex
      ..gap = gap
      // Im zweiten Durchgang haben die Kinder feste Grenzen und sind damit
      // eigene Layout-Grenzen: Ändert sich ihr Inhalt (neue Notiz, Frage
      // besprochen), meldet das die Zeile nicht. Jeder Umbau der Zeile misst
      // deshalb neu (F2-8d).
      ..markNeedsLayout();
  }
}

class EqualHeightRowParentData extends ContainerBoxParentData<RenderBox> {}

class RenderEqualHeightRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, EqualHeightRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, EqualHeightRowParentData> {
  RenderEqualHeightRow({required List<int> flex, required double gap})
    // ignore: prefer_initializing_formals
    : _flex = flex,
      // ignore: prefer_initializing_formals
      _gap = gap;

  List<int> _flex;
  List<int> get flex => _flex;
  set flex(List<int> value) {
    if (_flex.length == value.length &&
        Iterable<int>.generate(value.length)
            .every((int i) => _flex[i] == value[i])) {
      return;
    }
    _flex = value;
    markNeedsLayout();
  }

  double _gap;
  double get gap => _gap;
  set gap(double value) {
    if (_gap == value) return;
    _gap = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! EqualHeightRowParentData) {
      child.parentData = EqualHeightRowParentData();
    }
  }

  List<double> _widths(double total) {
    final int sum = _flex.fold<int>(0, (int a, int b) => a + b);
    final double room = math.max(0, total - _gap * (_flex.length - 1));
    return <double>[for (final int f in _flex) room * f / sum];
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final List<double> widths = _widths(constraints.maxWidth);
    double height = 0;
    int i = 0;
    for (RenderBox? c = firstChild; c != null; c = childAfter(c), i++) {
      final Size s = c.getDryLayout(BoxConstraints.tightFor(width: widths[i]));
      height = math.max(height, s.height);
    }
    return constraints.constrain(Size(constraints.maxWidth, height));
  }

  @override
  void performLayout() {
    final List<double> widths = _widths(constraints.maxWidth);
    double height = 0;
    int i = 0;
    for (RenderBox? c = firstChild; c != null; c = childAfter(c), i++) {
      c.layout(BoxConstraints.tightFor(width: widths[i]), parentUsesSize: true);
      height = math.max(height, c.size.height);
    }
    i = 0;
    double x = 0;
    for (RenderBox? c = firstChild; c != null; c = childAfter(c), i++) {
      c.layout(
        BoxConstraints.tightFor(width: widths[i], height: height),
        parentUsesSize: true,
      );
      (c.parentData! as EqualHeightRowParentData).offset = Offset(x, 0);
      x += widths[i] + _gap;
    }
    size = constraints.constrain(Size(constraints.maxWidth, height));
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToHighestActualBaseline(baseline);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
