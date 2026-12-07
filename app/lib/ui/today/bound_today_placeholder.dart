// Heute im Backend-Modus bis F2-4b2 (F2-4b1-6): ein schmaler Platzhalter ohne
// Demo-Programm und ohne Beispieldaten. Er nennt, dass der Plan geladen ist,
// und zeigt den Hinweis „Nicht aktuell“ (Zwischenspeicher) und die Notiz der
// Warteschlange (Plan 8.11), die vorher der Platzhalter des Starts trug.
// Das Programm aus dem Plan (Übungen, Training eintragen, Streak) folgt mit
// F2-4b2.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../state/backend_session.dart';
import '../../state/session_scope.dart';
import '../components/notice_card.dart';
import '../components/page_header.dart';
import '../components/tab_page.dart';

class BoundTodayPlaceholder extends StatelessWidget {
  const BoundTodayPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final BackendSession? session = SessionScope.maybeOf(context);
    final int blocked = session?.blockedCount ?? 0;
    return TabPage(
      header: const PageHeader(title: S.navToday),
      children: <Widget>[
        const NoticeCard(
          kind: NoticeKind.info,
          message: S.planLoadedPlaceholder,
        ),
        if (session?.frameworkStale ?? false)
          const NoticeCard(kind: NoticeKind.stale, message: S.planStale),
        if (blocked > 0)
          NoticeCard(kind: NoticeKind.sync, message: S.outboxBlocked(blocked)),
      ],
    );
  }
}
