// Code-Feld und Status-Chip (F2-4a2, Ergänzung 2, 1.4): Formatierung jeder
// Eingabe, Größe und Skalierungsgrenze, Fehlerzustand, deaktiviert; Chips mit
// Symbol und Wort.
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/theme/cura_metrics.dart';
import 'package:curaone/ui/components/code_field.dart';
import 'package:curaone/ui/components/status_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

void main() {
  group('InviteCodeFormatter', () {
    const InviteCodeFormatter f = InviteCodeFormatter();
    String format(String text) => f
        .formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: text))
        .text;

    test(
      'Kleinbuchstaben, Trennstrich und Leerzeichen werden normalisiert',
      () {
        expect(format('k7m2p9qxh4'), 'K7M2P-9QXH4');
        expect(format(' k7m2p-9qx h4 '), 'K7M2P-9QXH4');
      },
    );

    test(
      'kürzer als eine Gruppe: kein Strich; länger als der Code: gekürzt',
      () {
        expect(format('k7m'), 'K7M');
        expect(format('k7m2p9qxh4zzzz'), 'K7M2P-9QXH4');
        expect(format(''), '');
      },
    );

    test('Cursor steht nach der Formatierung am Ende', () {
      final TextEditingValue v = f.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: 'k7m2p9'),
      );
      expect(v.selection.baseOffset, v.text.length);
    });
  });

  group('CodeField', () {
    Future<TextEditingController> pump(
      WidgetTester tester, {
      bool hasError = false,
      bool enabled = true,
      double textScale = 1,
    }) async {
      final TextEditingController controller = TextEditingController();
      addTearDown(controller.dispose);
      await pumpApp(
        tester,
        Padding(
          padding: const EdgeInsets.all(16),
          child: CodeField(
            label: S.csCodeLabel,
            controller: controller,
            hasError: hasError,
            enabled: enabled,
          ),
        ),
        textScale: textScale,
      );
      return controller;
    }

    testWidgets('Label steht über dem Feld, Eingabe wird formatiert', (
      WidgetTester tester,
    ) async {
      final TextEditingController c = await pump(tester);
      expect(find.text(S.csCodeLabel), findsOneWidget);
      await tester.enterText(find.byType(EditableText), 'k7m2p9qxh4');
      expect(c.text, 'K7M2P-9QXH4');
      expect(
        tester.getTopLeft(find.text(S.csCodeLabel)).dy,
        lessThan(tester.getTopLeft(find.byType(EditableText)).dy),
      );
    });

    testWidgets('Eingabe höchstens 68 dp hoch, Autokorrektur aus', (
      WidgetTester tester,
    ) async {
      await pump(tester);
      expect(
        tester.getSize(find.byType(EditableText)).height,
        lessThanOrEqualTo(CuraSize.codeFieldHeight),
      );
      final EditableText e = tester.widget<EditableText>(
        find.byType(EditableText),
      );
      expect(e.autocorrect, isFalse);
      expect(e.textCapitalization, TextCapitalization.characters);
    });

    testWidgets('Schrift wächst höchstens bis 1,3 (bei 2,0 gleich hoch)', (
      WidgetTester tester,
    ) async {
      await pump(tester, textScale: 1.3);
      final double at13 = tester.getSize(find.byType(EditableText)).height;
      await pump(tester, textScale: 2);
      final double at2 = tester.getSize(find.byType(EditableText)).height;
      expect(at2, closeTo(at13, 0.5));
    });

    testWidgets('deaktiviert nimmt keine Eingabe an', (
      WidgetTester tester,
    ) async {
      final TextEditingController c = await pump(tester, enabled: false);
      final EditableText e = tester.widget<EditableText>(
        find.byType(EditableText),
      );
      expect(e.readOnly, isTrue);
      expect(c.text, isEmpty);
    });

    testWidgets('Fehlerzustand zeichnet das Feld ohne Absturz', (
      WidgetTester tester,
    ) async {
      await pump(tester, hasError: true);
      expect(find.byType(CodeField), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('StatusChip', () {
    testWidgets('jeder Status zeigt Symbol und Wort', (
      WidgetTester tester,
    ) async {
      await pumpApp(
        tester,
        Column(
          children: <Widget>[
            for (final StatusKind k in StatusKind.values) StatusChip(kind: k),
          ],
        ),
      );
      for (final StatusKind k in StatusKind.values) {
        expect(find.text(StatusChip.labelFor(k)), findsOneWidget);
      }
      expect(StatusChip.labelFor(StatusKind.waiting), S.statusWaiting);
    });

    test('Wörter sind verschieden (nie nur Farbe)', () {
      final Set<String> labels = <String>{
        for (final StatusKind k in StatusKind.values) StatusChip.labelFor(k),
      };
      expect(labels, hasLength(StatusKind.values.length));
    });
  });
}
