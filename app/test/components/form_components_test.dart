// CuraTextField (Eingabefeld des Dialogs „Eigene Übung“): Aufbau, Fokus,
// Kontrast, Semantik. Die Eingabeschrift (halbfett) ist eine offene
// Gestaltungsfrage der Design-Abnahme und bleibt unverändert.
import 'package:curaone/theme/contrast.dart';
import 'package:curaone/theme/cura_colors.dart';
import 'package:curaone/theme/cura_component_metrics.dart';
import 'package:curaone/ui/components/cura_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/component_support.dart';
import '../support/pump_app.dart';

Widget _pad(Widget child) => Padding(
  padding: const EdgeInsets.all(16),
  child: Align(alignment: Alignment.topCenter, child: child),
);

/// Dekoration der Box [f] selbst (ein `DecoratedBox` mit Rand).
BoxDecoration _borderBox(WidgetTester tester, Finder f) =>
    tester.widget<DecoratedBox>(f).decoration as BoxDecoration;

void main() {
  group('CuraTextField (Brief 5.9)', () {
    testWidgets('L1K: Farbe des Feldwerts ist text-1 und hält ≥ 4,5:1 auf der '
        'Karte, normal und Hoher Kontrast', (WidgetTester tester) async {
      for (final bool hc in <bool>[false, true]) {
        await pumpApp(
          tester,
          _pad(
            CuraTextField(
              label: 'Anzahl',
              controller: TextEditingController(text: '3 × 10'),
            ),
          ),
          highContrast: hc,
        );
        final CuraColors c = colorsAt(tester, find.byType(CuraTextField));
        final EditableText e = tester.widget(find.byType(EditableText));
        expect(e.style.color, c.text1, reason: 'hc=$hc');
        expect(
          contrastRatio(e.style.color!, c.card),
          greaterThanOrEqualTo(4.5),
          reason: 'hc=$hc',
        );
      }
    });

    test('L1K: text-1 auf der Feldfläche ≥ 4,5:1 in allen vier Varianten', () {
      for (final CuraColors c in <CuraColors>[
        CuraColors.light,
        CuraColors.dark,
        CuraColors.lightHighContrast,
        CuraColors.darkHighContrast,
      ]) {
        expect(contrastRatio(c.text1, c.card), greaterThanOrEqualTo(4.5));
      }
    });

    testWidgets('Label oberhalb, 56 dp, Rand control, Fokus text1 3 dp, '
        'Eingabe body (Regular 400, E-V3-6)', (WidgetTester tester) async {
      final TextEditingController ctrl = TextEditingController();
      addTearDown(ctrl.dispose);
      await pumpApp(
        tester,
        _pad(CuraTextField(label: 'Dein Name', controller: ctrl)),
      );
      final Finder f = find.byType(CuraTextField);
      final CuraColors c = colorsAt(tester, f);
      expect(find.text('Dein Name'), findsOneWidget);
      expect(
        tester.getRect(find.text('Dein Name')).bottom,
        lessThan(tester.getRect(find.byType(TextField)).top),
      );
      final Finder box = find.descendant(
        of: f,
        matching: find.byType(DecoratedBox),
      );
      final Finder field = box.at(0);
      expect(tester.getSize(field).height, 56);
      expect(
        _borderBox(tester, field).border,
        Border.all(color: c.control, width: CuraDim.choiceBorder),
      );
      // Tastatur öffnet sich erst beim Antippen.
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(tester.testTextInput.isVisible, isTrue);
      expect(
        _borderBox(tester, box).border,
        Border.all(color: c.text1, width: CuraDim.choiceBorderSelected),
      );
      await tester.enterText(find.byType(TextField), 'Jakob');
      expect(ctrl.text, 'Jakob');
      final TextField tf = tester.widget(find.byType(TextField));
      expect(tf.style!.fontSize, 16);
      expect(tf.style!.color, c.text1);
      expect(tf.style!.fontWeight, FontWeight.w400);
      // 16 dp Innenabstand oben und unten (A).
      expect(
        tf.decoration!.contentPadding,
        const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      );
    });

    testWidgets('Hinweistext text-2, Hoher Kontrast opak mit Rand -hc', (
      WidgetTester tester,
    ) async {
      await pumpApp(
        tester,
        _pad(
          const CuraTextField(label: 'Was ist passiert?', hintText: 'Optional'),
        ),
        highContrast: true,
      );
      final CuraColors c = colorsAt(tester, find.byType(CuraTextField));
      expect(find.text('Optional'), findsOneWidget);
      expect(tester.widget<Text>(find.text('Optional')).style!.color, c.text2);
      expect(
        _borderBox(tester, find.byType(DecoratedBox).first).border,
        Border.all(color: c.control, width: CuraDim.choiceBorder),
      );
    });

    testWidgets('Semantik: Textfeld mit Label', (WidgetTester tester) async {
      final SemanticsHandle h = tester.ensureSemantics();
      await pumpApp(tester, _pad(const CuraTextField(label: 'Dein Name')));
      final SemanticsNode n = tester.getSemantics(find.byType(TextField));
      expect(n, isSemantics(label: 'Dein Name', isTextField: true));
      // Das sichtbare Label wird nicht zusätzlich als eigener Knoten gelesen.
      expect(n.label, 'Dein Name');
      expect(
        find.ancestor(
          of: find.text('Dein Name'),
          matching: find.byType(ExcludeSemantics),
        ),
        findsWidgets,
      );
      h.dispose();
    });

    testWidgets('eigener FocusNode wird verwendet; 200 % und 320 dp '
        'ohne Überlauf', (WidgetTester tester) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await pumpApp(
        tester,
        _pad(CuraTextField(label: 'Dein Name', focusNode: node)),
        size: Viewports.small,
        textScale: 2,
      );
      node.requestFocus();
      await tester.pump();
      expect(node.hasFocus, isTrue);
      expect(tester.takeException(), isNull);
    });
  });
}
