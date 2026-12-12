// `RecordHistoryRow` (Plan 9 „Akte“, B3-A9, R4; Design-Brief v3 7.12): ein
// Eintrag der Krankengeschichte. Titel, Art als Wort (`historyKindLabel`) mit
// Datum („ohne Datum“, wenn keines da ist), die Notiz und die Herkunft mit
// Schloss („Von deinem Physio, nur lesen“). Nur lesend: kein Knopf, keine
// Farbcodierung der Art.
//
// Screenreader: ein Knoten mit dem vollständigen Label.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/date_format.dart';
import '../../logic/framework.dart';
import '../../logic/record_view.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'record_origin.dart';

class RecordHistoryRow extends StatelessWidget {
  const RecordHistoryRow({super.key, required this.entry});

  final HistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final String kind = historyKindLabel(entry.kind);
    // Sichtbar kurz („20. Sept. 2026“), gesprochen ausgeschrieben.
    final String date = entry.occurredOn == null
        ? S.historyNoDate
        : formatDateShortYear(entry.occurredOn!);
    final String spokenDate = entry.occurredOn == null
        ? S.historyNoDate
        : formatDateFull(entry.occurredOn!);
    final String? note = entry.note?.trim();
    final bool hasNote = note != null && note.isNotEmpty;
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: S.recordHistoryLabel(
        kind: kind,
        title: entry.title,
        date: spokenDate,
        note: hasNote ? note : null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: CuraSpace.s2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: CuraSpace.s1),
              child: CuraIcon(
                CuraIcons.stethoscope,
                color: c.text2,
                size: CuraDim.rowIcon,
              ),
            ),
            const SizedBox(width: CuraSpace.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    entry.title,
                    style: t.bodyStrong.copyWith(color: c.text1),
                  ),
                  Text(
                    S.labelWithMeta(kind, date),
                    style: t.secondary.copyWith(color: c.text2),
                  ),
                  if (hasNote)
                    Padding(
                      padding: const EdgeInsets.only(top: CuraSpace.s1),
                      child: Text(note, style: t.body.copyWith(color: c.text1)),
                    ),
                  const SizedBox(height: CuraSpace.s1),
                  const RecordOriginLine(own: false),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
