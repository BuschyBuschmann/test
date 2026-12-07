// Leerzustand des Pfads „Dein Physio stellt deinen Plan noch zusammen“
// (Ergänzung 2, A5): Kopf mit Titel „Pfad“ und der Verletzung als Untertitel
// (falls die Akte sie nennt), darunter optional der Hinweis „Nicht aktuell“
// (A8) und die Karte mit „Aktualisieren“. Gilt für gebundene Patienten, deren
// Plan keine Phasen hat; nie der Beispielpfad.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_metrics.dart';
import '../components/bottom_nav.dart';
import '../components/page_header.dart';
import '../components/plan_pending_card.dart';
import '../components/probe_keys.dart';

class PathEmptyView extends StatelessWidget {
  const PathEmptyView({
    super.key,
    required this.injuryLabel,
    required this.onRefresh,
    this.notice,
  });

  /// Verletzung aus der Akte; `null`, wenn keine vorliegt.
  final String? injuryLabel;

  /// Lädt den Plan neu (Karte, A5).
  final Future<bool> Function() onRefresh;

  /// Hinweis „Nicht aktuell“ (A8) unter dem Kopf, falls der Stand aus dem
  /// Zwischenspeicher stammt.
  final Widget? notice;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        key: ProbeKeys.scroll,
        padding: EdgeInsets.fromLTRB(
          CuraSpace.pageMargin,
          CuraSpace.pageMargin,
          CuraSpace.pageMargin,
          BottomNav.occupiedHeight(context) + CuraSpace.pageMargin,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            KeyedSubtree(
              key: ProbeKeys.header,
              child: PageHeader(title: S.navPath, subtitle: injuryLabel),
            ),
            if (notice != null) ...<Widget>[
              const SizedBox(height: CuraSpace.s4),
              notice!,
            ],
            const SizedBox(height: CuraSpace.s4),
            PlanPendingCard(onRefresh: onRefresh),
          ],
        ),
      ),
    );
  }
}
