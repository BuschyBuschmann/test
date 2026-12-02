// Baustein in Thema, Kontrast, Größe und Pixelverhältnis pumpen (Grundlage der
// Komponententests; Design-Brief v3: kein Hintergrund außer `page`).
import 'package:curaone/state/app_controller.dart';
import 'package:curaone/state/app_scope.dart';
import 'package:curaone/theme/cura_colors.dart';
import 'package:curaone/theme/cura_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die vier Darstellungen (Brief 3.1, 3.6): hell, dunkel, Hoher Kontrast hell
/// und dunkel.
class ThemeLook {
  const ThemeLook(this.brightness, {this.highContrast = false});

  final Brightness brightness;
  final bool highContrast;

  String get name =>
      '${brightness == Brightness.dark ? 'dark' : 'light'}'
      '${highContrast ? '_hc' : ''}';
}

List<ThemeLook> allThemeLooks() => <ThemeLook>[
  for (final Brightness b in Brightness.values) ThemeLook(b),
  for (final Brightness b in Brightness.values)
    ThemeLook(b, highContrast: true),
];

/// Baut die App-Hülle um [child]: Theme, Grund `page` und optional einen
/// [AppController] (Manny-Look).
Widget themedApp(
  Widget child, {
  Brightness brightness = Brightness.light,
  bool highContrast = false,
  double textScale = 1,
  AppController? controller,
  EdgeInsets padding = EdgeInsets.zero,
  Key? boundaryKey,
}) {
  final CuraColors c = brightness == Brightness.dark
      ? (highContrast ? CuraColors.darkHighContrast : CuraColors.dark)
      : (highContrast ? CuraColors.lightHighContrast : CuraColors.light);
  Widget content = ColoredBox(
    color: c.page,
    child: Padding(padding: padding, child: child),
  );
  if (boundaryKey != null) {
    content = RepaintBoundary(key: boundaryKey, child: content);
  }
  if (controller != null) {
    content = AppScope(controller: controller, child: content);
  }
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: CuraTheme.build(brightness: brightness, highContrast: highContrast),
    locale: const Locale('de'),
    supportedLocales: const <Locale>[Locale('de')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (BuildContext context, Widget? app) {
      return MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: app!,
      );
    },
    home: Scaffold(body: content),
  );
}

/// Pumpt [child] in Thema/Kontrast; Pixelverhältnis [dpr].
Future<void> pumpThemed(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
  bool highContrast = false,
  Size size = const Size(390, 844),
  double dpr = 1,
  double textScale = 1,
  AppController? controller,
  EdgeInsets padding = EdgeInsets.zero,
  Key? boundaryKey,
}) async {
  tester.view.physicalSize = size * dpr;
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    themedApp(
      child,
      brightness: brightness,
      highContrast: highContrast,
      textScale: textScale,
      controller: controller,
      padding: padding,
      boundaryKey: boundaryKey,
    ),
  );
}
