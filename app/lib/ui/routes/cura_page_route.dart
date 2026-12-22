// Seitenroute der App (StartGate, Onboarding, Home, Datenschutz-Platzhalter):
// opak, Einblenden in `dur-base`, bei reduzierter Bewegung höchstens
// `dur-fast`, keine Schiebung (Plan 4.1, 8.1). Die Dauer wird beim Anlegen
// aus `CuraMotion.of(context)` gelesen. [traversalEdgeBehavior] sagt, wohin Tab
// am Rand der Seite führt; `null` = Vorgabe des Navigators.
import 'package:flutter/widgets.dart';

import '../../theme/cura_motion.dart';

Route<T> curaPageRoute<T>(
  BuildContext context,
  WidgetBuilder builder, {
  String? name,
  TraversalEdgeBehavior? traversalEdgeBehavior,
}) {
  final CuraMotion motion = CuraMotion.of(context);
  final Duration duration = motion.duration(motion.base);
  return _CuraPageRoute<T>(
    edgeBehavior: traversalEdgeBehavior,
    settings: RouteSettings(name: name),
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    pageBuilder: (
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondary,
    ) => builder(context),
    transitionsBuilder:
        (
          BuildContext context,
          Animation<double> animation,
          Animation<double> secondary,
          Widget child,
        ) {
          return FadeTransition(
            opacity: animation.drive(CurveTween(curve: motion.curve)),
            child: child,
          );
        },
  );
}

/// `PageRouteBuilder` nimmt das Verhalten am Rand der Tab-Reihenfolge nicht
/// entgegen, die Route kennt es aber.
class _CuraPageRoute<T> extends PageRouteBuilder<T> {
  _CuraPageRoute({
    required super.pageBuilder,
    required super.transitionsBuilder,
    required super.transitionDuration,
    required super.reverseTransitionDuration,
    super.settings,
    this._edgeBehavior,
  });

  final TraversalEdgeBehavior? _edgeBehavior;

  @override
  TraversalEdgeBehavior? get traversalEdgeBehavior => _edgeBehavior;
}
