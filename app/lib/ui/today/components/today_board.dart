// `TodayBoard` (Design-Brief v3 4, 6, 7.1a, 7.2, 9): die Anzeigetafel von Heute
// A. Titel „Heute“ (ohne Namen), Untertitel mit Datum, Woche und Name der
// heutigen Einheit, Freeze-Chip, drei Zellen: Streak, Wochenziel „N von 4“ mit
// vier Segmenten (das vierte mit Stern, das heutige als Rahmen; nach 4 von 4
// „geschafft“ mit Kupferstern auf `ink` bzw. `raised`) und Return to Sport
// (Wochen, „diese Woche“, danach „Woche N von 12“). Manny steht links und ragt
// 48 dp über die Unterkante; Tipp öffnet den Chat. Der Screenreader liest die
// Tafel als eine Gruppe mit vier Sätzen.
import 'package:flutter/widgets.dart';

import '../../../l10n/strings_de.dart';
import '../../../logic/clock.dart';
import '../../../logic/date_format.dart';
import '../../../theme/cura_colors.dart';
import '../../../theme/cura_component_metrics.dart';
import '../../../theme/cura_icons.dart';
import '../../../theme/cura_metrics.dart';
import '../../../theme/cura_typography.dart';
import '../../components/info_chip.dart';
import '../../components/manny.dart';
import '../../components/scoreboard.dart';
import '../../components/segment_bar.dart';
import '../../path/schedule/day_box.dart' show rewardFieldOf;
import '../today_data.dart';

/// Kupferstern auf `ink` (hell) bzw. `raised` (dunkel), 32 dp.
class RewardStarField extends StatelessWidget {
  const RewardStarField({super.key, this.size = CuraTodayDim.goalReachedField});

  final double size;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: rewardFieldOf(c),
          borderRadius: BorderRadius.circular(CuraRadius.tile),
        ),
        child: Center(
          child: CuraIcon(CuraIcons.star, color: c.reward, filled: true),
        ),
      ),
    );
  }
}

class TodayBoard extends StatelessWidget {
  const TodayBoard({
    super.key,
    required this.data,
    required this.day,
    required this.onMannyTap,
    this.mannyPose = MannyPose.neutral,
    this.zone,
  });

  final TodayData data;
  final LocalDay day;
  final VoidCallback onMannyTap;
  final MannyPose mannyPose;

  /// Inhalt rechts neben Manny unter der Tafel: die Sprechblase oder, wenn
  /// keine offen ist, die Zeile „Übungen · ca. 20 Min“ (kein leeres Band,
  /// UI-V3-20). Die Zone ist mindestens 48 dp hoch und wächst mit dem Inhalt.
  final Widget? zone;

  static const double _mannyHeight =
      CuraTodayDim.boardMannyWidth *
      CuraSize.mannyBodyHeight /
      CuraSize.mannyBodyWidth;

  /// Der Satz der Tafel für den Screenreader (Brief 9, E-V3-2).
  static String semantics(TodayData d) {
    final String unit = d.unitName == null
        ? ''
        : ' ${S.boardSentenceToday(d.unitName!, d.nextName)}';
    final String rts = switch (d.rts) {
      RtsCell.weeks => S.boardSentenceRts(d.rtsWeeks),
      RtsCell.thisWeek => S.boardSentenceRtsNow,
      RtsCell.after => S.boardSentenceWeek(d.week, d.totalWeeks),
    };
    return '${S.boardSentenceStreak(d.streak.count, d.frozen)} '
        '${S.boardSentenceGoal(d.weekDone, d.weekTotal)}$unit $rts';
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final double width = MediaQuery.sizeOf(context).width;
    final bool compact =
        width < kBoardCompactBelowWidth + 2 * CuraSpace.pageMargin;

    final Widget streak = StatCell(
      label: S.statStreak,
      value: '${data.streak.count}',
      unit: data.streak.count == 1 ? S.unitDay : S.unitDays,
      caption: data.frozen ? S.streakFrozenWord : null,
      compact: compact,
    );

    final Widget goal = data.goalReached
        ? StatCell(
            label: S.statWeekGoal,
            value: '',
            compact: compact,
            content: Padding(
              padding: const EdgeInsets.only(top: CuraSpace.s1),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: CuraSpace.s2,
                runSpacing: CuraSpace.s1,
                children: <Widget>[
                  const RewardStarField(),
                  Text(
                    S.goalReachedWord,
                    style: t.bodyStrong.copyWith(color: c.boardNum),
                  ),
                ],
              ),
            ),
            bar: SegmentBar(
              count: data.weekTotal,
              filled: data.weekTotal,
              starIndex: data.weekTotal - 1,
              tone: SegmentBarTone.board,
            ),
          )
        : StatCell(
            label: S.statWeekGoal,
            value: '${data.weekDone}',
            unit: S.ofN(data.weekTotal),
            compact: compact,
            bar: SegmentBar(
              count: data.weekTotal,
              filled: data.weekDone,
              todayIndex: data.todayIndex,
              starIndex: data.weekTotal - 1,
              tone: SegmentBarTone.board,
            ),
          );

    final Widget rts = switch (data.rts) {
      RtsCell.weeks => StatCell(
        label: S.statRts,
        value: '${data.rtsWeeks}',
        unit: S.unitWeeks,
        compact: compact,
      ),
      RtsCell.thisWeek => StatCell(
        label: S.statRts,
        value: '',
        compact: compact,
        content: Padding(
          padding: const EdgeInsets.only(top: CuraSpace.s1),
          child: Text(
            S.rtsThisWeek,
            style: t.title.copyWith(color: c.boardNum),
          ),
        ),
      ),
      RtsCell.after => StatCell(
        label: S.tableWeek,
        value: '${data.week}',
        unit: S.ofN(data.totalWeeks),
        compact: compact,
      ),
    };

    final Widget chips = InfoChip(
      icon: CuraIcons.snowflake,
      tone: InfoChipTone.board,
      label: '${data.streak.freezes}',
      semanticLabel: S.freezesLabel(data.streak.freezes),
    );

    final Widget manny = Semantics(
      button: true,
      label: S.mannyOpensChat,
      onTap: onMannyTap,
      excludeSemantics: true,
      child: MannyIllustration(
        key: const ValueKey<String>('today-manny'),
        height: _mannyHeight,
        pose: mannyPose,
        onTap: onMannyTap,
        excludeSemantics: true,
      ),
    );

    final double mannyLeft = CuraSpace.pageMargin;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Stack(
          children: <Widget>[
            Scoreboard(
              title: S.todayTitle,
              subtitle: S.todayBoardSubtitle(
                formatDateLong(day),
                data.week,
                data.unitName,
                unitOwnLine:
                    width < CuraTodayDim.cardCompactBelowWidth ||
                    MediaQuery.textScalerOf(context)
                            .scale(CuraSize.textScaleUnit) >=
                        CuraTodayDim.buttonAlongFromScale,
              ),
              chips: chips,
              cells: <Widget>[streak, goal, rts],
              semanticLabel: semantics(data),
              extraBottom: _mannyHeight - CuraTodayDim.boardMannyOverlap,
            ),
            // Der obere Teil Mannys liegt über der Tafel und damit außerhalb
            // der Zone darunter: seine Trefferfläche steht hier.
            Positioned(
              left: mannyLeft,
              bottom: 0,
              width: CuraTodayDim.boardMannyWidth,
              height: _mannyHeight - CuraTodayDim.boardMannyOverlap,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: onMannyTap,
              ),
            ),
          ],
        ),
        // Manny steht mit den Füßen 48 dp unter der Kante der Tafel; die Zone
        // rechts daneben trägt Blase bzw. Übungskopf.
        Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: CuraTodayDim.boardMannyOverlap,
              ),
              child: Padding(
                padding: EdgeInsets.only(
                  left: mannyLeft + CuraTodayDim.boardMannyWidth + CuraSpace.s2,
                  right: CuraSpace.pageMargin,
                ),
                child: Align(alignment: Alignment.centerLeft, child: zone),
              ),
            ),
            Positioned(
              left: mannyLeft,
              top: CuraTodayDim.boardMannyOverlap - _mannyHeight,
              child: manny,
            ),
          ],
        ),
      ],
    );
  }
}
