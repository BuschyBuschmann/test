// Detail einer Verletzung der Historie (Brief E-V3-11, 5): Zeitraum und
// „Verletzung oder OP am …“, „Schmerzverlauf“ als `PainBars` (bis 60 Tage je
// Tag, länger je Woche der höchste Wert, mit einem Satz darunter) samt Eckwerten,
// „Phasen“ und „Notizen“. Nur lesen. Das Detail lädt erst beim Öffnen und
// zeigt Laden und Fehler mit „Nochmal versuchen“.
import 'package:flutter/widgets.dart';

import '../../backend/physio_backend.dart' show InjuryDetail;
import '../../l10n/strings_physio_de.dart';
import '../../logic/clock.dart';
import '../../logic/injury_history.dart';
import '../../logic/pain_series.dart';
import '../../logic/patient_board.dart' show PracticeNote;
import '../../logic/phase_summary.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/notice_card.dart';
import '../../ui/components/pain_bars.dart';
import '../../ui/components/value_line.dart';
import '../overview/overview_details.dart'
    show DetailHeading, DetailList, DetailRow;
import '../overview/overview_tiles.dart' show phaseTitleOf;
import '../shell/physio_chrome.dart';
import '../state/board_tile.dart';
import '../state/injury_history_controller.dart';
import 'history_card.dart';

/// Ab so vielen Tagen zeigt der Verlauf je Woche den höchsten Wert.
const int kPainDailyMaxDays = 60;

class InjuryDetailBody extends StatelessWidget {
  const InjuryDetailBody({
    super.key,
    required this.history,
    required this.injuryId,
    required this.today,
  });

  final InjuryHistoryController history;
  final String injuryId;
  final LocalDay today;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return ListenableBuilder(
      listenable: history,
      builder: (BuildContext context, _) {
        InjurySummary? found;
        for (final InjurySummary s in history.summaries) {
          if (s.record.injuryId == injuryId) found = s;
        }
        if (found == null) {
          return Text(SP.historyEmpty, style: t.body.copyWith(color: c.text1));
        }
        final Tile<InjuryDetail> tile = history.detailOf(injuryId);
        final InjuryDetail? detail = tile.value;
        if (detail == null) {
          if (tile.hasError) {
            return NoticeCard(
              kind: NoticeKind.error,
              title: SP.tileFailed,
              message: '',
              action: SecondaryButton(
                label: SP.retry,
                onPressed: () => history.loadDetail(injuryId),
              ),
            );
          }
          return const PhysioLoadingView(label: SP.detailLoading, rows: 2);
        }
        return _content(
          context,
          found,
          detail,
          history.painSeriesOf(injuryId)!,
        );
      },
    );
  }

  String _date(LocalDay d) => SP.dateShort(d.year, d.month, d.day, today.year);

  Widget _content(
    BuildContext context,
    InjurySummary summary,
    InjuryDetail detail,
    PainSeries series,
  ) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final TextStyle secondary = t.secondary.copyWith(color: c.text2);
    final InjuryTexts texts = InjuryTexts(summary, today);
    final InjuryRecord record = summary.record;
    final PhaseSummary phases = record.phaseSummary(today);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(texts.period(), style: secondary),
        if (record.referenceDate != null)
          Text(
            SP.injuryReference(_date(record.referenceDate!)),
            style: secondary,
          ),
        const DetailHeading(SP.painCourse),
        ..._pain(context, series),
        const DetailHeading(SP.phasesHeading),
        if (phases.rows.isEmpty)
          Text(SP.noPhaseInPlan, style: t.body.copyWith(color: c.text1))
        else
          for (int i = 0; i < phases.rows.length; i++)
            DetailRow(
              last: i == phases.rows.length - 1,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: CuraPhysioDim.planPhaseNumber,
                    child: Text(
                      SP.number(phases.rows[i].number),
                      style: t.physioValue.copyWith(color: c.text1),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          phaseTitleOf(phases.rows[i]),
                          style: t.bodyStrong.copyWith(color: c.text1),
                        ),
                        Text(
                          SP.phaseMeta(
                            phases.rows[i].phase.plannedWeeks,
                            phases.rows[i].itemCount ?? 0,
                          ),
                          style: secondary,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        const DetailHeading(SP.notesHeading),
        if (detail.notes.isEmpty)
          Text(SP.noNotesShort, style: t.body.copyWith(color: c.text1))
        else
          for (int i = 0; i < detail.notes.length; i++)
            DetailRow(
              last: i == detail.notes.length - 1,
              child: _note(detail.notes[i], t, c),
            ),
        const SizedBox(height: CuraSpace.s4),
      ],
    );
  }

  Widget _note(PracticeNote n, CuraTypography t, CuraColors c) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Text(n.text, style: t.body.copyWith(color: c.text1)),
      Text(
        SP.noteMeta(
          n.authorName ?? SP.unknownAuthor,
          _date(LocalDay.from(n.createdAt.toLocal())),
          null,
        ),
        style: t.secondary.copyWith(color: c.text2),
      ),
    ],
  );

  /// Grafik, Datumsachse, Eckwerte; ohne Check-up nur ein Satz.
  List<Widget> _pain(BuildContext context, PainSeries series) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final TextStyle secondary = t.secondary.copyWith(color: c.text2);
    final PainSummary s = series.summary;
    if (series.kind != PainSeriesKind.withValues) {
      return <Widget>[
        Text(SP.noCheckupYet, style: t.body.copyWith(color: c.text1)),
      ];
    }
    final bool weekly = series.totalDays > kPainDailyMaxDays;
    final List<int?> values = weekly
        ? <int?>[for (final PainWeek w in series.weekly()) w.maxPain]
        : <int?>[for (final PainSlot slot in series.slots) slot.pain];
    // Textfassung der Grafik (UI-L7-42): je Tag bzw. je Woche ein Wert,
    // neueste zuerst; zuerst sieben Zeilen, dann „Alle anzeigen“.
    final List<Widget> valueRows = weekly
        ? <Widget>[
            for (final PainWeek w in series.weekly().reversed)
              if (w.maxPain != null)
                ValueLine(
                  word: SP.weekFrom(_date(w.from)),
                  value: '${w.maxPain}',
                ),
          ]
        : <Widget>[
            for (final PainSlot slot in series.valueSlots.reversed)
              ValueLine(
                word: SP.weekdayDate(
                  slot.day.year,
                  slot.day.month,
                  slot.day.day,
                  today.year,
                ),
                value: '${slot.pain}',
              ),
          ];
    return <Widget>[
      const SizedBox(height: CuraSpace.s1),
      PainBars(
        values: values,
        height: CuraOverviewDim.painDetailHeight,
        guides: true,
      ),
      const SizedBox(height: CuraSpace.s1),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(_date(series.from), style: secondary),
          Text(_date(series.to), style: secondary),
        ],
      ),
      const SizedBox(height: CuraSpace.s3),
      Text(
        SP.painCourseSummary(
          s.first!.pain!,
          s.latest!.pain!,
          s.highest!.pain!,
          _date(s.highest!.day),
        ),
        style: t.body.copyWith(color: c.text1),
      ),
      if (weekly) Text(SP.painCourseWeekly, style: secondary),
      const DetailHeading(SP.allValues),
      DetailList(
        visible: CuraOverviewDim.detailCheckupsVisible,
        rows: valueRows,
      ),
    ];
  }
}
