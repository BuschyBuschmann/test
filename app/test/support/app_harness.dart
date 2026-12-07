import 'package:curaone/app.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/ui/components/bottom_nav.dart';
import 'package:curaone/data/manny_chat_source.dart';
import 'package:curaone/state/app_controller.dart';
import 'package:curaone/state/backend_session.dart';
import 'package:curaone/state/display_controller.dart';
import 'package:curaone/state/session_sources.dart';
import 'package:curaone/ui/path/path_source.dart';
import 'package:curaone/ui/today/today_source.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pump_app.dart';

/// Baut die echte [CuraApp] (StartGate, Routen, Theme) mit [controller].
/// Mit [settle] läuft der Start durch (Laden, Weiterleitung, Einblenden).
///
/// Die App startet auf **Heute** (V3-3, Brief 5.1), wie in der Produktion. Wer
/// einen anderen Ausgangspunkt braucht, geht den echten Weg über die Leiste
/// ([openTab], [openPathTab]).
Future<void> pumpCura(
  WidgetTester tester,
  AppController controller, {
  Size size = Viewports.phone,
  bool settle = true,
  GlobalKey<NavigatorState>? navigatorKey,
  Future<void> Function(AppController)? startup,
  double keyboard = 0,
  MannyChatSource? chatSource,
  PathSource? pathSource,
  TodaySource? todaySource,
  double textScale = 1,
  bool disableAnimations = false,
  bool accessibleNavigation = false,
  bool highContrast = false,
  DisplayController? display,
  BackendSession? session,
}) async {
  setViewport(tester, size);
  if (keyboard > 0) {
    // Eingeblendete Tastatur: Pixelverhältnis 1, also dp = Pixel.
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    addTearDown(tester.view.resetViewInsets);
  }
  await tester.pumpWidget(
    CuraApp(
      controller: controller,
      display: display,
      session: session,
      navigatorKey: navigatorKey,
      startup: startup,
      chatSource: chatSource ?? const ExampleMannyChatSource(),
      // Im Backend-Modus die Quellen der Produktion (`buildProductionBackend`).
      pathSource:
          pathSource ??
          (session == null
              ? const ImmediatePathSource()
              : SessionPathSource(session)),
      todaySource:
          todaySource ??
          (session == null
              ? const ImmediateTodaySource()
              : SessionTodaySource(session)),
      // Overrides wirken nur im `MaterialApp.builder` (Plan 8.1).
      previewWrapper:
          (textScale != 1 ||
              disableAnimations ||
              accessibleNavigation ||
              highContrast)
          ? (BuildContext context, Widget child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
                disableAnimations: disableAnimations,
                accessibleNavigation: accessibleNavigation,
                highContrast: highContrast,
              ),
              child: child,
            )
          : null,
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

/// Tippt das Ziel [label] der Leiste (der echte Weg, wie der Nutzer).
Future<void> openTab(WidgetTester tester, String label) async {
  final Finder nav = find.byType(BottomNav);
  await tester.tap(find.descendant(of: nav, matching: find.text(label)));
  await tester.pumpAndSettle();
}

/// Das Ziel Pfad über die Leiste (die Pfad-Tests beginnen hier; die App
/// startet auf Heute).
Future<void> openPathTab(WidgetTester tester) => openTab(tester, S.navPath);

/// Baut die Wurzel ab (beendet Timer der Snackbar), damit der Test sauber endet.
Future<void> disposeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
}

/// Fängt `SystemNavigator.pop` ab (Android-Zurück auf der ersten Ebene).
/// Liefert die Anzahl der Aufrufe.
class SystemPopRecorder {
  SystemPopRecorder(WidgetTester tester) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'SystemNavigator.pop') count++;
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
  }

  int count = 0;
}

/// App-Lebenszyklus: aus dem Hintergrund zurück (`resumed` kommt nur nach
/// `inactive`, sonst ruft `AppLifecycleListener.onResume` nicht).
void resumeApp(WidgetTester tester) {
  for (final AppLifecycleState s in <AppLifecycleState>[
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(s);
  }
}
