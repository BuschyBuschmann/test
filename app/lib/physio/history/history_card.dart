// Karte einer Verletzung in der Historie (Brief E-V3-11, 5): Bezeichnung,
// „aktiv“ (Wort und Symbol) bei der laufenden, Zeitraum und Dauer, darunter
// Trainingstreue, Schmerz zuerst und zuletzt, Phasen und Notizen. Die ganze
// Karte ist ein Ziel und öffnet das Detail. Die Zeilen und der Zeitraum
// entstehen aus `InjurySummary` (reine Logik) und stehen hier als Text; dieselben
// Sätze nutzt das Detail.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../logic/clock.dart';
import '../../logic/injury_history.dart';
import '../../logic/pain_series.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/cura_card.dart';
import '../../ui/components/cura_pressable.dart';
import '../../ui/components/info_chip.dart';
import '../../ui/components/value_line.dart';
import '../state/board_tile.dart';

/// Texte einer Verletzung der Historie.
class InjuryTexts {
  const InjuryTexts(this.summary, this.today);

  final InjurySummary summary;
  final LocalDay today;

  InjuryRecord get record => summary.record;

  String _date(LocalDay d, {bool spoken = false}) {
    // Bei Jahreswechsel tragen beide Daten das Jahr.
    final int year = summary.spansYears ? 0 : today.year;
    return spoken
        ? SP.dateSpoken(d.year, d.month, d.day, year)
        : SP.dateShort(d.year, d.month, d.day, year);
  }

  /// Bezugstag für das Datum „seit …“ (laufend): Jahr nur, wenn nicht heute.
  /// [spoken]: Monate ausgeschrieben (Label für den Screenreader).
  String period({bool spoken = false}) => summary.isActive
      ? SP.injurySince(
          _date(record.startedOn, spoken: spoken),
          summary.durationDays,
        )
      : SP.injuryRange(
          _date(record.startedOn, spoken: spoken),
          _date(summary.endDay, spoken: spoken),
          summary.durationDays,
        );

  String get training => summary.hasNoTraining
      ? SP.noTrainings
      : SP.trainingShare(
          summary.trainingDays,
          summary.durationDays,
          summary.trainingPercent,
        );

  String get phases {
    if (summary.phaseCount == 0) return SP.noPlanShort;
    final int? n = summary.phaseNumber;
    return n == null
        ? SP.phasesCount(summary.phaseCount)
        : SP.phasesOfCount(n, summary.phaseCount);
  }

  String get notes =>
      record.noteCount <= 0 ? SP.noneShort : SP.number(record.noteCount);

  /// Schmerz zuerst und zuletzt; `null`, solange das Detail fehlt.
  String? pain(Tile<Object?> detail, PainSeries? series) {
    if (detail.hasError) return SP.tileFailed;
    if (series == null) return null;
    final PainSummary s = series.summary;
    if (s.first == null || s.latest == null) return SP.noCheckupShort;
    return SP.painFirstLast(s.first!.pain!, s.latest!.pain!);
  }
}

class HistoryCard extends StatefulWidget {
  const HistoryCard({
    super.key,
    required this.texts,
    required this.pain,
    required this.onOpen,
    this.focusNode,
  });

  final InjuryTexts texts;

  /// Zeile „Schmerz“; `null` = lädt noch (dann steht „Wird geladen“).
  final String? pain;
  final VoidCallback onOpen;
  final FocusNode? focusNode;

  @override
  State<HistoryCard> createState() => _HistoryCardState();
}

class _HistoryCardState extends State<HistoryCard> {
  bool _hover = false;

  /// Titel, „aktiv“ und Chevron auf einer gemeinsamen Mittellinie der ersten
  /// Titelzeile; mit und ohne Chip gleicher Abstand zum Rand.
  Widget _titleRow(
    BuildContext context,
    CuraColors c,
    CuraTypography t,
    InjuryTexts x,
  ) {
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final double titleLine = scaler.scale(
      (t.heading.fontSize ?? 17) * (t.heading.height ?? 1),
    );
    final double rowLine = titleLine > CuraDim.chipHeight
        ? titleLine
        : CuraDim.chipHeight;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: rowLine),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                x.record.label,
                style: t.heading.copyWith(color: c.text1),
              ),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: rowLine),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              if (x.summary.isActive) ...<Widget>[
                const SizedBox(width: CuraSpace.s2),
                InfoChip(
                  icon: CuraIcons.play,
                  label: SP.injuryActive,
                  // `board` ist für die Moos-Fläche gedacht; auf der weißen
                  // Karte war „aktiv“ weiß auf Weiß (F2-8d).
                  tone: InfoChipTone.neutral,
                ),
              ],
              const SizedBox(width: CuraSpace.s2),
              CuraIcon(
                CuraIcons.chevronRight,
                color: c.text2,
                size: CuraOverviewDim.chevron,
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final InjuryTexts x = widget.texts;
    final String pain = widget.pain ?? SP.detailLoading;
    final String label = SP.sentences(<String>[
      x.record.label,
      if (x.summary.isActive) SP.injuryActive,
      x.period(spoken: true),
      SP.pairWords(SP.histTraining, x.training),
      SP.pairWords(SP.histPain, pain),
      SP.pairWords(SP.histPhases, x.phases),
      SP.pairWords(SP.histNotes, x.notes),
      SP.openDetails,
    ]);
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: CuraPressable(
        onPressed: widget.onOpen,
        semanticLabel: label,
        focusNode: widget.focusNode,
        ringRadius: CuraRadius.card,
        builder: (BuildContext context, bool pressed) => PressScale(
          pressed: pressed,
          child: CuraCard(
            tone: pressed || _hover ? CuraCardTone.raised : CuraCardTone.card,
            padding: const EdgeInsets.all(CuraOverviewDim.tilePadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _titleRow(context, c, t, x),
                const SizedBox(height: CuraSpace.s1),
                Text(x.period(), style: t.secondary.copyWith(color: c.text2)),
                const SizedBox(height: CuraSpace.s3),
                ValueLine(word: SP.histTraining, value: x.training),
                const SizedBox(height: CuraOverviewDim.valueLineGap),
                ValueLine(word: SP.histPain, value: pain),
                const SizedBox(height: CuraOverviewDim.valueLineGap),
                ValueLine(word: SP.histPhases, value: x.phases),
                const SizedBox(height: CuraOverviewDim.valueLineGap),
                ValueLine(word: SP.histNotes, value: x.notes),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
