// Betriebsart (Plan 8.12): der Demo-Modus hängt am Schalter, nicht an einem
// `null`-Wert.
import 'package:curaone/backend/supabase_config.dart';
import 'package:curaone/state/app_mode.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final SupabaseConfig config = SupabaseConfig.tryCreate(
    url: 'https://example.invalid',
    anonKey: 'platzhalter',
  )!;

  test('Schalter gesetzt: Demo, auch mit Konfiguration', () {
    expect(resolveAppMode(demoFlag: true, config: config), AppMode.demo);
    expect(resolveAppMode(demoFlag: true, config: null), AppMode.demo);
  });

  test('Konfiguration ohne Schalter: Backend', () {
    expect(resolveAppMode(demoFlag: false, config: config), AppMode.backend);
  });

  test('weder Schalter noch Konfiguration: Demo wie bisher (Annahme)', () {
    expect(resolveAppMode(demoFlag: false, config: null), AppMode.demo);
  });

  test('der Schalter ist ohne --dart-define aus', () {
    expect(kDemoFlag, isFalse);
  });
}
