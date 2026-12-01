// Fehleransicht im Pfad-Layout (Design-Brief v3 8): `NoticeCard error` „… konnte
// nicht geladen werden“ mit dem `SecondaryButton` „Nochmal versuchen“. Der Pfad
// (Erratum E-4: eigener Text `S.pathLoadError`) und Heute (`S.todayLoadError`)
// verwenden sie; sie ist keine Sackgasse, der Knopf lädt neu.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_metrics.dart';
import '../components/cura_buttons.dart';
import '../components/notice_card.dart';
import '../components/probe_keys.dart';

class PathErrorView extends StatelessWidget {
  const PathErrorView({
    super.key,
    required this.onRetry,
    required this.message,
  });

  final VoidCallback onRetry;

  /// Text je Ort: `S.pathLoadError` im Pfad, `S.todayLoadError` auf Heute.
  final String message;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        key: ProbeKeys.scroll,
        padding: const EdgeInsets.all(CuraSpace.pageMargin),
        child: NoticeCard(
          kind: NoticeKind.error,
          message: message,
          action: SecondaryButton(
            key: ProbeKeys.primary,
            label: S.retry,
            onPressed: onRetry,
          ),
        ),
      ),
    );
  }
}
