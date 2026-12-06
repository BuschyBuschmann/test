// Betriebsart der App (Plan 8.12, 8.2): Demo oder Backend. Der Demo-Modus
// hängt **am Schalter** `--dart-define=CURAONE_DEMO=true`, nie an einem
// `null`-Wert wie einem fehlenden Framework (Review F2-3b-R MINOR-2): ein
// gebundener Patient ohne geladenen Plan sieht den Lade- bzw. Fehlerzustand,
// nicht den Beispielpfad.
import '../backend/supabase_config.dart';

enum AppMode {
  /// Onboarding und Beispielpfad aus Ausschnitt 1, kein Backend (B-20).
  demo,

  /// Start mit Code, Konto, Plan vom Backend.
  backend,
}

/// Der Schalter aus `--dart-define=CURAONE_DEMO=true`.
const bool kDemoFlag = bool.fromEnvironment('CURAONE_DEMO');

/// Wählt die Betriebsart.
///
/// - [demoFlag] gesetzt: Demo (auch bei vorhandener Konfiguration; es wird
///   dann kein Backend gestartet).
/// - sonst mit [config]: Backend.
/// - sonst (weder Schalter noch Konfiguration): Demo, wie bisher
///   (`supabase_config.dart`: „Ohne Konfiguration bleibt die App im Demo-Modus
///   ohne Backend“). Das ist eine **Annahme** (offene Rückfrage an den
///   Orchestrator): Ein Auslieferungs-Build ohne Konfiguration startet so
///   still als Demo.
AppMode resolveAppMode({
  required bool demoFlag,
  required SupabaseConfig? config,
}) {
  if (demoFlag) return AppMode.demo;
  return config == null ? AppMode.demo : AppMode.backend;
}
