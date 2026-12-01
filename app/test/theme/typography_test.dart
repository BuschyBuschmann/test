// Typografie (Design-Brief v3 3.2): Tabelle der Tokens (Familie, Größe/
// Zeilenhöhe, Gewicht), Gewichte 400 bis 600, nichts unter 13 sp, keine
// Kursive, kein negativer Buchstabenabstand, tabellarische Ziffern und die
// Grenzen der Skalierung.

import 'package:curaone/theme/cura_colors.dart';
import 'package:curaone/theme/cura_typography.dart';
import 'package:curaone/theme/tokens.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final CuraTypography t = CuraTypography.light;

  /// Name: (Familie, Größe, Zeilenhöhe, Gewicht).
  const Map<String, (String, double, double, int)> brief =
      <String, (String, double, double, int)>{
        // Tabelle 3.2.
        'boardNumber': ('BarlowCondensed', 56, 56, 600),
        'counter': ('BarlowCondensed', 96, 96, 600),
        'titleXL': ('BarlowCondensed', 36, 40, 600),
        'cardTitle': ('BarlowCondensed', 40, 44, 600),
        'title': ('BarlowCondensed', 24, 28, 600),
        'rowLabel': ('BarlowCondensed', 20, 24, 600),
        'rowNumber': ('BarlowCondensed', 28, 28, 600),
        'resultNumber': ('BarlowCondensed', 44, 48, 600),
        'heading': ('Barlow', 17, 22, 600),
        'body': ('Barlow', 16, 22, 400),
        'bodyStrong': ('Barlow', 16, 22, 500),
        'button': ('Barlow', 17, 22, 600),
        'secondary': ('Barlow', 14, 20, 400),
        'meta': ('Barlow', 13, 16, 500),
        // Zusatz-Tokens (Plan AN-1).
        'boardNumberCompact': ('BarlowCondensed', 44, 44, 600),
        'mapLabelTitle': ('Barlow', 15, 20, 600),
        'mapLabelLine': ('Barlow', 13, 16, 400),
        'statUnit': ('BarlowCondensed', 18, 20, 500),
        'finaleNumber': ('BarlowCondensed', 28, 32, 600),
        'sessionTotal': ('BarlowCondensed', 20, 24, 600),
        'codeField': ('BarlowCondensed', 28, 32, 600),
        'physioValue': ('BarlowCondensed', 26, 30, 600),
      };

  /// Übergangs-Stile der v2-Komponenten (V3-8 entfernt).
  const Set<String> transitional = <String>{
    'display',
    'titleHeader',
    'counterUnit',
    'numeral',
    'numeralSmall',
    'numeralLarge',
    'label',
    'caption',
    'chip',
    'bubble',
    'segment',
    'segmentSelected',
  };

  test('Tabelle 3.2 und Zusatz-Tokens: Familie, Größe, Zeile, Gewicht', () {
    expect(t.all.keys.toSet(), <String>{...brief.keys, ...transitional});
    for (final MapEntry<String, (String, double, double, int)> e
        in brief.entries) {
      final TextStyle s = t.all[e.key]!;
      final (String family, double size, double line, int weight) = e.value;
      expect(s.fontFamily, family, reason: e.key);
      expect(s.fontSize, size, reason: e.key);
      expect(s.height! * s.fontSize!, closeTo(line, 1e-9), reason: e.key);
      expect(s.fontWeight!.value, weight, reason: e.key);
    }
  });

  test('UI-V3-9: alle Stile gleich oder über 13 sp, Gewicht 400 bis 600', () {
    for (final MapEntry<String, TextStyle> e in t.all.entries) {
      expect(e.value.fontSize, greaterThanOrEqualTo(13), reason: e.key);
      expect(
        e.value.fontWeight!.value,
        inInclusiveRange(400, 600),
        reason: e.key,
      );
    }
  });

  test(
    'keine Kursive, keine Versalien mit Sperrung, kein negativer Abstand',
    () {
      for (final MapEntry<String, TextStyle> e in t.all.entries) {
        expect(e.value.fontStyle, isNull, reason: '${e.key} kursiv');
        expect(
          e.value.letterSpacing ?? 0,
          greaterThanOrEqualTo(0),
          reason: e.key,
        );
        expect(e.value.letterSpacing ?? 0, 0, reason: '${e.key} Sperrung');
        expect(e.value.fontVariations, isNull, reason: 'statische TTF');
      }
    },
  );

  test('UI-V3-10: alle Stile mit tabellarischen Ziffern', () {
    for (final MapEntry<String, TextStyle> e in t.all.entries) {
      expect(
        e.value.fontFeatures,
        contains(const FontFeature.tabularFigures()),
        reason: e.key,
      );
    }
  });

  test('nur Barlow und Barlow Condensed (alte Schriften sind entfallen)', () {
    for (final MapEntry<String, TextStyle> e in t.all.entries) {
      expect(
        <String>{'Barlow', 'BarlowCondensed'},
        contains(e.value.fontFamily),
        reason: e.key,
      );
    }
    // Zahlen und Titel in Condensed, Text in Barlow.
    for (final String name in <String>[
      'boardNumber',
      'counter',
      'titleXL',
      'cardTitle',
      'title',
      'rowLabel',
      'statUnit',
      'codeField',
    ]) {
      expect(t.all[name]!.fontFamily, 'BarlowCondensed', reason: name);
    }
    for (final String name in <String>[
      'heading',
      'body',
      'bodyStrong',
      'button',
      'secondary',
      'meta',
    ]) {
      expect(t.all[name]!.fontFamily, 'Barlow', reason: name);
    }
  });

  test('Skalierungsgrenzen: nur boardNumber, counter, cardTitle bis 130 %', () {
    const Set<TypeSpec> limited = <TypeSpec>{
      TypeScale.boardNumber,
      TypeScale.boardNumberCompact,
      TypeScale.resultNumber,
      TypeScale.counter,
      TypeScale.cardTitle,
    };
    const List<TypeSpec> all = <TypeSpec>[
      TypeScale.boardNumber,
      TypeScale.boardNumberCompact,
      TypeScale.resultNumber,
      TypeScale.counter,
      TypeScale.titleXL,
      TypeScale.cardTitle,
      TypeScale.title,
      TypeScale.rowLabel,
      TypeScale.rowNumber,
      TypeScale.heading,
      TypeScale.body,
      TypeScale.bodyStrong,
      TypeScale.button,
      TypeScale.secondary,
      TypeScale.meta,
      TypeScale.mapLabelTitle,
      TypeScale.mapLabelLine,
      TypeScale.statUnit,
      TypeScale.finaleNumber,
      TypeScale.sessionTotal,
      TypeScale.codeField,
      TypeScale.physioValue,
    ];
    for (final TypeSpec s in all) {
      if (limited.contains(s)) {
        expect(s.maxTextScale, 1.3);
      } else {
        expect(s.maxTextScale, isNull, reason: '${s.size}');
      }
    }
    expect(TypeScale.limitedTextScale, 1.3);
  });

  test('textScalerFor: begrenzte Stile wachsen höchstens bis 130 %', () {
    const TextScaler system = TextScaler.linear(2.0);
    expect(
      textScalerFor(TypeScale.boardNumber, system).scale(10),
      closeTo(13, 1e-9),
    );
    expect(
      textScalerFor(TypeScale.counter, system).scale(10),
      closeTo(13, 1e-9),
    );
    expect(
      textScalerFor(TypeScale.cardTitle, system).scale(10),
      closeTo(13, 1e-9),
    );
    // Unter der Grenze wächst alles mit, die übrigen Stile bis 200 %.
    expect(
      textScalerFor(
        TypeScale.boardNumber,
        const TextScaler.linear(1.1),
      ).scale(10),
      closeTo(11, 1e-9),
    );
    expect(textScalerFor(TypeScale.body, system).scale(10), closeTo(20, 1e-9));
    expect(textScalerFor(TypeScale.meta, system).scale(10), closeTo(20, 1e-9));
  });

  test('Segmentfarben (Übergang) und Farblosigkeit der übrigen Stile', () {
    expect(t.segment.color, CuraColors.light.text2);
    expect(t.segmentSelected.color, CuraColors.light.text1);
    expect(CuraTypography.dark.segment.color, CuraColors.dark.text2);
    expect(t.body.color, isNull);
  });

  test('ThemeExtension: copyWith und lerp', () {
    final CuraTypography changed = t.copyWith(
      body: const TextStyle(fontSize: 20),
    );
    expect(changed.body.fontSize, 20);
    expect(changed.title, t.title);
    expect(t.lerp(null, 0.5), same(t));
    expect(t.lerp(changed, 0).body.fontSize, 16);
    expect(t.lerp(changed, 1).body.fontSize, 20);
  });
}
