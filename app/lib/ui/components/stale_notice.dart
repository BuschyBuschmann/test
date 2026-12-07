// `StaleNotice` (Ergänzung 2, A8): der Hinweis „Nicht aktuell. Stand: heute,
// 09:12.“ mit „Dein Physio hat vielleicht etwas geändert.“ und der Aktion
// „Aktualisieren“, eine `NoticeCard stale` unter der Kopf-Karte. Eine
// wiederverwendbare Komponente für Pfad, Heute, Akte und Fragen: sie kennt
// weder Sitzung noch Plan, die Aufrufer reichen den Vorgang als [onRefresh].
//
// - Beim Aktualisieren zeigt der Knopf einen Ring und „Wird aktualisiert“
//   (Erratum E-3); der Zeitpunkt „jetzt“ kommt aus der übergebenen Uhr.
// - Gelingt es, verschwindet die Karte (der Aufrufer baut sie nicht mehr) und
//   die Ansage „Aktualisiert.“ folgt. Sie geht über die Ansicht, die vor dem
//   Vorgang gemerkt wird, weil die Karte dann schon aus dem Baum ist.
// - Scheitert es, bleibt die Karte stehen und der Fokus bleibt auf dem Knopf.
import 'dart:ui' show FlutterView;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/clock.dart';
import '../../logic/date_format.dart';
import 'cura_buttons.dart';
import 'notice_card.dart';
import 'probe_keys.dart';

class StaleNotice extends StatefulWidget {
  const StaleNotice({
    super.key,
    required this.savedAt,
    required this.clock,
    required this.onRefresh,
  });

  /// Zeitpunkt des Stands, den die App zeigt (Zwischenspeicher).
  final DateTime savedAt;

  /// Uhr für „heute“ und „gestern“.
  final Clock clock;

  /// Lädt neu; `true`, wenn der Stand jetzt aktuell ist.
  final Future<bool> Function() onRefresh;

  @override
  State<StaleNotice> createState() => _StaleNoticeState();
}

class _StaleNoticeState extends State<StaleNotice> {
  final FocusNode _focus = FocusNode(debugLabel: 'Aktualisieren');
  bool _busy = false;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_busy) return;
    // Merken, solange die Karte noch im Baum steht.
    final FlutterView view = View.of(context);
    final TextDirection direction = Directionality.of(context);
    setState(() => _busy = true);
    bool ok = false;
    try {
      ok = await widget.onRefresh();
    } on Object {
      ok = false;
    }
    if (ok) {
      SemanticsService.sendAnnouncement(
        view,
        S.refreshedAnnouncement,
        direction,
      );
    }
    if (!mounted) return;
    setState(() => _busy = false);
    // Der gesperrte Knopf verlor den Fokus: zurück auf den Knopf.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final String stamp = formatStamp(widget.savedAt, widget.clock());
    return NoticeCard(
      kind: NoticeKind.stale,
      title: S.staleTitle(stamp),
      message: S.staleBody,
      action: SecondaryButton(
        key: ProbeKeys.staleRefresh,
        label: S.refresh,
        onPressed: _refresh,
        busy: _busy,
        busyStatus: S.refreshing,
        focusNode: _focus,
      ),
    );
  }
}
