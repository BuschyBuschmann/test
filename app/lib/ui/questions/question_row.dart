// Eine Zeile der Liste „Deine Fragen“ (Ergänzung 5, 7.2 und 7.3): der Text
// vollständig (Umbruch statt Abschneiden), darunter `StatusChip` und die
// Datumszeile (`secondary`). Keine Karte je Eintrag: die Seite trennt die
// Zeilen mit Haarlinien; die Höhe richtet sich nach dem Inhalt, mindestens
// 64 dp.
//
// - „Wird gesendet“: Chip, keine Datumszeile.
// - „Wartet auf Verbindung“: Chip und „Wird gesendet, sobald du wieder online
//   bist.“
// - „Nicht gesendet“: eine vom Server dauerhaft abgelehnte Frage (gehalten bis
//   „Alles löschen“): Chip und „Diese Frage konnte nicht gesendet werden.“,
//   ohne Verbindungszusage.
// - „offen“: Chip und „Gesendet am 9. Okt.“.
// - „besprochen“: Chip und „besprochen am 13. Okt.“; der Text bleibt `text1`.
//
// Screenreader: eine Gruppe „Text, Status, Datumszeile“ (Datum mit
// ausgeschriebenem Monat). Der Fragetext steht nur hier, nie in Logs.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/clock.dart';
import '../../logic/date_format.dart';
import '../../logic/question_view.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/status_chip.dart';

class QuestionRow extends StatelessWidget {
  const QuestionRow({
    super.key,
    required this.entry,
    required this.currentYear,
  });

  final QuestionEntry entry;

  /// Jahr der Uhr: Tage in anderen Jahren tragen die Jahreszahl.
  final int currentYear;

  static StatusKind kindOf(QuestionEntryStatus status) => switch (status) {
    QuestionEntryStatus.sending => StatusKind.sending,
    QuestionEntryStatus.waiting => StatusKind.waiting,
    QuestionEntryStatus.notSent => StatusKind.notSent,
    QuestionEntryStatus.open => StatusKind.open,
    QuestionEntryStatus.discussed => StatusKind.discussed,
  };

  /// Die Datumszeile als (sichtbar, vorgelesen); `null` ohne Zeile.
  (String, String)? _line() {
    switch (entry.status) {
      case QuestionEntryStatus.sending:
        return null;
      case QuestionEntryStatus.waiting:
        return (S.dcOfflineLine, S.dcOfflineLine);
      case QuestionEntryStatus.notSent:
        return (S.askNotSentLine, S.askNotSentLine);
      case QuestionEntryStatus.open:
        final LocalDay day = LocalDay.from(entry.createdAt.toLocal());
        return (
          S.askSentOn(formatDateShort(day, currentYear: currentYear)),
          S.askSentOn(formatDateSpoken(day, currentYear: currentYear)),
        );
      case QuestionEntryStatus.discussed:
        final DateTime? at = entry.discussedAt;
        if (at == null) return null;
        final LocalDay day = LocalDay.from(at.toLocal());
        return (
          S.askDiscussedOn(formatDateShort(day, currentYear: currentYear)),
          S.askDiscussedOn(formatDateSpoken(day, currentYear: currentYear)),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final StatusKind kind = kindOf(entry.status);
    final (String, String)? line = _line();
    return Semantics(
      container: true,
      label: S.askEntryLabel(entry.text, StatusChip.labelFor(kind), line?.$2),
      child: ExcludeSemantics(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: CuraQuestionDim.entryMinHeight,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: CuraSpace.s3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(entry.text, style: t.body.copyWith(color: c.text1)),
                const SizedBox(height: CuraSpace.s2),
                Wrap(
                  spacing: CuraSpace.s2,
                  runSpacing: CuraSpace.s1,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    StatusChip(kind: kind),
                    if (line != null)
                      Text(
                        line.$1,
                        style: t.secondary.copyWith(color: c.text2),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
