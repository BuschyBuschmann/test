// Gemeinsamer Vorgang „Plan aktualisieren“ (A5, A8) für Pfad und Heute: lädt
// das Framework der Sitzung neu; `true`, wenn der Stand danach aktuell ist.
// Ein Fehler wird nur protokolliert (der Zwischenspeicher gilt weiter).
import 'package:flutter/foundation.dart';

import '../../state/backend_session.dart';

Future<bool> refreshPlan(BackendSession session) async {
  try {
    await session.refreshFramework();
  } on Object catch (e) {
    debugPrint('Plan nicht aktualisiert: $e');
    return false;
  }
  return !session.frameworkStale;
}
