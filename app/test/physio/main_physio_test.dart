// Einstieg `main_physio.dart` (Plan F2-7, A8): ohne Konfiguration „Zugang
// nicht eingerichtet“, kein Demo-Modus; Thema System/Hell/Dunkel gespeichert
// unter einem eigenen Schlüssel.
import 'package:curaone/backend/supabase_config.dart';
import 'package:curaone/data/key_value_store.dart';
import 'package:curaone/dev/physio_fake_backend.dart';
import 'package:curaone/l10n/strings_physio_de.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:curaone/main_physio.dart';
import 'package:curaone/physio/state/physio_session.dart';
import 'package:curaone/physio/state/physio_theme_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'physio_test_support.dart';

void main() {
  testWidgets('ohne Konfiguration: Hinweis, kein Backend', (
    WidgetTester tester,
  ) async {
    final PhysioSession s = await buildPhysioSession(
      null,
      create: (SupabaseConfig? c) async => null,
      clock: fixedClock,
    );
    expect(s.status, PhysioSessionStatus.notConfigured);
    await tester.pumpWidget(
      PhysioEntryApp(session: s, theme: PhysioThemeController()),
    );
    expect(find.text(SP.notConfiguredTitle), findsOneWidget);
    expect(find.text(SP.notConfiguredBody), findsOneWidget);
    final MaterialApp app = tester.widget(find.byType(MaterialApp));
    expect(app.title, SP.appTitle);
  });

  testWidgets('mit Backend: Sitzung wird geprüft, Inhalt aus home', (
    WidgetTester tester,
  ) async {
    final PhysioFakeBackend fake = standardFake()..signInAs('anon-1');
    final PhysioSession s = await buildPhysioSession(
      SupabaseConfig.tryCreate(url: 'https://example.invalid', anonKey: 'x'),
      create: (SupabaseConfig? c) async => fake,
      clock: fixedClock,
    );
    await tester.pumpWidget(
      PhysioEntryApp(
        session: s,
        theme: PhysioThemeController(),
        home: (BuildContext context) => const Text('Inhalt'),
      ),
    );
    for (int i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 1));
    }
    expect(s.status, PhysioSessionStatus.signedOut);
    expect(fake.currentUserId, 'anon-1', reason: 'Patientensitzung bleibt');
    expect(find.text('Inhalt'), findsOneWidget);
    expect(find.text(SP.notConfiguredTitle), findsNothing);
  });

  testWidgets('Thema folgt der Wahl', (WidgetTester tester) async {
    final PhysioThemeController theme = PhysioThemeController();
    await tester.pumpWidget(
      PhysioEntryApp(
        session: PhysioSession.notConfigured(clock: fixedClock),
        theme: theme,
      ),
    );
    Brightness brightness() =>
        Theme.of(tester.element(find.text(SP.notConfiguredTitle))).brightness;
    expect(brightness(), Brightness.light);
    await theme.set(ThemeChoice.dark);
    await tester.pump();
    expect(brightness(), Brightness.dark);
  });

  test('Themenwahl: eigener Schlüssel, unbrauchbar = System', () async {
    final MemoryKeyValueStore store = MemoryKeyValueStore();
    final PhysioThemeController t = PhysioThemeController(store: store);
    await t.load();
    expect(t.choice, ThemeChoice.system);
    await t.set(ThemeChoice.dark);
    expect(store.values, <String, String>{kPhysioThemeKey: 'dark'});
    expect(kPhysioThemeKey.startsWith('curaone.'), isFalse);
    final PhysioThemeController again = PhysioThemeController(store: store);
    await again.load();
    expect(again.choice, ThemeChoice.dark);
    store.values[kPhysioThemeKey] = 'lila';
    final PhysioThemeController broken = PhysioThemeController(store: store);
    await broken.load();
    expect(broken.choice, ThemeChoice.system);
  });
}
