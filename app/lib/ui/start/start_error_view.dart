// Fehleransicht des Starts (Design-Brief v3 8): `NoticeCard error` „Deine
// Daten konnten nicht geladen werden“ mit dem `SecondaryButton` „Nochmal
// versuchen“. Die Daten bleiben erhalten (A-6); der Zustand ist keine
// Sackgasse, der Knopf lädt neu.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_metrics.dart';
import '../components/cura_buttons.dart';
import '../components/notice_card.dart';
import '../components/probe_keys.dart';

class StartErrorView extends StatelessWidget {
  const StartErrorView({super.key, required this.onRetry, this.message});

  final VoidCallback onRetry;

  /// Meldung; Standard [S.startLoadError].
  final String? message;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(CuraSpace.pageMargin),
        child: NoticeCard(
          kind: NoticeKind.error,
          message: message ?? S.startLoadError,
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
