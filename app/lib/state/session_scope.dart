// Stellt die [BackendSession] bereit (nur im Backend-Modus; im Demo-Modus gibt
// es keine) und leitet „Fortsetzen“ an sie weiter (Plan 8.11, 8.2).
import 'package:flutter/widgets.dart';

import 'backend_session.dart';

class SessionScope extends InheritedNotifier<BackendSession> {
  const SessionScope({
    super.key,
    required BackendSession? session,
    required super.child,
  }) : super(notifier: session);

  /// Die Sitzung, mit Abhängigkeit (Bau bei jeder Änderung); `null` im
  /// Demo-Modus.
  static BackendSession? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SessionScope>()?.notifier;

  /// Die Sitzung ohne Abhängigkeit.
  static BackendSession? read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SessionScope>()?.notifier;
}

/// Meldet der Sitzung, wenn die App in den Vordergrund zurückkehrt.
class SessionLifecycle extends StatefulWidget {
  const SessionLifecycle({
    super.key,
    required this.session,
    required this.child,
  });

  final BackendSession session;
  final Widget child;

  @override
  State<SessionLifecycle> createState() => _SessionLifecycleState();
}

class _SessionLifecycleState extends State<SessionLifecycle> {
  late final AppLifecycleListener _listener = AppLifecycleListener(
    onResume: () => widget.session.onResume(),
  );

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
