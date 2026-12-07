// Platzhalter des Zweigs „gebunden“ im Backend-Modus (F2-4a1): zeigt den
// Zustand des Plan-Ladens (Plan 8.2) und die gehaltenen Einträge der
// Warteschlange (Plan 8.11).
//
// Bewusst **nicht** Home: Pfad, Heute und Profil sind noch nicht aus dem Plan
// gebaut (F2-4b1, F2-4b2). Home würde einem gebundenen Patienten den
// Beispielpfad zeigen und `PathTabState.skipped` als „geschafft“ (TODO
// F2-4b1). Fällt die Bindung weg, führt die Seite zurück zum Start.
import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../state/app_controller.dart';
import '../../state/app_scope.dart';
import '../../state/backend_session.dart';
import '../../state/session_scope.dart';
import '../../theme/cura_metrics.dart';
import '../components/notice_card.dart';
import '../components/screen_frame.dart';
import '../routes/app_routes.dart';
import 'start_error_view.dart';
import 'start_loading_screen.dart';

// TODO(F2-4b1, F2-4b2): durch Home mit Pfad, Heute und Profil aus dem Plan ersetzen.
class BoundStartPlaceholder extends StatefulWidget {
  const BoundStartPlaceholder({super.key});

  @override
  State<BoundStartPlaceholder> createState() => _BoundStartPlaceholderState();
}

class _BoundStartPlaceholderState extends State<BoundStartPlaceholder> {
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
    // `completeDeletion()` gerufen hat und dieser Platzhalter noch bis zum
    // Ende der Überblendung im Baum steht. Er fällt, sobald die Bindung wieder
    // besteht (die Löschung scheiterte ohne `dataGone`) oder ein Bindungs-
    // verlust gemeldet ist (dann führt der Platzhalter selbst zum Code-Start).
    final bool deleting = controller.isDeleting || controller.isDataGone;
    final bool lost = session?.lostNotice != BindingLostNotice.none;
    // Erfolg erkennt man am Hinweis „gelöscht“ im selben Frame; danach hat der
    // Dialog den Stapel ersetzt, und ein späterer Bindungsverlust darf ihn
    // nicht ein zweites Mal ersetzen.
    if (!bound &&
        controller.isDeleting &&
        !controller.isDataGone &&
        controller.startNotice == StartNotice.deleted) {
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
    final int blocked = session.blockedCount;
    return ScreenFrame(
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(CuraSpace.pageMargin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const NoticeCard(
                kind: NoticeKind.info,
                message: S.planLoadedPlaceholder,
              ),
              if (session.frameworkStale) ...<Widget>[
                const SizedBox(height: CuraSpace.s3),
                const NoticeCard(kind: NoticeKind.stale, message: S.planStale),
              ],
              if (blocked > 0) ...<Widget>[
                const SizedBox(height: CuraSpace.s3),
                NoticeCard(
                  kind: NoticeKind.sync,
                  message: S.outboxBlocked(blocked),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
