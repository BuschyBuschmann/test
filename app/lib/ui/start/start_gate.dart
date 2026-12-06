// `StartGate` (Plan 4.1, 6.2): erste Route. Lädt den Zustand und wechselt per
// `pushReplacement` auf das Onboarding (am gespeicherten Schritt, UI-16) oder
// auf Home.
//
// - Unlesbare Daten (N-12): der Controller verwirft sie und setzt
//   [StartNotice.unreadable]; das Onboarding startet bei Schritt 1 mit Hinweis.
// - Plattformfehler oder Programmierfehler beim Lesen: Fehleransicht
//   (`StartErrorView`: `NoticeCard error` mit „Nochmal versuchen“), die Daten
//   bleiben erhalten (A-6).
// - Backend-Modus (Sitzung im [SessionScope], F2-4a1; F2-4a2: Code-Start): `session.start()` statt
//   `controller.load()`; eine nicht abgeschlossene Löschung zeigt die Fehler-
//   ansicht (Daten des Geräts bleiben verborgen). Danach: nicht gebunden →
//   Code-Start, gebunden → Plan laden. Nie Onboarding oder Beispielpfad.
// - Ladeansicht: statische Platzhalter, nach 300 ms Fortschrittskreis (Brief 8).
import 'package:flutter/material.dart';

import '../../l10n/strings_de.dart';
import '../../logic/app_state.dart' show OnboardingState;
import '../../state/app_controller.dart';
import '../../state/app_scope.dart';
import '../../state/backend_session.dart';
import '../../state/session_scope.dart';
import '../components/screen_frame.dart';
import '../routes/app_routes.dart';
import 'start_error_view.dart';
import 'start_loading_screen.dart';

class StartGate extends StatefulWidget {
  const StartGate({super.key, this.startup});

  /// Start statt `controller.load()` (Prüfumgebung, Tests).
  final Future<void> Function(AppController controller)? startup;

  @override
  State<StartGate> createState() => _StartGateState();
}

class _StartGateState extends State<StartGate> {
  bool _started = false;
  bool _failed = false;
  bool _deletionPending = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final AppController controller = AppScope.of(context);
    // `load` benachrichtigt den Controller synchron; das darf nicht im
    // Bauen geschehen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _start(controller);
    });
  }

  Future<void> _start(AppController controller) async {
    try {
      final Future<void> Function(AppController)? startup = widget.startup;
      final BackendSession? session = SessionScope.read(context);
      if (startup != null) {
        await startup(controller);
      } else if (session != null) {
        final SessionStart result = await session.start();
        if (result == SessionStart.deletionPending) {
          if (mounted) setState(() => _deletionPending = true);
          return;
        }
      } else {
        await controller.load();
      }
    } catch (e, stack) {
      // `load` fängt alles selbst ab; das hier sichert eigene Startfunktionen.
      debugPrint('Start fehlgeschlagen: $e\n$stack');
      if (mounted) setState(() => _failed = true);
      return;
    }
    _proceed(controller);
  }

  void _proceed(AppController controller) {
    if (!mounted) return;
    if (_failed || controller.loadStatus == LoadStatus.error) {
      setState(() => _failed = true);
      return;
    }
    final NavigatorState navigator = Navigator.of(context);
    final Route<void> next;
    if (SessionScope.read(context) != null) {
      // Backend-Modus: nie Onboarding, nie Beispielpfad.
      // Gebunden ohne vermerkte Einwilligung: der Code-Start setzt bei der
      // Einwilligung fort (Ergänzung 2 A1).
      next =
          controller.state.account == null || controller.state.consent == null
          ? AppRoutes.codeStart(context)
          : AppRoutes.boundStart(context);
    } else {
      final OnboardingState onboarding = controller.state.onboarding;
      next = onboarding.completed
          ? AppRoutes.home(context)
          : AppRoutes.onboarding(
              context,
              step: onboarding.step,
              notice: controller.startNotice,
            );
    }
    navigator.pushReplacement<void, void>(next);
  }

  Future<void> _retry() async {
    final AppController controller = AppScope.of(context);
    setState(() {
      _failed = false;
      _deletionPending = false;
    });
    if (SessionScope.read(context) != null) {
      // Die Sitzung wiederholt die ganze Startfolge (Löschung fortsetzen,
      // Zustand laden).
      await _start(controller);
      return;
    }
    await controller.retryLoad();
    _proceed(controller);
  }

  @override
  Widget build(BuildContext context) {
    final bool error =
        _failed ||
        _deletionPending ||
        AppScope.of(context).loadStatus == LoadStatus.error;
    return ScreenFrame(
      child: error
          ? StartErrorView(
              onRetry: _retry,
              message: _deletionPending
                  ? S.startDeletionPending
                  : S.startLoadError,
            )
          : const StartLoadingScreen(),
    );
  }
}
