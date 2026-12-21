// Datenbezug von „Heute“ (F2-4b2 B2-3; Plan 2.4, 8.3, 8.4, B-23, B-37): die
// eine Stelle, an der die Oberfläche ihre [TodayData] herholt (Gegenstück zu
// `resolvePathData`).
//
// - **Demo-Modus** (keine Sitzung im `SessionScope`): unverändert
//   `TodayData.from` (Beispielpfad und Beispielprogramm).
// - **Backend-Modus** (Sitzung vorhanden): `TodayData.fromPlan` aus dem
//   Framework der Sitzung, nie Demo-Daten. Zusätzlich Zwischenspeicher-Stand
//   (A8) und Zahl nicht gesendeter Einträge (A10, `deferredCount +
//   blockedCount`) und der Schmerz des heutigen Tages-Check-ups für die
//   Kürzung (F2-6, `BackendSession.todayPain`).
import 'package:flutter/widgets.dart';

import '../../state/app_controller.dart';
import '../../state/app_scope.dart';
import '../../state/backend_session.dart';
import '../../state/session_scope.dart';
import 'today_data.dart';

/// Liest die Heute-Daten für [context] (hängt von `AppScope` und
/// `SessionScope` ab; der Aufrufer baut bei jeder Änderung neu).
TodayData resolveTodayData(BuildContext context) {
  final AppController controller = AppScope.of(context);
  final BackendSession? session = SessionScope.maybeOf(context);
  if (session == null) {
    return TodayData.from(controller.state, controller.today);
  }
  return TodayData.fromPlan(
    state: controller.state,
    today: controller.today,
    framework: session.framework,
    derived: session.derivedPath(),
    stale: session.frameworkStale,
    staleSince: session.frameworkLoadedAt,
    unsentCount:
        session.deferredCount + session.blockedCount + session.lostDailyCount,
    pain: session.todayPain,
  );
}
