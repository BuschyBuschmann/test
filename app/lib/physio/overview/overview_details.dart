// Details der Kacheln 2 bis 8 (Brief E-V3-11, 4): Inhalt der `FormPanel`s
// (Sheet am Handy, Seitenpanel am Rechner). Abschnitte tragen `heading`
// (Ebene 2), Zeilen trennt eine Haarlinie, keine Karte in der Karte. Lange
// Listen zeigen zuerst die genannte Zahl, dann „Alle anzeigen“. Die Details
// lesen aus dem `PatientBoardController` und aktualisieren sich mit ihm; nur
// „besprochen“ schreibt (Kachel 7). Das Panel der Notizen mit dem Feld „Neue
// Notiz“ steht in `note_panel.dart`.
import 'package:flutter/semantics.dart' show SemanticsService;
import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../logic/clock.dart';
import '../../logic/pain_series.dart';
import '../../logic/patient_board.dart';
import '../../logic/phase_summary.dart';
import '../../logic/physio_warnings.dart' show WarningReason;
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/pain_bars.dart';
import '../../ui/components/value_line.dart';
import '../state/board_tile.dart';
import '../state/patient_board_controller.dart';
import 'overview_tiles.dart';

/// Was ein Detail beim Schließen meldet: „Plan bearbeiten“ im Detail der
/// Phasen schließt das Panel und öffnet den Editor.
enum DetailAction { editPlan }

/// Abschnittsüberschrift (Ebene 2).
class DetailHeading extends StatelessWidget {
  const DetailHeading(this.text, {super.key, this.focusNode});

  final String text;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: CuraSpace.s6, bottom: CuraSpace.s2),
      child: Focus(
        focusNode: focusNode,
        skipTraversal: true,
        child: Semantics(
          header: true,
          child: Text(text, style: t.heading.copyWith(color: c.text1)),
        ),
      ),
    );
  }
}

/// Zeile einer Liste: Inhalt, darunter eine Haarlinie.
class DetailRow extends StatelessWidget {
  const DetailRow({super.key, required this.child, this.last = false});

  final Widget child;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(
                bottom: BorderSide(
                  color: c.cardBorder,
                  width: CuraSize.hairline,
                ),
              ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: CuraSpace.s3),
        child: child,
      ),
    );
  }
}

/// Liste, die zuerst [visible] Zeilen zeigt und mit „Alle anzeigen“ bis
/// [maxRows] aufklappt.
class DetailList extends StatefulWidget {
  const DetailList({super.key, required this.rows, required this.visible});

  final List<Widget> rows;
  final int visible;

  @override
  State<DetailList> createState() => _DetailListState();
}

class _DetailListState extends State<DetailList> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final List<Widget> rows = widget.rows;
    final bool more = !_all && rows.length > widget.visible;
    final List<Widget> shown = more ? rows.sublist(0, widget.visible) : rows;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < shown.length; i++)
          DetailRow(last: i == shown.length - 1 && !more, child: shown[i]),
        if (more) ...<Widget>[
          const SizedBox(height: CuraSpace.s2),
          SecondaryButton(
            label: SP.showAll,
            onPressed: () => setState(() => _all = true),
          ),
        ],
      ],
    );
  }
}

Widget _stateNote(BuildContext context, Tile<Object?> tile) {
  final CuraColors c = CuraColors.of(context);
  final CuraTypography t = CuraTypography.of(context);
  return Text(
    tile.hasError ? SP.tileFailed : SP.detailLoading,
    style: t.secondary.copyWith(color: c.text2),
  );
}

// ---------------------------------------------------------------------------
// Kachel 2
// ---------------------------------------------------------------------------

class WellbeingDetail extends StatelessWidget {
  const WellbeingDetail({super.key, required this.board, required this.env});

  final PatientBoardController board;
  final OverviewEnv env;

  LocalDay _dayOf(WarningNotice n) => n.localDays.isNotEmpty
      ? n.localDays.last
      : LocalDay.from(n.createdAt.toLocal());

  Widget _notice(BuildContext context, WarningNotice n) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final WarningReason? reason = n.reason;
    final String title = reason == null
        ? SP.warningBare
        : SP.warningReason(reason);
    final String when = n.localDays.length > 1
        ? SP.joinDays(<String>[
            for (final LocalDay d in n.localDays) env.date(d),
          ])
        : env.weekdayDate(_dayOf(n));
    final String detail = switch (reason) {
      WarningReason.painHigh when n.pain != null => SP.dotJoin(<String>[
        SP.painValueOfTen(n.pain!),
        when,
      ]),
      WarningReason.painRise when n.pain != null && n.previousPain != null =>
        SP.dotJoin(<String>[SP.painRise(n.previousPain!, n.pain!), when]),
      WarningReason.moodLowStreak => SP.dotJoin(<String>[
        SP.moodDaysInRow,
        when,
      ]),
      _ => when,
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: CuraSpace.s1),
          child: CuraIcon(
            CuraIcons.flag,
            color: c.text1,
            size: CuraPhysioDim.warnMarkerIcon,
          ),
        ),
        const SizedBox(width: CuraSpace.s2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: t.bodyStrong.copyWith(color: c.text1)),
              Text(detail, style: t.secondary.copyWith(color: c.text2)),
              if (reason == WarningReason.moodLowStreak)
                Text(
                  SP.patientDoesNotSee,
                  style: t.secondary.copyWith(color: c.text2),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _checkup(BuildContext context, CheckupDay d) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final TextStyle secondary = t.secondary.copyWith(color: c.text2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          env.weekdayDate(d.day),
          style: t.bodyStrong.copyWith(color: c.text1),
        ),
        Text(
          SP.wellbeingLine(
            SP.ratingWord(d.wellbeing),
            SP.ratingWord(d.motivation),
            SP.ratingWord(d.mood),
          ),
          style: secondary,
        ),
        Text(
          SP.bodyLine(
            SP.levelWord(d.swelling),
            env.limitationWord(d.limitations),
          ),
          style: secondary,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return ListenableBuilder(
      listenable: board,
      builder: (BuildContext context, _) {
        final WellbeingTileData? data = board.wellbeing.value;
        final List<CheckupDay>? trend = board.trend.value;
        final List<WarningNotice> fresh = <WarningNotice>[
          for (final WarningNotice n in data?.notices ?? <WarningNotice>[])
            if (n.unseen) n,
        ];
        final List<WarningNotice> seen = <WarningNotice>[
          for (final WarningNotice n in data?.notices ?? <WarningNotice>[])
            if (!n.unseen) n,
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (data == null)
              _stateNote(context, board.wellbeing)
            else if (data.notices.isEmpty) ...<Widget>[
              Text(SP.noWarnings, style: t.body.copyWith(color: c.text1)),
            ] else ...<Widget>[
              if (fresh.isNotEmpty) ...<Widget>[
                const DetailHeading(SP.groupNew),
                DetailList(
                  visible: CuraOverviewDim.detailWarningsVisible,
                  rows: <Widget>[
                    for (final WarningNotice n in fresh) _notice(context, n),
                  ],
                ),
              ],
              if (seen.isNotEmpty) ...<Widget>[
                const DetailHeading(SP.groupSeen),
                DetailList(
                  visible: CuraOverviewDim.detailWarningsVisible,
                  rows: <Widget>[
                    for (final WarningNotice n in seen) _notice(context, n),
                  ],
                ),
              ],
            ],
            const DetailHeading(SP.groupHistoryOfDays),
            if (trend == null)
              _stateNote(context, board.trend)
            else if (trend.isEmpty)
              Text(
                data?.snapshot.hasCheckup == true
                    ? SP.noCheckupIn30
                    : SP.noCheckupYet,
                style: t.body.copyWith(color: c.text1),
              )
            else
              DetailList(
                visible: CuraOverviewDim.detailCheckupsVisible,
                rows: <Widget>[
                  for (final CheckupDay d in checkupsNewestFirst(
                    trend,
                  ).take(CuraOverviewDim.detailCheckupsMax))
                    _checkup(context, d),
                ],
              ),
            const SizedBox(height: CuraSpace.s4),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Kachel 3
// ---------------------------------------------------------------------------

class PainDetail extends StatelessWidget {
  const PainDetail({super.key, required this.board, required this.env});

  final PatientBoardController board;
  final OverviewEnv env;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return ListenableBuilder(
      listenable: board,
      builder: (BuildContext context, _) {
        final List<CheckupDay>? days = board.trend.value;
        if (days == null) return _stateNote(context, board.trend);
        final PainSeries series = painSeriesOf(days, env.today);
        if (series.kind != PainSeriesKind.withValues) {
          return Text(
            painEmptyText(
              series.kind,
              olderCheckupKnown:
                  board.wellbeing.value?.snapshot.hasCheckup ?? false,
            ),
            style: t.body.copyWith(color: c.text1),
          );
        }
        final TextStyle secondary = t.secondary.copyWith(color: c.text2);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            PainBars(
              values: <int?>[for (final PainSlot s in series.slots) s.pain],
              height: CuraOverviewDim.painDetailHeight,
              guides: true,
            ),
            const SizedBox(height: CuraSpace.s1),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(env.date(series.from), style: secondary),
                Text(SP.today, style: secondary),
              ],
            ),
            const SizedBox(height: CuraSpace.s3),
            Text(
              SP.daysWithCheckup(series.daysWithValue, series.totalDays),
              style: t.body.copyWith(color: c.text1),
            ),
            Text(SP.zeroIsLine, style: secondary),
            const DetailHeading(SP.allValues),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final PainSlot s in series.valueSlots.reversed)
                  DetailRow(
                    child: ValueLine(
                      word: env.weekdayDate(s.day),
                      value: '${s.pain}',
                    ),
                  ),
              ],
            ),
            const SizedBox(height: CuraSpace.s4),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Kachel 4
// ---------------------------------------------------------------------------

class TrainingDetail extends StatelessWidget {
  const TrainingDetail({super.key, required this.board, required this.env});

  final PatientBoardController board;
  final OverviewEnv env;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final TextStyle secondary = t.secondary.copyWith(color: c.text2);
    return ListenableBuilder(
      listenable: board,
      builder: (BuildContext context, _) {
        final TrainingTileData? data = board.training.value;
        if (data == null) return _stateNote(context, board.training);
        final TrainingSince? since = data.since;
        if (since == null) {
          return Text(SP.noTrainingYet, style: t.body.copyWith(color: c.text1));
        }
        final TrainingRatio ratio = trainingRatio(since, env.today);
        final String? streak = streakText(since, env);
        final List<SkippedExercise> skipped = skippedNewestFirst(since.skipped);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              ratio.appointmentToday
                  ? SP.appointmentWasToday
                  : SP.trainingRatio(ratio.trainingDays, ratio.dayCount),
              style: t.body.copyWith(color: c.text1),
            ),
            if (streak != null) Text(streak, style: secondary),
            if (skipped.isNotEmpty) ...<Widget>[
              const DetailHeading(SP.skippedHeading),
              DetailList(
                visible: CuraOverviewDim.detailTrainingDaysVisible,
                rows: <Widget>[
                  for (final SkippedExercise e in skipped)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          e.exerciseName.isEmpty
                              ? SP.unknownExercise
                              : e.exerciseName,
                          style: t.bodyStrong.copyWith(color: c.text1),
                        ),
                        Text(
                          SP.skippedMeta(
                            skipReasonWord(e.reason),
                            env.weekdayDate(e.localDay),
                          ),
                          style: secondary,
                        ),
                      ],
                    ),
                ],
              ),
            ],
            const DetailHeading(SP.trainingDaysHeading),
            if (data.days.isEmpty)
              Text(SP.noTrainingYet, style: t.body.copyWith(color: c.text1))
            else
              DetailList(
                visible: CuraOverviewDim.detailTrainingDaysVisible,
                rows: <Widget>[
                  for (final TrainingDay d in data.days)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          env.weekdayDate(d.day),
                          style: t.bodyStrong.copyWith(color: c.text1),
                        ),
                        Text(
                          SP.trainingDayMeta(
                            d.doneCount,
                            d.plannedCount,
                            d.rating == null ? null : SP.ratingWord(d.rating!),
                          ),
                          style: secondary,
                        ),
                      ],
                    ),
                ],
              ),
            const SizedBox(height: CuraSpace.s4),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Kachel 5
// ---------------------------------------------------------------------------

class ExercisesDetail extends StatelessWidget {
  const ExercisesDetail({super.key, required this.board, required this.env});

  final PatientBoardController board;
  final OverviewEnv env;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final TextStyle secondary = t.secondary.copyWith(color: c.text2);
    return ListenableBuilder(
      listenable: board,
      builder: (BuildContext context, _) {
        final List<ExerciseFeedback>? rows = board.exercises.value;
        if (rows == null) return _stateNote(context, board.exercises);
        final List<ExerciseFeedback> ordered = orderExerciseFeedback(rows);
        if (ordered.isEmpty) {
          return Text(SP.noRatingYet, style: t.body.copyWith(color: c.text1));
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(SP.last30Days, style: secondary),
            const SizedBox(height: CuraSpace.s2),
            for (int i = 0; i < ordered.length; i++)
              DetailRow(
                last: i == ordered.length - 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      ordered[i].exerciseName.isEmpty
                          ? SP.unknownExercise
                          : ordered[i].exerciseName,
                      style: t.bodyStrong.copyWith(color: c.text1),
                    ),
                    Text(
                      SP.dotJoin(<String>[
                        for (final ExerciseRating r in ExerciseRating.values)
                          if (ordered[i].countOf(r) > 0)
                            SP.ratingCount(
                              ordered[i].countOf(r),
                              ratingWordOf(r),
                            ),
                      ]),
                      style: secondary,
                    ),
                    if (ordered[i].weightIncreasedCount > 0)
                      Text(
                        SP.weightIncreased(ordered[i].weightIncreasedCount),
                        style: secondary,
                      ),
                  ],
                ),
              ),
            const SizedBox(height: CuraSpace.s4),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Kachel 6
// ---------------------------------------------------------------------------

class PhaseDetail extends StatelessWidget {
  const PhaseDetail({super.key, required this.board, required this.env});

  final PatientBoardController board;
  final OverviewEnv env;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return ListenableBuilder(
      listenable: board,
      builder: (BuildContext context, _) {
        final PlanTileData? data = board.plan.value;
        if (data == null) return _stateNote(context, board.plan);
        final PhaseSummary s = phaseSummaryOf(data, env.today);
        if (s.rows.isEmpty) {
          return Text(SP.noPhaseInPlan, style: t.body.copyWith(color: c.text1));
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (int i = 0; i < s.rows.length; i++)
              DetailRow(
                last: i == s.rows.length - 1,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      width: CuraPhysioDim.planPhaseNumber,
                      child: Text(
                        SP.number(s.rows[i].number),
                        style: t.physioValue.copyWith(color: c.text1),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            phaseTitleOf(s.rows[i]),
                            style: t.bodyStrong.copyWith(color: c.text1),
                          ),
                          Text(
                            SP.phaseMeta(
                              s.rows[i].phase.plannedWeeks,
                              s.rows[i].itemCount ?? 0,
                            ),
                            style: t.secondary.copyWith(color: c.text2),
                          ),
                          if (s.rows[i].isCurrent)
                            Text(
                              SP.currentPhaseMark,
                              style: t.meta.copyWith(
                                color: c.leadText,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: CuraSpace.s4),
          ],
        );
      },
    );
  }
}

/// Fuß des Details „Phase“: „Plan bearbeiten“ schließt das Panel.
class PhaseDetailFooter extends StatelessWidget {
  const PhaseDetailFooter({super.key});

  @override
  Widget build(BuildContext context) => SecondaryButton(
    label: SP.editPlan,
    onPressed: () => Navigator.of(context).pop(DetailAction.editPlan),
  );
}

// ---------------------------------------------------------------------------
// Kachel 7
// ---------------------------------------------------------------------------

class QuestionsDetail extends StatefulWidget {
  const QuestionsDetail({super.key, required this.board, required this.env});

  final PatientBoardController board;
  final OverviewEnv env;

  @override
  State<QuestionsDetail> createState() => _QuestionsDetailState();
}

class _QuestionsDetailState extends State<QuestionsDetail> {
  final Map<String, FocusNode> _nodes = <String, FocusNode>{};
  final FocusNode _discussedHeading = FocusNode(
    debugLabel: 'Überschrift Besprochen',
  );

  FocusNode _nodeOf(String id) =>
      _nodes.putIfAbsent(id, () => FocusNode(debugLabel: 'Frage $id'));

  @override
  void dispose() {
    for (final FocusNode n in _nodes.values) {
      n.dispose();
    }
    _discussedHeading.dispose();
    super.dispose();
  }

  void _announce(String text) {
    SemanticsService.sendAnnouncement(
      View.of(context),
      text,
      Directionality.of(context),
    );
  }

  /// Nach dem Umschalten: Fokus auf den Knopf der nächsten offenen Frage,
  /// ohne weitere auf die Überschrift „Besprochen“; beim Wiederöffnen auf den
  /// Knopf der wieder offenen Frage.
  void _focusAfter(String id, bool discussed) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final List<PracticeQuestion> open = openQuestionsOldestFirst(
        widget.board.questions.value ?? const <PracticeQuestion>[],
      );
      if (!discussed) {
        _nodes[id]?.requestFocus();
      } else if (open.isNotEmpty) {
        _nodeOf(open.first.id).requestFocus();
      } else {
        _discussedHeading.requestFocus();
      }
    });
  }

  Future<void> _toggle(String id, bool discussed) async {
    final bool ok = await widget.board.setQuestionDiscussed(id, discussed);
    if (!mounted || !ok) return;
    _announce(discussed ? SP.markedDiscussedAnnounce : SP.reopenedAnnounce);
    _focusAfter(id, discussed);
  }

  Widget _error(BuildContext context, String id) {
    if (widget.board.questionError(id) == null) return const SizedBox.shrink();
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: CuraSpace.s2),
      child: Semantics(
        liveRegion: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            CuraIcon(CuraIcons.alertTriangle, color: c.text1),
            const SizedBox(width: CuraSpace.s2),
            Expanded(
              child: Text(
                SP.questionSaveFailed,
                style: t.secondary.copyWith(color: c.text1),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final TextStyle secondary = t.secondary.copyWith(color: c.text2);
    return ListenableBuilder(
      listenable: widget.board,
      builder: (BuildContext context, _) {
        final List<PracticeQuestion>? list = widget.board.questions.value;
        if (list == null) return _stateNote(context, widget.board.questions);
        final List<PracticeQuestion> open = openQuestionsOldestFirst(list);
        final List<PracticeQuestion> done = discussedQuestionsNewestFirst(list);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(SP.questionsHint, style: secondary),
            const DetailHeading(SP.groupOpen),
            if (open.isEmpty)
              Text(SP.noOpenQuestions, style: t.body.copyWith(color: c.text1))
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (int i = 0; i < open.length; i++)
                    DetailRow(
                      last: i == open.length - 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            open[i].text,
                            style: t.body.copyWith(color: c.text1),
                          ),
                          Text(
                            SP.askedOn(widget.env.dateOf(open[i].createdAt)),
                            style: secondary,
                          ),
                          const SizedBox(height: CuraSpace.s2),
                          SecondaryButton(
                            label: SP.markDiscussed,
                            focusNode: _nodeOf(open[i].id),
                            busy: widget.board.isQuestionBusy(open[i].id),
                            busyStatus: SP.saving,
                            onPressed: widget.board.isQuestionBusy(open[i].id)
                                ? () {}
                                : () => _toggle(open[i].id, true),
                          ),
                          _error(context, open[i].id),
                        ],
                      ),
                    ),
                ],
              ),
            DetailHeading(SP.groupDiscussed, focusNode: _discussedHeading),
            if (done.isEmpty)
              Text(SP.noQuestions, style: t.body.copyWith(color: c.text1))
            else
              DetailList(
                visible: CuraOverviewDim.detailQuestionsDiscussedVisible,
                rows: <Widget>[
                  for (final PracticeQuestion q in done)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(q.text, style: t.body.copyWith(color: c.text1)),
                        Text(
                          SP.discussedOn(
                            widget.env.dateOf(q.discussedAt ?? q.createdAt),
                            q.discussedByName,
                          ),
                          style: secondary,
                        ),
                        CuraTextButton(
                          label: SP.reopen,
                          onPressed: widget.board.isQuestionBusy(q.id)
                              ? null
                              : () => _toggle(q.id, false),
                        ),
                        _error(context, q.id),
                      ],
                    ),
                ],
              ),
            const SizedBox(height: CuraSpace.s4),
          ],
        );
      },
    );
  }
}
