// Stellt Sitzung und Thema des Physio-Bereichs bereit (wie `AppScope` der
// Patienten-App, Plan F2-7). Seiten lesen per `PhysioScope.of(context)` und
// werden bei jeder Änderung der Sitzung neu gebaut.
import 'package:flutter/widgets.dart';

import 'physio_session.dart';
import 'physio_theme_controller.dart';

class PhysioScope extends InheritedNotifier<PhysioSession> {
  const PhysioScope({
    super.key,
    required PhysioSession session,
    required this.theme,
    required super.child,
  }) : super(notifier: session);

  final PhysioThemeController theme;

  static PhysioSession of(BuildContext context) {
    final PhysioSession? s = maybeOf(context);
    assert(s != null, 'Kein PhysioScope im Widget-Baum');
    return s!;
  }

  static PhysioSession? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PhysioScope>()?.notifier;

  static PhysioThemeController themeOf(BuildContext context) {
    final PhysioScope? scope = context
        .dependOnInheritedWidgetOfExactType<PhysioScope>();
    assert(scope != null, 'Kein PhysioScope im Widget-Baum');
    return scope!.theme;
  }

  @override
  bool updateShouldNotify(PhysioScope oldWidget) =>
      super.updateShouldNotify(oldWidget) || theme != oldWidget.theme;
}
