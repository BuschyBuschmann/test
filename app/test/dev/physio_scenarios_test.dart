// Physio-Szenarien (F2-7e): Registry, Einstieg und `tool/screens/scenarios.json`
// bleiben gleich; die Szenarien laufen im Test ohne Skriptfehler bis zum Ende.
import 'dart:convert';
import 'dart:io';

import 'package:curaone/dev/physio_preview.dart';
import 'package:curaone/dev/scenarios.dart';
import 'package:curaone/dev/scenarios_physio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/physio_scenario_pump.dart';

void main() {
  final Map<String, dynamic> section =
      (jsonDecode(File('tool/screens/scenarios.json').readAsStringSync())
              as Map<String, dynamic>)['physio']
          as Map<String, dynamic>;
  Set<String> ids(Object? list) => <String>{
    for (final dynamic e in list! as List<dynamic>) e as String,
  };
  final Set<String> registry = kPhysioScenarios
      .map((PhysioScenario s) => s.id)
      .toSet();

  group('Registry der Physio-Szenarien', () {
    test('Kennungen sind eindeutig und beginnen mit ph-', () {
      expect(registry.length, kPhysioScenarios.length);
      expect(registry.every((String id) => id.startsWith('ph-')), isTrue);
    });

    test('keine Kennung der Patienten-Registry', () {
      final Set<String> patient = kScenarios.map((Scenario s) => s.id).toSet();
      expect(registry.intersection(patient), isEmpty);
    });

    test('physioScenarioById findet jedes Szenario, sonst null', () {
      for (final PhysioScenario s in kPhysioScenarios) {
        expect(physioScenarioById(s.id), same(s));
      }
      expect(physioScenarioById('ph-gibt-es-nicht'), isNull);
    });
  });

  group('tool/screens/scenarios.json, Abschnitt physio', () {
    test('Liste der Szenarien gleich der Registry', () {
      expect(ids(section['scenarios']), registry);
    });

    test('phoneOnly und desktopOnly gleich den Größen der Registry', () {
      expect(ids(section['phoneOnly']), <String>{
        for (final PhysioScenario s in kPhysioScenarios)
          if (s.sizes == PhysioSizes.phoneOnly) s.id,
      });
      expect(ids(section['desktopOnly']), <String>{
        for (final PhysioScenario s in kPhysioScenarios)
          if (s.sizes == PhysioSizes.desktopOnly) s.id,
      });
    });

    test('Kernzustände sind Szenarien der Registry', () {
      expect(registry.containsAll(ids(section['core'])), isTrue);
    });

    test('Einstieg liegt vor', () {
      expect(File(section['entry'] as String).existsSync(), isTrue);
    });
  });

  group('Skripte laufen', () {
    for (final PhysioScenario s in kPhysioScenarios) {
      testWidgets(s.id, (WidgetTester tester) async {
        final PhysioPreviewStatus st = await pumpPhysioScenario(
          tester,
          s,
          size: s.sizes == PhysioSizes.desktopOnly
              ? PhysioViewports.desktop
              : PhysioViewports.phone,
        );
        expect(st.error, isNull);
        expect(st.done, isTrue);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  });

  group('Overlays über der Shell sind bedienbar', () {
    testWidgets(
      'Dialog „Änderungen verwerfen?“ bei Plan-Navigation: Verwerfen trifft (Rechner, 200 %)',
      (WidgetTester tester) async {
        final PhysioPreviewStatus st = await pumpPhysioScenario(
          tester,
          physioScenario('ph-plan-nav-dialog'),
          size: PhysioViewports.desktop,
          scale: 2,
        );
        expect(st.error, isNull);
        expect(find.text('Verwerfen'), findsOneWidget);
        await tester.tap(find.text('Verwerfen'));
        await tester.pumpAndSettle();
        expect(find.text('Verwerfen'), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets('Sitzung abgelaufen: Passwort anzeigen trifft (Handy, 200 %)', (
      WidgetTester tester,
    ) async {
      final PhysioPreviewStatus st = await pumpPhysioScenario(
        tester,
        physioScenario('ph-login-expired'),
        scale: 2,
      );
      expect(st.error, isNull);
      await tester.tap(find.bySemanticsLabel('Passwort anzeigen'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Passwort verbergen'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
