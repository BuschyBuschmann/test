// Quellen für Pfad und Heute im Backend-Modus (Quellen-Nähte `PathSource` und
// `TodaySource`, Plan 2.4.1, 8.2): sie sind bereit, sobald das Framework des
// gebundenen Patienten geladen ist (frisch oder aus dem Zwischenspeicher),
// zeigen sonst den Ladezustand und bei einem Fehler den Fehlerzustand mit
// „Nochmal versuchen“. Ein fehlendes Framework bedeutet hier nie den
// Beispielpfad (Review F2-3b-R MINOR-2).
import 'dart:async';

import '../ui/path/path_source.dart';
import '../ui/today/today_source.dart';
import 'backend_session.dart';

class SessionPathSource implements PathSource {
  const SessionPathSource(this.session);

  final BackendSession session;

  /// Nach einem Fehler beginnt jedes `prepare()` ein neues Laden („Nochmal
  /// versuchen“ ruft es erneut).
  @override
  Future<void>? prepare() =>
      session.isFrameworkReady ? null : session.retryFramework();
}

class SessionTodaySource implements TodaySource {
  const SessionTodaySource(this.session);

  final BackendSession session;

  /// Beim Öffnen von „Heute“ wird zusätzlich still neu geladen (Plan 8.2); der
  /// vorhandene Stand bleibt bis dahin sichtbar.
  @override
  Future<void>? prepare() {
    if (session.isFrameworkReady) {
      unawaited(session.refreshFramework());
      return null;
    }
    return session.retryFramework();
  }
}
