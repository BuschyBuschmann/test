// `ImageDraftRow` (Brief E-V3-12, 4.3): eine Bildzeile im Baukasten. Links die
// Vorschau (64 dp, 56 dp bei sehr schmalem Fenster; `cover`, Radius 10,
// Haarlinie), Titel `bodyStrong` („Bild 1 · Titelbild“, „Bild 2“), darunter
// der Zustand **als Wort** (nie nur Symbol oder Farbe), rechts `chevronRight`.
// Die Zeile ist **ein** Ziel und öffnet das Bild-Panel. Darunter, durch 8 dp
// getrennt, die eigenen Ziele „Hochladen abbrechen“ (läuft) bzw. „Nochmal
// versuchen“ (fehlgeschlagen, abgebrochen). Eine Prozentzahl gibt es nicht;
// ein Ring (statisch bis 300 ms) zeigt, dass etwas läuft.
import 'dart:async';

import 'package:flutter/material.dart' show CircularProgressIndicator;
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../theme/tokens.dart';
import 'cura_buttons.dart';
import 'cura_pressable.dart';
import 'exercise_image_tile.dart';

enum ImageDraftState { stored, pending, running, failed, cancelled, replacing }

class ImageDraftRow extends StatelessWidget {
  const ImageDraftRow({
    super.key,
    required this.title,
    required this.state,
    required this.stateLabel,
    required this.semanticLabel,
    required this.onPressed,
    this.image,
    this.retryLabel,
    this.onRetry,
    this.cancelLabel,
    this.onCancel,
    this.focusNode,
  });

  final String title;
  final ImageDraftState state;

  /// Wort des Zustands („Gespeichert“, „Wird hochgeladen“ …), bei einem Fehler
  /// mit bekannter Ursache samt dieser („Hochladen fehlgeschlagen · Keine
  /// Verbindung“).
  final String stateLabel;

  /// „Bild 2 von 3, Wird hochgeladen. Doppeltippen zum Bearbeiten“.
  final String semanticLabel;
  final VoidCallback? onPressed;
  final ImageProvider? image;

  final String? retryLabel;
  final VoidCallback? onRetry;
  final String? cancelLabel;
  final VoidCallback? onCancel;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool compact =
        MediaQuery.sizeOf(context).width < CuraPhysioDim.imageRowCompactBelow;
    final double preview = compact
        ? CuraPhysioDim.imageRowPreviewSmall
        : CuraPhysioDim.imageRowPreview;
    final bool failed = state == ImageDraftState.failed;
    final bool running = state == ImageDraftState.running;
    final TextStyle stateStyle = t.secondary.copyWith(
      color: failed ? c.text1 : c.text2,
    );
    final Widget stateLine = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (failed) ...<Widget>[
          Padding(
            padding: const EdgeInsets.only(top: CuraSpace.s1),
            child: CuraIcon(
              CuraIcons.alertTriangle,
              color: c.error,
              size: CuraPhysioDim.imageStateIcon,
            ),
          ),
          const SizedBox(width: CuraSpace.s2),
        ],
        Flexible(child: Text(stateLabel, style: stateStyle)),
        if (running) ...<Widget>[
          const SizedBox(width: CuraSpace.s2),
          const _DelayedRing(),
        ],
      ],
    );
    final Widget row = CuraPressable(
      onPressed: onPressed,
      focusNode: focusNode,
      ringRadius: CuraRadius.control,
      semanticLabel: semanticLabel,
      builder: (BuildContext context, bool pressed) => DecoratedBox(
        decoration: BoxDecoration(
          color: pressed ? c.raised : null,
          borderRadius: BorderRadius.circular(CuraRadius.control),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: CuraPhysioDim.imageRowMin,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CuraSpace.s2,
              vertical: CuraSpace.s2,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                SizedBox.square(
                  dimension: preview,
                  child: ExerciseImageBox(
                    image: image,
                    iconSize: CuraIconSize.nav,
                  ),
                ),
                const SizedBox(width: CuraPhysioDim.exerciseTileGap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(title, style: t.bodyStrong.copyWith(color: c.text1)),
                      stateLine,
                    ],
                  ),
                ),
                const SizedBox(width: CuraSpace.s2),
                CuraIcon(
                  CuraIcons.chevronRight,
                  color: c.text2,
                  size: CuraIconSize.row,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final bool retry =
        (failed || state == ImageDraftState.cancelled) &&
        onRetry != null &&
        retryLabel != null;
    final bool cancel = running && onCancel != null && cancelLabel != null;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: c.hair,
            width: c.highContrast ? CuraSize.controlBorder : CuraSize.hairline,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          row,
          if (retry || cancel) ...<Widget>[
            const SizedBox(height: CuraSpace.s2),
            Padding(
              padding: EdgeInsetsDirectional.only(
                start: CuraSpace.s2 + preview + CuraPhysioDim.exerciseTileGap,
                bottom: CuraSpace.s2,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: CuraTextButton(
                  label: retry ? retryLabel! : cancelLabel!,
                  flushStart: true,
                  onPressed: retry ? onRetry : onCancel,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Ring 20 dp; erst nach 300 ms sichtbar, davor steht die Fläche still.
class _DelayedRing extends StatefulWidget {
  const _DelayedRing();

  @override
  State<_DelayedRing> createState() => _DelayedRingState();
}

class _DelayedRingState extends State<_DelayedRing> {
  Timer? _timer;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(MotionTokens.busyDelay, () {
      if (mounted) setState(() => _shown = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: CuraDim.progressSize,
        child: _shown
            ? CircularProgressIndicator(
                strokeWidth: CuraDim.progressStroke,
                color: c.text1,
              )
            : null,
      ),
    );
  }
}
