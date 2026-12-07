// `SyncNotice` (Ergänzung 2, A10): die Karte „Ein Eintrag konnte nicht
// gesendet werden“ unter dem Kopf von Heute. Eine `NoticeCard sync` ohne
// Details und ohne Werte, mit „Nochmal senden“ und einem X, das die Karte nur
// im Arbeitsspeicher ausblendet (der Aufrufer merkt sich das).
//
// - „Nochmal senden“ zeigt einen Ring und „Wird gesendet“; gelingt der
//   Versuch (nichts bleibt zurück), verschwindet die Karte (der Aufrufer baut
//   sie nicht mehr) und die Ansage „Gesendet.“ folgt. Sie geht über die
//   Ansicht, die vor dem Vorgang gemerkt wird, weil die Karte dann schon aus
//   dem Baum ist.
// - Scheitert es, bleibt die Karte stehen und der Fokus bleibt auf dem Knopf.
import 'dart:ui' show FlutterView;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import 'cura_buttons.dart';
import 'notice_card.dart';
import 'probe_keys.dart';

class SyncNotice extends StatefulWidget {
  const SyncNotice({
    super.key,
    required this.count,
    required this.onRetry,
    required this.onDismiss,
  });

  /// Zurückgestellte plus gehaltene Einträge (≥ 1).
  final int count;

  /// Sendet erneut; `true`, wenn nichts mehr zurückbleibt.
  final Future<bool> Function() onRetry;

  /// X: blendet die Karte lokal aus.
  final VoidCallback onDismiss;

  @override
  State<SyncNotice> createState() => _SyncNoticeState();
}

class _SyncNoticeState extends State<SyncNotice> {
  final FocusNode _focus = FocusNode(debugLabel: 'Nochmal senden');
  bool _busy = false;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Future<void> _retry() async {
    if (_busy) return;
    final FlutterView view = View.of(context);
    final TextDirection direction = Directionality.of(context);
    setState(() => _busy = true);
    bool ok = false;
    try {
      ok = await widget.onRetry();
    } on Object {
      ok = false;
    }
    if (ok) {
      SemanticsService.sendAnnouncement(
        view,
        S.syncSentAnnouncement,
        direction,
      );
    }
    if (!mounted) return;
    setState(() => _busy = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    return NoticeCard(
      kind: NoticeKind.sync,
      title: S.syncNoticeTitle(widget.count),
      message: S.syncNoticeBody(widget.count),
      onDismiss: widget.onDismiss,
      dismissLabel: S.syncDismiss,
      action: SecondaryButton(
        key: ProbeKeys.syncRetry,
        label: S.syncRetry,
        onPressed: _retry,
        busy: _busy,
        busyStatus: S.statusSending,
        focusNode: _focus,
      ),
    );
  }
}
