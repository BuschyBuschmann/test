// Arbeitsfläche der Session (Brief E-V3-8, 1.1 und 2.1): eine große Anzeige,
// die je nach Lage Wiederholungen, Restzeit, Satzpause, Pausiert oder
// „Übung geschafft“ zeigt. In allen Zuständen dieselben Außenmaße (UI-L4-2):
// meta-Zeile, Zahlenfeld und zwei secondary-Zeilen sind immer reserviert.
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../theme/tokens.dart';
import '../components/cura_pressable.dart';

/// Inhalt der Fläche (reine Daten, damit Zustände leicht zu prüfen sind).
class SurfaceContent {
  const SurfaceContent({
    required this.meta,
    required this.big,
    this.line1,
    this.line2,
    this.paused = false,
    this.done = false,
    this.bigDim = false,
    this.line1Title = false,
  });

  final String meta;
  final String big;
  final String? line1;
  final String? line2;

  /// „Pausiert“: Rand 2 dp, Symbol und Wort statt der Art-Zeile.
  final bool paused;

  /// „Übung geschafft“: Haken-Feld statt der Zahl.
  final bool done;

  /// Zahl in `text2` (Zeit bereit, Pausiert).
  final bool bigDim;
  final bool line1Title;

  String get semantics => <String?>[
    meta,
    done ? null : big,
    line1,
    line2,
  ].whereType<String>().join(', ');
}

class WorkSurface extends StatelessWidget {
  const WorkSurface({
    super.key,
    required this.content,
    this.onTap,
    this.semanticLabel,
    this.focusNode,
    this.bigInset = 0,
    this.compact = false,
  });

  /// Übungsdetail (Ergänzung 4, Abschnitt 10): Radius 12, Höhe mindestens 96,
  /// Zahl in `cardTitle`, eine reservierte `secondary`-Zeile.
  final bool compact;

  final SurfaceContent content;

  /// Seitlicher Freiraum der Zahlenzeile (rechts sitzt „−1“ in der Fläche).
  final double bigInset;

  /// Nur beim Zählen: +1.
  final VoidCallback? onTap;
  final String? semanticLabel;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final TextScaler system = MediaQuery.textScalerOf(context);
    final double secondaryLine = system.scale(
      t.secondary.fontSize! * t.secondary.height!,
    );
    final double metaLine = system.scale(
      t.heading.fontSize! * t.heading.height!,
    );
    final TextStyle bigStyle = compact ? t.cardTitle : t.counter;
    final TextScaler counterScaler = textScalerFor(
      compact ? TypeScale.cardTitle : TypeScale.counter,
      system,
    );
    final double bigLine = counterScaler.scale(
      bigStyle.fontSize! * bigStyle.height!,
    );
    final SurfaceContent k = content;
    final Color bigInk = k.bigDim ? c.text2 : c.text1;
    final double radiusValue = compact
        ? CuraRadius.card
        : CuraSessionDim.surfaceRadius;
    final BorderRadius radius = BorderRadius.circular(radiusValue);
    final Widget metaRow = ConstrainedBox(
      constraints: BoxConstraints(minHeight: metaLine),
      child: Center(
        child: k.paused
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  CuraIcon(
                    CuraIcons.pause,
                    color: c.text1,
                    size: CuraSessionDim.iconInline,
                  ),
                  const SizedBox(width: CuraSpace.s1),
                  Flexible(
                    child: Text(
                      k.meta,
                      textAlign: TextAlign.center,
                      style: t.heading.copyWith(color: c.text1),
                    ),
                  ),
                ],
              )
            : Text(
                k.meta,
                textAlign: TextAlign.center,
                style: t.meta.copyWith(color: c.text2),
              ),
      ),
    );
    final Widget bigBox = Padding(
      padding: EdgeInsets.symmetric(horizontal: bigInset),
      child: SizedBox(
        height: bigLine,
        child: Center(
          child: k.done
              ? SizedBox.square(
                  dimension: CuraSessionDim.doneField,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.ink,
                      borderRadius: BorderRadius.circular(CuraRadius.tile),
                    ),
                    child: Center(
                      child: CuraIcon(CuraIcons.check, color: c.onInk),
                    ),
                  ),
                )
              : LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints box) {
                    // Die Zahl bleibt einzeilig: Passt sie bei 200 % Schrift
                    // nicht in die Breite, schrumpft nur ihr Maßstab (kein
                    // Umbruch, keine Auslassung); die Außenmaße bleiben.
                    final TextStyle style = bigStyle.copyWith(color: bigInk);
                    final TextPainter probe = TextPainter(
                      text: TextSpan(text: k.big, style: style),
                      textDirection: Directionality.of(context),
                      textScaler: counterScaler,
                    )..layout();
                    final double wide = probe.width;
                    probe.dispose();
                    final double factor = counterScaler.scale(
                      CuraSize.textScaleUnit,
                    );
                    final TextScaler fitted = wide > box.maxWidth && wide > 0
                        ? TextScaler.linear(factor * box.maxWidth / wide)
                        : counterScaler;
                    return Text(
                      k.big,
                      textAlign: TextAlign.center,
                      softWrap: false,
                      textScaler: fitted,
                      style: style,
                    );
                  },
                ),
        ),
      ),
    );
    final TextStyle lineStyle = k.line1Title
        ? t.title.copyWith(color: c.text1)
        : t.secondary.copyWith(color: c.text2);
    final Widget lines = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight:
            secondaryLine *
            (compact
                ? CuraDetailDim.surfaceSecondaryLines
                : CuraSessionDim.surfaceSecondaryLines),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (k.line1 != null)
            Text(k.line1!, textAlign: TextAlign.center, style: lineStyle),
          if (k.line2 != null)
            Text(
              k.line2!,
              textAlign: TextAlign.center,
              style: t.secondary.copyWith(color: c.text2),
            ),
        ],
      ),
    );
    final Widget face = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: compact
            ? CuraDetailDim.surfaceMinHeight
            : CuraSessionDim.surfaceMinHeight,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.raised,
          borderRadius: radius,
          border: Border.all(
            color: k.paused ? c.control : c.cardBorder,
            width: k.paused
                ? CuraSessionDim.pausedBorder
                : (c.highContrast ? CuraSize.controlBorder : CuraSize.hairline),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(CuraSessionDim.surfacePadding),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[metaRow, bigBox, lines],
            ),
          ),
        ),
      ),
    );
    if (onTap == null) {
      return Focus(
        focusNode: focusNode,
        child: Semantics(
          container: true,
          label: semanticLabel ?? k.semantics,
          child: ExcludeSemantics(child: face),
        ),
      );
    }
    return CuraPressable(
      onPressed: onTap,
      focusNode: focusNode,
      ringRadius: radiusValue,
      semanticLabel: semanticLabel ?? k.semantics,
      builder: (BuildContext context, bool pressed) => face,
    );
  }
}
