// Start des Physio-Backends (Plan F2-7, `main_physio.dart`): ohne
// Konfiguration gibt es kein Backend und keinen Demo-Modus (A8); der Einstieg
// zeigt dann „Zugang nicht eingerichtet“.
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_refresh_guard.dart';
import 'physio_backend.dart';
import 'supabase_config.dart';
import 'supabase_physio_backend.dart';

/// Initialisiert Supabase und liefert das Physio-Backend; `null` ohne
/// [config]. Aufruf aus `main_physio.dart` vor `runApp`.
Future<PhysioBackend?> createPhysioBackend(SupabaseConfig? config) async {
  if (config == null) return null;
  await Supabase.initialize(
    url: config.url,
    publishableKey: config.anonKey,
    // Eine Ratenbegrenzung beim Erneuern meldet den Physio nicht ab (F2-10g).
    httpClient: AuthRefreshGuard(finalCodes: kPhysioSessionEndCodes),
  );
  return SupabasePhysioBackend(Supabase.instance.client);
}
