// Motion-Tokens (Design-Brief v3 3.5): **eine** Kurve `Cubic(0.22, 1, 0.36, 1)`,
// drei Dauern (120/200/320 ms), Feier höchstens 1200 ms; keine Federn.
// Dauern und Kurve als Konstanten und `CuraMotion.of(context)` mit Erkennung von „Bewegung
// reduzieren“. Reduziert gilt, wenn `MediaQuery.disableAnimations` (Android,
// Web) **oder** `accessibilityFeatures.reduceMotion` (iOS meldet „Bewegung
// reduzieren“ nur dort) gesetzt ist oder die Prüfumgebung es per
// [PreviewMotionOverride] erzwingt (`main_preview`, U2p).
import 'package:flutter/widgets.dart';

import 'tokens.dart';

/// Erzwingt „Bewegung reduzieren“ unterhalb dieses Widgets. Nur für die
/// Prüfumgebung (`main_preview`): `reduceMotion` kommt aus dem
/// `platformDispatcher` und lässt sich dort nicht per `MediaQuery` überstimmen
/// (Plan 8.1).
class PreviewMotionOverride extends InheritedWidget {
  const PreviewMotionOverride({
    super.key,
    required this.reduceMotion,
    required super.child,
  });

  final bool reduceMotion;

  static bool? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<PreviewMotionOverride>()
      ?.reduceMotion;

  @override
  bool updateShouldNotify(PreviewMotionOverride oldWidget) =>
      reduceMotion != oldWidget.reduceMotion;
}

@immutable
class CuraMotion {
  const CuraMotion({required this.reduced});

  /// Dauern und Kurve (Brief 3.5). Mit [duration] auf reduzierte Bewegung
  /// abbilden.
  static const Duration fastDuration = MotionTokens.fast;
  static const Duration baseDuration = MotionTokens.base;
  static const Duration slowDuration = MotionTokens.slow;

  /// Feier höchstens 1200 ms gesamt, die Zahl der Tafel zählt höchstens
  /// 600 ms hoch (Brief 3.5).
  static const Duration celebrateDuration = MotionTokens.celebrate;
  static const Duration countUpDuration = MotionTokens.countUp;

  /// Ein laufender Vorgang zeigt seinen Fortschrittskreis erst nach dieser
  /// Zeit (Erratum E-3, UI-52).
  static const Duration busyDelay = MotionTokens.busyDelay;
  static const Curve easing = MotionTokens.curve;

  /// Bewegung reduzieren ist aktiv.
  final bool reduced;

  Duration get fast => fastDuration;
  Duration get base => baseDuration;
  Duration get slow => slowDuration;
  Curve get curve => easing;

  /// Dauer für ein Ein-/Überblenden: bei reduzierter Bewegung höchstens
  /// `fast` (Brief 3.5).
  Duration duration(Duration wanted) {
    if (!reduced) return wanted;
    return wanted > fastDuration ? fastDuration : wanted;
  }

  /// Schiebung in dp: bei reduzierter Bewegung entfällt sie.
  double slide(double dp) => reduced ? 0 : dp;

  static CuraMotion of(BuildContext context) {
    final bool system =
        MediaQuery.disableAnimationsOf(context) ||
        (View.maybeOf(context)
                ?.platformDispatcher
                .accessibilityFeatures
                .reduceMotion ??
            false);
    final bool? preview = PreviewMotionOverride.maybeOf(context);
    return CuraMotion(reduced: preview ?? system);
  }
}
