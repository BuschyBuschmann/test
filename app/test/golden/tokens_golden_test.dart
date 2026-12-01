// Token-Goldens des Redesigns v3 (Plan 5.1, V3-1): Farbtafel je Variante
// (`colors_light`, `colors_dark`, `colors_hc`, dazu `colors_hc_dark`) und die
// Typo-Tafel (`typo_board`). Sie zeigen die Tokens aus `lib/theme/` in Moos
// hell, dunkel und Hoher Kontrast mit Barlow und Barlow Condensed.
//
// Diese Bilder sind **Kandidaten**: Erzeugung mit `--update-goldens`, Sichtung
// durch den `ui-designer` in der Design-Abnahme (V3-R), gesammelte Freigabe
// durch den Nutzer nach V3-K (Plan 5.1, RF-N8). Referenz ist ausschließlich
// diese Linux-Umgebung.
@Tags(<String>['golden'])
library;

import 'package:curaone/theme/cura_colors.dart';
import 'package:curaone/theme/cura_theme.dart';
import 'package:curaone/theme/cura_typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

const Size _board = Size(390, 1180);

Future<void> _golden(
  WidgetTester tester,
  Widget board,
  String name, {
  Brightness brightness = Brightness.light,
  bool hc = false,
  Size size = _board,
}) async {
  setViewport(tester, size);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: CuraTheme.build(brightness: brightness, highContrast: hc),
      locale: const Locale('de'),
      supportedLocales: const <Locale>[Locale('de')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: board),
    ),
  );
  await expectLater(
    find.byType(Scaffold),
    matchesGoldenFile('goldens/$name.png'),
  );
}

String _hex(Color c) {
  final String rgb = (c.toARGB32() & 0xFFFFFF)
      .toRadixString(16)
      .padLeft(6, '0')
      .toUpperCase();
  return c.a >= 1 ? '#$rgb' : '#$rgb ${(c.a * 100).round()} %';
}

/// Farbtafel: je Rolle ein Feld mit Name und Wert, auf `page`.
Widget _colorBoard() => Builder(
  builder: (BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final List<(String, Color)> roles = <(String, Color)>[
      ('page', c.page),
      ('card', c.card),
      ('raised', c.raised),
      ('hair', c.hair),
      ('text1', c.text1),
      ('text2', c.text2),
      ('text3', c.text3),
      ('control', c.control),
      ('lead', c.lead),
      ('leadStrong', c.leadStrong),
      ('onLead', c.onLead),
      ('onLead2', c.onLead2),
      ('leadText', c.leadText),
      ('board', c.board),
      ('boardNum', c.boardNum),
      ('boardText2', c.boardText2),
      ('ink', c.ink),
      ('onInk', c.onInk),
      ('reward', c.reward),
      ('rewardText', c.rewardText),
      ('error', c.error),
      ('catPhysio', c.catPhysio),
      ('catArzt', c.catArzt),
      ('scrim', c.scrim),
      ('cardBorder', c.cardBorder),
    ];
    return Container(
      color: c.page,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Text(
            'Moos ${c.isDark ? 'dunkel' : 'hell'}'
            '${c.highContrast ? ' · Hoher Kontrast' : ''}',
            style: t.titleXL.copyWith(color: c.text1),
          ),
          const SizedBox(height: 12),
          for (final (String name, Color color) in roles)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 56,
                    height: 32,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: c.control, width: 1),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '$name  ${_hex(color)}',
                      style: t.secondary.copyWith(color: c.text1),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  },
);

/// Typo-Tafel: alle Stile mit Familie, Größe, Gewicht und einem Beispiel mit
/// Ziffern (tabellarisch).
Widget _typoBoard() => Builder(
  builder: (BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Container(
      color: c.page,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (final MapEntry<String, TextStyle> e
                in t.all.entries) ...<Widget>[
              Text(
                '${e.key} · ${e.value.fontFamily} ${e.value.fontSize} '
                '${e.value.fontWeight?.value}',
                style: t.meta.copyWith(color: c.text2),
              ),
              Text(
                'Heute 12 von 4 · 1011',
                style: e.value.copyWith(color: e.value.color ?? c.text1),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  },
);

void main() {
  group('Farbtafeln (Moos)', () {
    testWidgets('colors_light', (WidgetTester tester) async {
      await _golden(tester, _colorBoard(), 'colors_light');
    });
    testWidgets('colors_dark', (WidgetTester tester) async {
      await _golden(
        tester,
        _colorBoard(),
        'colors_dark',
        brightness: Brightness.dark,
      );
    });
    testWidgets('colors_hc', (WidgetTester tester) async {
      await _golden(tester, _colorBoard(), 'colors_hc', hc: true);
    });
    testWidgets('colors_hc_dark', (WidgetTester tester) async {
      await _golden(
        tester,
        _colorBoard(),
        'colors_hc_dark',
        brightness: Brightness.dark,
        hc: true,
      );
    });
  });

  group('Typo-Tafel (Barlow, Barlow Condensed)', () {
    testWidgets('typo_board', (WidgetTester tester) async {
      await _golden(
        tester,
        _typoBoard(),
        'typo_board',
        size: const Size(390, 2150),
      );
    });
  });
}
