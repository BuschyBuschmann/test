// Home im Backend-Modus ohne den Gebunden-Platzhalter (F2-4b1-5): die echte
// `HomeShell` mit `AppScope`, `SessionScope` und der `SessionPathSource`.
// Bis Paket 6 den Platzhalter ersetzt, erreicht kein Weg der App diese
// Kombination; die Pfad-Tests bauen sie hier, ohne die Tests der App zu
// ändern. Ziele erreichen die Tests über die Navigationsleiste (KONVENTIONEN 11).
import 'package:curaone/state/app_scope.dart';
import 'package:curaone/state/display_controller.dart';
import 'package:curaone/state/display_scope.dart';
import 'package:curaone/state/session_scope.dart';
import 'package:curaone/state/session_sources.dart';
import 'package:curaone/theme/cura_theme.dart';
import 'package:curaone/app.dart' show CuraThemeSelector;
import 'package:curaone/ui/home/home_shell.dart';
import 'package:curaone/ui/path/path_source.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';
import 'backend_rig.dart';
import 'pump_app.dart';

/// Baut Home mit der Sitzung von [rig] und öffnet den Pfad über die Leiste.
Future<void> pumpBackendPath(
  WidgetTester tester,
  Rig rig, {
  Size size = Viewports.phone,
  double textScale = 1,
  DisplayController? display,
  PathSource? source,
  bool openPath = true,
}) async {
  setViewport(tester, size);
  Widget app = MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: CuraTheme.build(),
    locale: const Locale('de'),
    supportedLocales: const <Locale>[Locale('de')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (BuildContext context, Widget? child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: CuraThemeSelector(child: child!),
    ),
    home: const HomeShell(),
  );
  app = PathSourceScope(
    source: source ?? SessionPathSource(rig.session),
    child: app,
  );
  app = AppScope(
    controller: rig.controller,
    child: SessionScope(session: rig.session, child: app),
  );
  if (display != null) {
    app = DisplayScope(controller: display, child: app);
  }
  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
  if (openPath) await openPathTab(tester);
}
