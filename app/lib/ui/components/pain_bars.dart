// `PainBars` (Brief E-V3-11, 1 und 4.2): die einzige Grafik der Patienten-
// übersicht. Ein Platz je Tag, rechts der jüngste; Höhe proportional zu 0 bis
// 10, Grundlinie als Haarlinie in `control`, Säulen in `control`, die jüngste
// in `leadText` (Hoher Kontrast: Säulen `text1`) mit 3 dp Strich unter der
// Grundlinie, damit sie nicht nur an der Farbe erkennbar ist. Schmerz 0 ist ein
// 2 dp hoher Strich, kein Check-up ein leerer Platz. Keine Schwellenlinie,
// keine Warnfarbe, kein Tooltip, keine Animation. Für den Screenreader
// ausgeblendet: Die Werte stehen als Text daneben. [guides] zeichnet im Detail
// Hilfslinien bei 5 und 10 mit Zahl.
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';

class PainBars extends StatelessWidget {
  const PainBars({
    super.key,
    required this.values,
    this.height,
    this.minHeight,
    this.maxHeight,
    this.guides = false,
  });

  /// Ein Wert je Platz, ältester zuerst; `null` = kein Check-up.
  final List<int?> values;

  /// Feste Höhe; sonst [minHeight] bis [maxHeight] nach dem Platz.
  final double? height;
  final double? minHeight;
  final double? maxHeight;

  /// Hilfslinien bei 5 und 10 mit Zahl (nur im Detail).
  final bool guides;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final CustomPaint paint = CustomPaint(
      size: Size(double.infinity, height ?? maxHeight ?? minHeight ?? 0),
      painter: _PainBarsPainter(
        values: values,
        bar: c.highContrast ? c.text1 : c.control,
        lead: c.highContrast ? c.text1 : c.leadText,
        base: c.highContrast ? c.text1 : c.control,
        guideColor: c.highContrast ? c.text1 : c.hair,
        labelColor: c.text2,
        guideStyle: t.meta.copyWith(color: c.text2),
        guides: guides,
        textScaler: MediaQuery.textScalerOf(context),
        direction: Directionality.of(context),
      ),
    );
    final Widget sized = height != null
        ? SizedBox(height: height, width: double.infinity, child: paint)
        : ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: minHeight ?? 0,
              maxHeight: maxHeight ?? double.infinity,
            ),
            child: paint,
          );
    return ExcludeSemantics(child: sized);
  }
}

class _PainBarsPainter extends CustomPainter {
  _PainBarsPainter({
    required this.values,
    required this.bar,
    required this.lead,
    required this.base,
    required this.guideColor,
    required this.labelColor,
    required this.guideStyle,
    required this.guides,
    required this.textScaler,
    required this.direction,
  });

  final List<int?> values;
  final Color bar;
  final Color lead;
  final Color base;
  final Color guideColor;
  final Color labelColor;
  final TextStyle guideStyle;
  final bool guides;
  final TextScaler textScaler;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final int n = values.length;
    if (n == 0) return;
    final double markRoom = CuraOverviewDim.painLeadMark;
    final double left = guides ? CuraOverviewDim.painAxisLabelWidth : 0;
    final double plotWidth = size.width - left;
    final double baseY = size.height - markRoom;
    // Die Zahl der obersten Hilfslinie (10) steht auf der Linie zentriert:
    // Ihre halbe Höhe bleibt oben frei, damit sie in der Fläche liegt.
    final List<TextPainter> labels = <TextPainter>[
      if (guides)
        for (final int g in CuraOverviewDim.painGuides)
          TextPainter(
            text: TextSpan(
              text: g.toString(),
              style: guideStyle.copyWith(color: labelColor),
            ),
            textDirection: direction,
            textScaler: textScaler,
          )..layout(),
    ];
    final double topRoom = labels.isEmpty ? 0 : labels.last.height / 2;
    final double plotHeight = baseY - topRoom;
    final double gap = plotWidth < CuraOverviewDim.painNarrowBelow
        ? CuraOverviewDim.painGapNarrow
        : CuraOverviewDim.painGap;
    final double slot = (plotWidth - gap * (n - 1)) / n;
    if (slot <= 0 || plotHeight <= 0) return;

    if (guides) {
      final Paint line = Paint()
        ..color = guideColor
        ..strokeWidth = CuraSize.hairline;
      for (int k = 0; k < CuraOverviewDim.painGuides.length; k++) {
        final int g = CuraOverviewDim.painGuides[k];
        final double y = baseY - plotHeight * g / CuraOverviewDim.painMax;
        canvas.drawLine(Offset(left, y), Offset(size.width, y), line);
        final TextPainter tp = labels[k];
        tp.paint(canvas, Offset(0, y - tp.height / 2));
      }
      for (final TextPainter tp in labels) {
        tp.dispose();
      }
    }

    final Paint basePaint = Paint()
      ..color = base
      ..strokeWidth = CuraSize.hairline;
    canvas.drawLine(Offset(left, baseY), Offset(size.width, baseY), basePaint);

    int lastIndex = -1;
    for (int i = n - 1; i >= 0; i--) {
      if (values[i] != null) {
        lastIndex = i;
        break;
      }
    }
    const Radius r = Radius.circular(CuraOverviewDim.painBarRadius);
    for (int i = 0; i < n; i++) {
      final int? v = values[i];
      if (v == null) continue;
      final double h = v <= 0
          ? CuraOverviewDim.painZeroHeight
          : plotHeight *
                (v > CuraOverviewDim.painMax ? CuraOverviewDim.painMax : v) /
                CuraOverviewDim.painMax;
      final double x = left + i * (slot + gap);
      final bool isLead = i == lastIndex;
      canvas.drawRRect(
        RRect.fromLTRBAndCorners(
          x,
          baseY - h,
          x + slot,
          baseY,
          topLeft: r,
          topRight: r,
        ),
        Paint()..color = isLead ? lead : bar,
      );
      if (isLead) {
        canvas.drawRect(
          Rect.fromLTWH(x, baseY, slot, markRoom),
          Paint()..color = lead,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PainBarsPainter old) =>
      old.values != values ||
      old.bar != bar ||
      old.lead != lead ||
      old.guides != guides ||
      old.guideColor != guideColor ||
      old.labelColor != labelColor ||
      old.guideStyle != guideStyle;
}
