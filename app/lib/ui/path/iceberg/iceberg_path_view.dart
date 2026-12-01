// Einbindungsstelle der Ansicht „Eisberg“ (Pfad B, Brief 7.6). **Platzhalter
// bis V3-6**: Er zeigt den Spielplan. V3-6 ersetzt nur diese Datei; die
// Signatur ist die stabile Schnittstelle zum `PathScreen`:
//
// - [model] die Sicht aus `lib/logic/path_view_model.dart` (Phasen, Reiter,
//   Startreiter, heutige und nächste Einheit, Wochenziel, Ziel-Reiter). Die
//   Ansicht liest nur daraus.
// - [header] Kopfdaten (Titel, Phasenzeile, Streak, Freeze, Beispiel-Tag).
// - [host] Rückrufe: `onOpenToday`, `onMannyTap`, `onHint(id, globalRect)`,
//   `onUserScroll`, dazu `mannyPose`, `mannyKey` (der Schlüssel hängt an
//   Manny, genau einmal; die Blase wird daran platziert) und `extraBottom`
//   (zusätzlicher Platz unter dem Inhalt, solange ein Hinweis steht).
//
// Wiederverwendbar aus `lib/ui/path/schedule/`: `WeekTable` (mit `phases` für
// eine Phase und `showHeader`), `FinaleCard` (`state`, `week`, `onPressed`)
// und `OutlookRow` (`onPressed`); `PathHost.onHint` nimmt Einheit-IDs
// (`w5-d2`, `w5-goal`, `p1-end`, `boss`) und `kPathOutlookHintId`.
// Der Screen setzt den Hintergrund `page`; eine Welt gibt es nicht. Die
// Ansicht füllt die ganze Fläche über der Leiste und liefert die Marker
// `ProbeKeys.header` (fester Kopf) bzw. `scrollHeader` und `ProbeKeys.scroll`.
import 'package:flutter/widgets.dart';

import '../../../logic/path_view_model.dart';
import '../path_host.dart';
import '../schedule/schedule_view.dart';

class IcebergPathView extends StatelessWidget {
  const IcebergPathView({
    super.key,
    required this.model,
    required this.header,
    required this.host,
  });

  final PathViewModel model;
  final PathHeaderData header;
  final PathHost host;

  @override
  Widget build(BuildContext context) {
    // Platzhalter bis V3-6.
    return ScheduleView(model: model, header: header, host: host);
  }
}
