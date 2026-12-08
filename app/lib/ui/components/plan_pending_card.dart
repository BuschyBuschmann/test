// `PlanPendingCard` (Ergänzung 2, A5): der Leerzustand „Dein Physio stellt
// deinen Plan noch zusammen“. Eine Karte mit Manny `normal` 120 dp, dem Titel
// (`heading`), dem Text und dem Knopf „Aktualisieren“ (lädt neu, mit Ansage
// „Plan wird geladen“ bzw. „Noch kein Plan“). Pfad und später Heute zeigen
// dieselbe Karte; sie kennt keine Sitzung, der Aufrufer reicht [onRefresh].
import 'dart:ui' show FlutterView;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'cura_buttons.dart';
import 'cura_card.dart';
import 'manny.dart';
import 'probe_keys.dart';

class PlanPendingCard extends StatefulWidget {
  const PlanPendingCard({super.key, required this.onRefresh, this.body});

  /// Lädt den Plan neu; `true`, wenn der Server geantwortet hat.
  final Future<bool> Function() onRefresh;

  /// Text unter dem Titel; ohne Angabe der Text für den Pfad.
  final String? body;

  @override
  State<PlanPendingCard> createState() => _PlanPendingCardState();
}

class _PlanPendingCardState extends State<PlanPendingCard> {
  final FocusNode _focus = FocusNode(debugLabel: 'Plan aktualisieren');
  bool _busy = false;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _announce(FlutterView view, TextDirection direction, String text) =>
      SemanticsService.sendAnnouncement(view, text, direction);

  Future<void> _refresh() async {
    if (_busy) return;
    final FlutterView view = View.of(context);
    final TextDirection direction = Directionality.of(context);
    setState(() => _busy = true);
    _announce(view, direction, S.planLoadingAnnouncement);
    bool ok = false;
    try {
      ok = await widget.onRefresh();
    } on Object {
      ok = false;
    }
    // Ist der Plan inzwischen da, ersetzt der Pfad die Karte: keine Ansage.
    if (!mounted) return;
    _announce(view, direction, ok ? S.planNoneAnnouncement : S.planLoadError);
    setState(() => _busy = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return CuraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Center(
            child: MannyIllustration(
              height: CuraSize.mannyEmptyState,
              excludeSemantics: true,
            ),
          ),
          const SizedBox(height: CuraSpace.s3),
          Semantics(
            container: true,
            header: true,
            child: Text(
              S.planPendingTitle,
              style: t.heading.copyWith(color: c.text1),
            ),
          ),
          const SizedBox(height: CuraSpace.s2),
          Text(
            widget.body ?? S.planPendingBody,
            style: t.body.copyWith(color: c.text2),
          ),
          const SizedBox(height: CuraSpace.s4),
          PrimaryButton(
            key: ProbeKeys.planRefresh,
            label: S.refresh,
            onPressed: _refresh,
            busy: _busy,
            busyStatus: S.refreshing,
            focusNode: _focus,
          ),
        ],
      ),
    );
  }
}
