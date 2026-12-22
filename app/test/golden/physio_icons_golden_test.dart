// Golden der Physio-Symbole (F2-7e, Brief E-V3-10, 1.2): `CuraIcons.physio`
// (neun Symbole) in 24 und 20 dp, je hell, dunkel und Hoher Kontrast
// (hell/dunkel) = 4 Bilder `components_physio_icons_<variante>.png`.
// Eigene Tafel statt der Symbol-Tafel `components_nav_*`: Ein Anhängen an deren
// Wrap schöbe den Rest der Tafel um eine Zeile nach unten (gemessen), die
// bestehenden Goldens bliebe dann nicht byte-gleich. `CuraIcons.all` enthält
// die Symbole weiterhin nicht (`physio_components_test`).
@Tags(<String>['golden'])
library;

import 'package:curaone/theme/cura_colors.dart';
import 'package:curaone/theme/cura_icons.dart';
import 'package:curaone/theme/cura_theme.dart';
import 'package:curaone/theme/cura_typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

Widget _board(BuildContext context) {
  final CuraColors c = CuraColors.of(context);
  Widget label(String t) =>
      Text(t, style: CuraTypography.of(context).meta.copyWith(color: c.text2));
  return Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        label('Physio-Symbole 24 dp, Strich 1,75 dp'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: <Widget>[
            for (final CuraIconData i in CuraIcons.physio)
              CuraIcon(i, color: c.text1, size: CuraIconSize.nav),
          ],
        ),
        const SizedBox(height: 16),
        label('Physio-Symbole 20 dp (Zeile)'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: <Widget>[
            for (final CuraIconData i in CuraIcons.physio)
              CuraIcon(i, color: c.text1, size: CuraIconSize.row),
          ],
        ),
      ],
    ),
  );
}

void main() {
  const Map<String, (Brightness, bool)> variants = <String, (Brightness, bool)>{
    'light': (Brightness.light, false),
    'dark': (Brightness.dark, false),
    'hc': (Brightness.light, true),
    'hc_dark': (Brightness.dark, true),
  };
  group('Physio-Symbole (Kandidaten)', () {
    for (final MapEntry<String, (Brightness, bool)> v in variants.entries) {
      testWidgets('components_physio_icons_${v.key}', (
        WidgetTester tester,
      ) async {
        setViewport(tester, const Size(390, 170));
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: CuraTheme.build(
              brightness: v.value.$1,
              highContrast: v.value.$2,
            ),
            locale: const Locale('de'),
            supportedLocales: const <Locale>[Locale('de')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(
              body: Builder(
                builder: (BuildContext context) => ColoredBox(
                  color: CuraColors.of(context).page,
                  child: _board(context),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await expectLater(
          find.byType(Scaffold),
          matchesGoldenFile('goldens/components_physio_icons_${v.key}.png'),
        );
      });
    }
  });
}
