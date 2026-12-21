// `FadeIn`: Einblenden in 200 ms (`dur-base`, Ergänzung 5, 4); bei reduzierter
// Bewegung steht das Kind sofort da. Ohne Verschiebung, ohne Wiederholung.
// Das Kind bleibt für den Screenreader unverändert (Live-Region des Kindes).
import 'package:flutter/widgets.dart';

import '../../theme/cura_motion.dart';

class FadeIn extends StatelessWidget {
  const FadeIn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final CuraMotion motion = CuraMotion.of(context);
    if (motion.reduced) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: CuraMotion.baseDuration,
      curve: CuraMotion.easing,
      builder: (BuildContext context, double opacity, Widget? child) =>
          Opacity(opacity: opacity, child: child),
      child: child,
    );
  }
}
