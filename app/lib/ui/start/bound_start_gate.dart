// Der Zweig „gebunden“ im Backend-Modus (F2-4a1, F2-4b1-6): wacht über den
// Zustand des Plan-Ladens (Plan 8.2) und zeigt, sobald der Plan da ist, die
// echte `HomeShell` (Pfad aus dem Plan, Heute als Platzhalter ohne Demo-Daten,
// Chats, Profil). Laden und Fehler des Plans, der Besitz des Navigations-
// stapels beim Löschen und der Bindungsverlust sind unverändert.
//
// Fällt die Bindung weg, führt die Seite zurück zum Start.
import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../state/app_controller.dart';
import '../../state/app_scope.dart';
import '../../state/backend_session.dart';
import '../../state/session_scope.dart';
import '../components/screen_frame.dart';
import '../home/home_shell.dart';
import '../routes/app_routes.dart';
import 'start_error_view.dart';
import 'start_loading_screen.dart';

class BoundStartGate extends StatefulWidget {
  const BoundStartGate({super.key});

  @override
  State<BoundStartGate> createState() => _BoundStartGateState();
}

class _BoundStartGateState extends State<BoundStartGate> {
  bool _leaving = false;

  /// „Alles löschen“ läuft oder lief: der Lösch-Dialog ersetzt den Stapel.
  bool _dialogOwnsStack = false;

  /// Die Löschung ist gelungen: der Dialog hat den Stapel schon ersetzt.
  bool _deletionSucceeded = false;

  void _retry(BackendSession session) {
    unawaited(
      session.retryFramework().then<void>(
        (_) {},
        onError: (Object e) => debugPrint('Plan nicht geladen: $e'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final BackendSession? session = SessionScope.maybeOf(context);
    final bool bound = AppScope.of(context).state.account != null;
    final AppController controller = AppScope.of(context);
    // Während „Alles löschen“ läuft, nach seinem Erfolg und nach `dataGone`
    // gehört der Navigationsstapel dem Lösch-Dialog (er ersetzt ihn genau
    // einmal, R-MAJOR-1; bei `localFailure` bleibt er stehen, R-MAJOR-2).
    // Der Besitz bleibt nach dem Erfolg bestehen, auch nachdem der Code-Start
    // `completeDeletion()` gerufen hat und dieses Tor noch bis zum
    // Ende der Überblendung im Baum steht. Er fällt, sobald die Bindung wieder
    // besteht (die Löschung scheiterte ohne `dataGone`) oder ein Bindungs-
    // verlust gemeldet ist (dann führt das Tor selbst zum Code-Start).
    final bool deleting = controller.isDeleting || controller.isDataGone;
    final bool lost = session?.lostNotice != BindingLostNotice.none;
    // Das Ende erkennt man am Hinweis „gelöscht“ bzw. „nicht bestätigt“ im
    // selben Frame; danach hat der
    // Dialog den Stapel ersetzt, und ein späterer Bindungsverlust darf ihn
    // nicht ein zweites Mal ersetzen.
    if (!bound &&
        controller.isDeleting &&
        !controller.isDataGone &&
        (controller.startNotice == StartNotice.deleted ||
            controller.startNotice == StartNotice.deviceDetached)) {
      _deletionSucceeded = true;
    }
    if (bound || (lost && !_deletionSucceeded)) {
      _dialogOwnsStack = false;
    } else if (deleting) {
      _dialogOwnsStack = true;
    }
    if (session == null || !bound) {
      if (_dialogOwnsStack) {
        return const ScreenFrame(child: StartLoadingScreen());
      }
      // Bindung gelöst (oder keine Sitzung): zurück zum Start.
      if (!_leaving) {
        _leaving = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final NavigatorState navigator = Navigator.of(context);
          AppRoutes.restartToCodeStart(navigator);
        });
      }
      return const ScreenFrame(child: StartLoadingScreen());
    }
    switch (session.frameworkStatus) {
      case FrameworkStatus.none:
      case FrameworkStatus.loading:
        if (!session.isFrameworkReady) {
          return const ScreenFrame(child: StartLoadingScreen());
        }
      case FrameworkStatus.error:
        if (!session.isFrameworkReady) {
          return ScreenFrame(
            child: StartErrorView(
              onRetry: () => _retry(session),
              message: S.planLoadError,
            ),
          );
        }
      case FrameworkStatus.ready:
        break;
    }
    return const HomeShell();
  }
}
