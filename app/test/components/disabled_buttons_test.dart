// Deaktivierte Knöpfe im Hohen Kontrast: gestrichelter Rand, damit sie sich
// vom aktiven Knopf unterscheiden (F2-5b2-K3, Befund K2).

import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:curaone/ui/path/schedule/dashed_border.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

void main() {
  for (final bool hc in <bool>[false, true]) {
    testWidgets('Primär/Sekundär deaktiviert, Hoher Kontrast: $hc', (
      WidgetTester tester,
    ) async {
      await pumpApp(
        tester,
        const Column(
          children: <Widget>[
            PrimaryButton(label: 'Aus', onPressed: null),
            SecondaryButton(label: 'Zweit', onPressed: null),
          ],
        ),
        highContrast: hc,
      );
      expect(find.byType(DashedBorder), hc ? findsNWidgets(2) : findsNothing);
    });
  }

  testWidgets('Aktiv: nie gestrichelt', (WidgetTester tester) async {
    await pumpApp(
      tester,
      Column(
        children: <Widget>[
          PrimaryButton(label: 'An', onPressed: () {}),
          SecondaryButton(label: 'Zweit', onPressed: () {}),
        ],
      ),
      highContrast: true,
    );
    expect(find.byType(DashedBorder), findsNothing);
  });
}
