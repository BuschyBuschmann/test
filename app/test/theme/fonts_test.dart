// Schriften als Assets (Plan 8.6, Brief v3 3.2/10.2): Barlow und Barlow
// Condensed als statische TTF, ein OFL-Text, pubspec-Einträge, Lizenz-
// registrierung (A-24) und tatsächliches Rendern in den Gewichten 400 bis 600.
import 'dart:io';

import 'package:curaone/theme/cura_theme.dart';
import 'package:curaone/theme/cura_typography.dart';
import 'package:curaone/theme/font_licenses.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';
import '../support/test_fonts.dart';

void main() {
  test('Font-Dateien liegen im Projekt als TrueType (keine woff2)', () {
    for (final List<String> files in kTestFontFiles.values) {
      for (final String path in files) {
        final File f = File(path);
        expect(f.lengthSync(), greaterThan(50000), reason: path);
        // TrueType-Kennung 0x00010000.
        final List<int> head = f.readAsBytesSync().sublist(0, 4);
        expect(head, <int>[0, 1, 0, 0], reason: '$path ist keine TTF');
      }
    }
    expect(kTestFontFiles[kBarlowFamily]!.length, 3);
    expect(kTestFontFiles[kBarlowCondensedFamily]!.length, 2);
  });

  test('genau ein OFL-Text für beide Familien, alte Schriften entfernt', () {
    final String ofl = File('assets/fonts/OFL-Barlow.txt').readAsStringSync();
    expect(ofl, contains('SIL OPEN FONT LICENSE Version 1.1'));
    expect(ofl, contains('Barlow Project Authors'));
    final List<String> names = Directory('assets/fonts')
        .listSync()
        .map((FileSystemEntity e) => e.uri.pathSegments.last)
        .toList();
    expect(names.where((String n) => n.startsWith('OFL')), <String>[
      'OFL-Barlow.txt',
    ]);
    expect(
      names.where(
        (String n) => n.contains('Bricolage') || n.contains('DMSans'),
      ),
      isEmpty,
    );
    expect(names.where((String n) => n.endsWith('.woff2')), isEmpty);
    expect(names.length, 6);
  });

  test('pubspec deklariert beide Familien mit Gewichten und den OFL-Text', () {
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('family: Barlow\n'));
    expect(pubspec, contains('family: BarlowCondensed'));
    for (final List<String> files in kTestFontFiles.values) {
      for (final String path in files) {
        expect(pubspec, contains(path), reason: path);
      }
    }
    expect(pubspec, contains('weight: 400'));
    expect(pubspec, contains('weight: 500'));
    expect(pubspec, contains('weight: 600'));
    expect(pubspec, contains('assets/fonts/OFL-Barlow.txt'));
    expect(pubspec, isNot(contains('Bricolage')));
    expect(pubspec, isNot(contains('DMSans')));
    expect(pubspec, isNot(contains('weight: 700')));
    expect(pubspec, isNot(contains('weight: 800')));
    // kein google_fonts, keine Laufzeit-Downloads
    expect(pubspec.contains('google_fonts'), isFalse);
  });

  test('pubspec trägt das Eisberg-Asset genau einmal ein (UI-V3-47b)', () {
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    expect(
      RegExp(r'assets/eisberg/\S+').allMatches(pubspec).map((m) => m.group(0)),
      <String?>['assets/eisberg/eisberg_szene.webp'],
    );
    expect(File('assets/eisberg/eisberg_szene.webp').existsSync(), isTrue);
  });

  testWidgets('Lizenzregistrierung: der OFL-Text erscheint genau einmal', (
    WidgetTester tester,
  ) async {
    registerFontLicenses();
    registerFontLicenses(); // idempotent
    final List<LicenseEntry> entries = await tester.runAsync(
      () => LicenseRegistry.licenses.toList(),
    ) as List<LicenseEntry>;
    expect(kFontLicenseAssets.keys, <String>['Barlow, Barlow Condensed']);
    for (final String name in kFontLicenseAssets.keys) {
      final List<LicenseEntry> hits = entries
          .where((LicenseEntry e) => e.packages.contains(name))
          .toList();
      expect(hits.length, 1, reason: name);
      final String text = hits.single.paragraphs
          .map((LicenseParagraph p) => p.text)
          .join('\n');
      expect(text, contains('SIL OPEN FONT LICENSE'), reason: name);
    }
  });

  testWidgets('Schriften rendern: Gewichte und Familien unterscheiden sich', (
    WidgetTester tester,
  ) async {
    final CuraTypography t = CuraTypography.dark;
    final GlobalKey regular = GlobalKey();
    final GlobalKey semi = GlobalKey();
    final GlobalKey condensed = GlobalKey();
    final GlobalKey ahem = GlobalKey();
    await pumpApp(
      tester,
      Column(
        children: <Widget>[
          Text('Hamburgefonstiv', key: regular, style: t.body),
          Text(
            'Hamburgefonstiv',
            key: semi,
            style: t.body.copyWith(fontWeight: FontWeight.w600),
          ),
          Text(
            'Hamburgefonstiv',
            key: condensed,
            style: t.body.copyWith(fontFamily: 'BarlowCondensed'),
          ),
          Text(
            'Hamburgefonstiv',
            key: ahem,
            style: t.body.copyWith(fontFamily: 'GibtEsNicht'),
          ),
        ],
      ),
    );
    double widthOf(GlobalKey k) => tester.getSize(find.byKey(k)).width;
    expect(widthOf(semi), greaterThan(widthOf(regular)));
    expect(widthOf(condensed), lessThan(widthOf(regular)));
    // Die echte Schrift ist geladen (Ersatzschrift hätte andere Breite).
    expect(widthOf(regular), isNot(closeTo(widthOf(ahem), 0.01)));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ziffern sind tabellarisch: „1111“ und „0000“ gleich breit '
      '(UI-V3-10)', (WidgetTester tester) async {
    final CuraTypography t = CuraTypography.dark;
    final GlobalKey ones = GlobalKey();
    final GlobalKey zeros = GlobalKey();
    final GlobalKey onesProp = GlobalKey();
    final GlobalKey zerosProp = GlobalKey();
    // Gleiche Stile ohne die Eigenschaft: proportionale Ziffern.
    final TextStyle proportional = t.titleXL.copyWith(
      fontFeatures: const <FontFeature>[],
    );
    await pumpApp(
      tester,
      Column(
        children: <Widget>[
          Text('1111', key: ones, style: t.titleXL),
          Text('0000', key: zeros, style: t.titleXL),
          Text('1111', key: onesProp, style: proportional),
          Text('0000', key: zerosProp, style: proportional),
        ],
      ),
    );
    double widthOf(GlobalKey k) => tester.getSize(find.byKey(k)).width;
    expect(widthOf(ones), closeTo(widthOf(zeros), 0.01));
    expect(
      widthOf(onesProp),
      lessThan(widthOf(zerosProp) - 1),
      reason: 'ohne tnum ist die 1 schmaler (Gegenprobe)',
    );
  });

  testWidgets('alle Stile rendern ohne Fehler im Theme', (
    WidgetTester tester,
  ) async {
    final CuraTypography t = CuraTypography.dark;
    await pumpApp(
      tester,
      SingleChildScrollView(
        child: Column(
          children: <Widget>[
            for (final MapEntry<String, TextStyle> e in t.all.entries)
              Text(e.key, style: e.value),
          ],
        ),
      ),
    );
    expect(find.byType(Text), findsNWidgets(t.all.length));
    expect(tester.takeException(), isNull);
    // Theme liefert die Erweiterungen.
    final ThemeData theme = CuraTheme.build();
    expect(theme.extension<CuraTypography>(), isNotNull);
  });
}
