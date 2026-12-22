// Kacheln 2 bis 8 der Patientenübersicht (Brief E-V3-11, 2.4 und 3): Inhalt je
// Kachel aus den Werten des `PatientBoardController`, zusammengesetztes Label
// für den Screenreader, Platzhalter beim Laden und Fehlerzustand je Kachel. Die
// ganze Kachel ist ein Ziel (öffnet das Detail; bei einem Ladefehler lädt sie
// die Kachel neu). Texte nur aus `SP`.
import 'dart:ui' show SemanticsRole;

import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../logic/clock.dart';
import '../../logic/daily_checkup_draft.dart' show DailyLimitation;
import '../../logic/pain_series.dart';
import '../../logic/patient_board.dart';
import '../../logic/phase_summary.dart';
import '../../logic/physio_warnings.dart' show WarningSummary;
import '../../logic/session_checkup_draft.dart' show SkipReason;
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/overview_tile.dart';
import '../../ui/components/pain_bars.dart';
import '../../ui/components/preview_text.dart';
import '../../ui/components/value_line.dart';
import '../../ui/components/warn_marker.dart';
import '../state/board_tile.dart';
import '../state/patient_board_controller.dart';

/// Gemeinsame Umgebung der Kacheln und Details: Tag, Schrift, Maße.
class OverviewEnv {
  const OverviewEnv({
    required this.today,
    required this.largeText,
    required this.multiColumn,
    required this.padding,
    this.activeInjuryId,
  });

  final LocalDay today;

  /// Ab 130 % Schrift: Vorschau ungekürzt, nur eine Frage.
  final bool largeText;

  /// Drei Spalten (Rechner): die Schmerzgrafik füllt die Reihe.
  final bool multiColumn;

  /// Innenabstand der Kachel.
  final double padding;
  final String? activeInjuryId;

  int get year => today.year;

  String date(LocalDay d) => SP.dateShort(d.year, d.month, d.day, year);
  String spoken(LocalDay d) => SP.dateSpoken(d.year, d.month, d.day, year);
  String weekdayDate(LocalDay d) =>
      SP.weekdayDate(d.year, d.month, d.day, year);
  String dateOf(DateTime t) => date(LocalDay.from(t.toLocal()));
  String spokenOf(DateTime t) => spoken(LocalDay.from(t.toLocal()));

  /// Wörter der Skala eines Check-ups.
  String limitationWord(DailyLimitation l) => SP.levelWord(switch (l) {
    DailyLimitation.none => 0,
    DailyLimitation.mild => 1,
    DailyLimitation.marked => 2,
    DailyLimitation.severe => 3,
  });
}

/// Inhalt einer Kachel (Titel, Label, Kernwert, Zeilen).
class TileSpec {
  const TileSpec({
    required this.title,
    required this.label,
    this.core,
    this.corePrefix,
    this.coreSuffix,
    this.lines = const <Widget>[],
    this.fillBuilder,
    this.afterFill = const <Widget>[],
  });

  final String title;
  final String label;
  final String? core;
  final String? corePrefix;
  final String? coreSuffix;
  final List<Widget> lines;
  final Widget Function(BuildContext, bool)? fillBuilder;
  final List<Widget> afterFill;
}

/// Eine Kachel mit Laden, Fehler und Inhalt.
class BoardTileView<T> extends StatelessWidget {
  const BoardTileView({
    super.key,
    required this.tile,
    required this.fallbackTitle,
    required this.env,
    required this.onOpen,
    required this.onRetry,
    required this.spec,
    this.focusNode,
  });

  final Tile<T> tile;
  final String fallbackTitle;
  final OverviewEnv env;
  final VoidCallback onOpen;
  final VoidCallback onRetry;
  final FocusNode? focusNode;
  final TileSpec Function(BuildContext context, T value) spec;

  @override
  Widget build(BuildContext context) {
    if (tile.hasValue) {
      final TileSpec s = spec(context, tile.value as T);
      return _listItem(
        OverviewTile(
          title: s.title,
          semanticLabel: SP.sentences(<String>[s.label, SP.openDetails]),
          onPressed: onOpen,
          core: s.core,
          corePrefix: s.corePrefix,
          coreSuffix: s.coreSuffix,
          padding: env.padding,
          focusNode: focusNode,
          fillBuilder: s.fillBuilder,
          afterFill: s.afterFill,
          children: s.lines,
        ),
      );
    }
    if (tile.hasError) {
      final CuraColors c = CuraColors.of(context);
      final CuraTypography t = CuraTypography.of(context);
      return _listItem(
        OverviewTile(
          title: fallbackTitle,
          semanticLabel: SP.tileFailedLabel(fallbackTitle),
          onPressed: onRetry,
          showChevron: false,
          padding: env.padding,
          focusNode: focusNode,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                CuraIcon(CuraIcons.alertTriangle, color: c.text1),
                const SizedBox(width: CuraSpace.s2),
                Expanded(
                  child: Text(
                    SP.tileFailed,
                    style: t.body.copyWith(color: c.text1),
                  ),
                ),
              ],
            ),
            Text(SP.retry, style: t.bodyStrong.copyWith(color: c.text1)),
          ],
        ),
      );
    }
    return const OverviewTilePlaceholder();
  }

  /// Jede Kachel ist ein Eintrag der Liste „Übersicht“.
  Widget _listItem(Widget tile) =>
      Semantics(container: true, role: SemanticsRole.listItem, child: tile);
}

// ---------------------------------------------------------------------------
// Kachel 2: Befinden, Motivation, Warnzeichen
// ---------------------------------------------------------------------------

TileSpec wellbeingSpec(
  BuildContext context,
  WellbeingTileData d,
  OverviewEnv env,
) {
  final CuraColors c = CuraColors.of(context);
  final CuraTypography t = CuraTypography.of(context);
  final TextStyle secondary = t.secondary.copyWith(color: c.text2);
  final WarningSummary summary = summarizeUnseenNotices(d.notices);
  final String warning = summary.hasWarning
      ? SP.warningText(summary.reasons)
      : SP.noNewWarnings;
  final WellbeingSnapshot s = d.snapshot;
  final List<Widget> lines = <Widget>[
    if (summary.hasWarning)
      Padding(
        padding: const EdgeInsets.only(bottom: CuraSpace.s1),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: WarnMarker(label: warning),
        ),
      )
    else
      Text(warning, style: secondary),
  ];
  final List<String> label = <String>[SP.tileWellbeing, warning];
  if (!s.hasCheckup) {
    lines.add(Text(SP.noCheckupYet, style: secondary));
    label.add(SP.noCheckupYet);
  } else {
    // Fehlt ein Wert, fehlt die Zeile; es wird nichts ersetzt oder erfunden.
    final List<(String, String)> pairs = <(String, String)>[
      if (s.wellbeing != null) (SP.lineWellbeing, SP.ratingWord(s.wellbeing!)),
      if (s.motivation != null)
        (SP.lineMotivation, SP.ratingWord(s.motivation!)),
      if (s.mood != null) (SP.lineMood, SP.ratingWord(s.mood!)),
      if (s.swelling != null) (SP.lineSwelling, SP.levelWord(s.swelling!)),
      if (s.limitations != null)
        (SP.lineLimitation, env.limitationWord(s.limitations!)),
    ];
    lines.addAll(<Widget>[
      for (final (String word, String value) in pairs)
        ValueLine(word: word, value: value),
    ]);
    final LocalDay day = s.lastLocalDay!;
    final int daysAgo = day.daysUntil(env.today).clamp(0, 1000000);
    final String when = SP.checkupOf(
      daysAgo,
      day.year,
      day.month,
      day.day,
      env.year,
    );
    lines.add(Text(when, style: secondary));
    label.addAll(<String>[
      if (pairs.isNotEmpty)
        SP.commaList(<String>[
          for (final (String word, String value) in pairs)
            SP.pairWords(word, value),
        ]),
      SP.checkupOfSpoken(daysAgo, day.year, day.month, day.day, env.year),
    ]);
  }
  return TileSpec(
    title: SP.tileWellbeing,
    label: SP.sentences(label),
    lines: lines,
  );
}

// ---------------------------------------------------------------------------
// Kachel 3: Schmerz, letzte 30 Tage
// ---------------------------------------------------------------------------

PainSeries painSeriesOf(List<CheckupDay> days, LocalDay today) =>
    PainSeries.lastDays(painPointsOf(days), today);

/// Text ohne Schmerzwerte im Fenster. Geladen sind nur die letzten 30 Tage;
/// kennt Kachel 2 (oder das Detail) einen älteren Check-up
/// ([olderCheckupKnown]), heißt es „Kein Check-up in den letzten 30 Tagen“,
/// sonst „Noch kein Check-up“.
String painEmptyText(PainSeriesKind kind, {required bool olderCheckupKnown}) =>
    kind == PainSeriesKind.noneEver && !olderCheckupKnown
    ? SP.noCheckupYet
    : SP.noCheckupIn30;

TileSpec painSpec(
  BuildContext context,
  List<CheckupDay> days,
  OverviewEnv env, {
  bool olderCheckupKnown = false,
}) {
  final CuraColors c = CuraColors.of(context);
  final CuraTypography t = CuraTypography.of(context);
  final TextStyle secondary = t.secondary.copyWith(color: c.text2);
  final PainSeries series = painSeriesOf(days, env.today);
  if (series.kind != PainSeriesKind.withValues) {
    final String empty = painEmptyText(
      series.kind,
      olderCheckupKnown: olderCheckupKnown,
    );
    return TileSpec(
      title: SP.tilePain,
      label: SP.sentences(<String>[SP.tilePain, empty]),
      lines: <Widget>[Text(empty, style: secondary)],
    );
  }
  final PainSummary sum = series.summary;
  final PainSlot latest = sum.latest!;
  final String suffix = sum.latestIsToday
      ? SP.painOfTenToday
      : SP.painOfTenOn(env.date(latest.day));
  final String latestSpoken = sum.latestIsToday
      ? SP.painTodaySpoken(latest.pain!)
      : SP.painOnSpoken(latest.pain!, env.spoken(latest.day));
  final List<String> label = <String>[SP.tilePain, latestSpoken];
  final List<Widget> lines = <Widget>[];
  final PainSlot? prev = sum.previous;
  if (prev != null) {
    lines.add(
      Text(SP.painBefore(prev.pain!, env.date(prev.day)), style: secondary),
    );
    label.add(SP.painBefore(prev.pain!, env.spoken(prev.day)));
  }
  final PainSlot high = sum.highest!;
  lines.add(
    Text(SP.painHighest(high.pain!, env.date(high.day)), style: secondary),
  );
  label.add(SP.painHighest(high.pain!, env.spoken(high.day)));
  final List<int?> values = <int?>[
    for (final PainSlot slot in series.slots) slot.pain,
  ];
  final double min = env.multiColumn
      ? CuraOverviewDim.painMinHeightDesktop
      : CuraOverviewDim.painMinHeightPhone;
  return TileSpec(
    title: SP.tilePain,
    label: SP.sentences(label),
    core: '${latest.pain}',
    coreSuffix: suffix,
    lines: lines,
    fillBuilder: (BuildContext context, bool bounded) => bounded
        ? Align(
            alignment: Alignment.topCenter,
            child: PainBars(
              values: values,
              minHeight: min,
              maxHeight: CuraOverviewDim.painMaxHeightDesktop,
            ),
          )
        : PainBars(values: values, height: min),
    afterFill: <Widget>[
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(env.date(series.from), style: secondary),
          Text(SP.today, style: secondary),
        ],
      ),
    ],
  );
}

// ---------------------------------------------------------------------------
// Kachel 4: Training
// ---------------------------------------------------------------------------

String trainingTitle(TrainingSince? s) => switch (s?.basis) {
  TrainingBasis.binding => SP.tileTrainingBinding,
  TrainingBasis.injuryStart => SP.tileTrainingInjury,
  _ => SP.tileTrainingAppointment,
};

String skipReasonWord(SkipReason? r) => switch (r) {
  null => SP.skipNoReason,
  SkipReason.time => SP.skipReasonWords[0],
  SkipReason.pain => SP.skipReasonWords[1],
  SkipReason.material => SP.skipReasonWords[2],
  SkipReason.other => SP.skipReasonWords[3],
};

/// „Streak 3 Tage“; [spoken]: Monat ausgeschrieben (Kachellabel).
String? streakText(TrainingSince s, OverviewEnv env, {bool spoken = false}) {
  final int? n = s.streakAfter;
  if (n == null) return null;
  if (streakIsStale(s.streakLocalDay, env.today)) {
    final LocalDay day = s.streakLocalDay!;
    return SP.streakStale(n, spoken ? env.spoken(day) : env.date(day));
  }
  return SP.streakDays(n);
}

/// „2 übersprungen: Material fehlte, Schmerz“ (je Grund einmal).
String? skippedText(TrainingSince s) {
  if (s.skipped.isEmpty) return null;
  final List<String> reasons = <String>[];
  for (final SkippedExercise e in skippedNewestFirst(s.skipped)) {
    final String w = skipReasonWord(e.reason);
    if (!reasons.contains(w)) reasons.add(w);
  }
  return SP.skippedCount(s.skipped.length, reasons);
}

TileSpec trainingSpec(
  BuildContext context,
  TrainingTileData d,
  OverviewEnv env,
) {
  final CuraColors c = CuraColors.of(context);
  final CuraTypography t = CuraTypography.of(context);
  final TextStyle secondary = t.secondary.copyWith(color: c.text2);
  final TrainingSince? since = d.since;
  final String title = trainingTitle(since);
  if (since == null) {
    return TileSpec(
      title: title,
      label: SP.sentences(<String>[title, SP.noTrainingYet]),
      lines: <Widget>[Text(SP.noTrainingYet, style: secondary)],
    );
  }
  final TrainingRatio ratio = trainingRatio(since, env.today);
  final List<String> label = <String>[title];
  String? core;
  String? suffix;
  final List<Widget> lines = <Widget>[];
  if (ratio.appointmentToday) {
    lines.add(Text(SP.appointmentWasToday, style: secondary));
    label.add(SP.appointmentWasToday);
  } else {
    core = '${ratio.trainingDays}';
    suffix = SP.ofDays(ratio.dayCount);
    label.add('$core$suffix');
  }
  final String? streak = streakText(since, env);
  if (streak != null) {
    lines.add(Text(streak, style: secondary));
    label.add(streakText(since, env, spoken: true)!);
  }
  final String? skipped = skippedText(since);
  if (skipped != null) {
    lines.add(Text(skipped, style: secondary));
    label.add(skipped);
  }
  return TileSpec(
    title: title,
    label: SP.sentences(label),
    core: core,
    coreSuffix: suffix,
    lines: lines,
  );
}

// ---------------------------------------------------------------------------
// Kachel 5: Übungen gut/schlecht
// ---------------------------------------------------------------------------

String ratingWordOf(ExerciseRating r) => switch (r) {
  ExerciseRating.pain => SP.ratingPain,
  ExerciseRating.hard => SP.ratingHard,
  ExerciseRating.right => SP.ratingRight,
  ExerciseRating.easy => SP.ratingEasy,
};

/// „2× Schmerz“ (häufigste schlechteste Bewertung).
String? headlineText(ExerciseFeedback f) {
  final ExerciseRating? h = f.headline;
  if (h == null) return null;
  return SP.ratingCount(f.countOf(h), ratingWordOf(h));
}

TileSpec exercisesSpec(
  BuildContext context,
  List<ExerciseFeedback> rows,
  OverviewEnv env,
) {
  final CuraColors c = CuraColors.of(context);
  final CuraTypography t = CuraTypography.of(context);
  final ExerciseFeedbackTile tile = exerciseFeedbackTile(rows);
  if (tile.isEmpty) {
    return TileSpec(
      title: SP.tileExercises,
      label: SP.sentences(<String>[SP.tileExercises, SP.noRatingYet]),
      lines: <Widget>[
        Text(SP.noRatingYet, style: t.secondary.copyWith(color: c.text2)),
      ],
    );
  }
  final List<Widget> lines = <Widget>[];
  final List<String> label = <String>[SP.tileExercises];
  for (final ExerciseFeedback f in tile.shown) {
    final String name = f.exerciseName.isEmpty
        ? SP.unknownExercise
        : f.exerciseName;
    final String value = headlineText(f) ?? '';
    lines.add(ValueLine(word: name, value: value));
    label.add(SP.commaList(<String>[name, value]));
  }
  if (tile.moreCount > 0) {
    lines.add(
      Text(
        SP.andMore(tile.moreCount),
        style: t.secondary.copyWith(color: c.text2),
      ),
    );
    label.add(SP.andMore(tile.moreCount));
  }
  return TileSpec(
    title: SP.tileExercises,
    label: SP.sentences(label),
    lines: lines,
  );
}

// ---------------------------------------------------------------------------
// Kachel 6: Phase und nächstes Ziel
// ---------------------------------------------------------------------------

PhaseSummary phaseSummaryOf(PlanTileData d, LocalDay today) =>
    d.record?.phaseSummary(today) ??
    const PhaseSummary(kind: PhaseSummaryKind.emptyPlan);

String phaseTitleOf(PhaseRow r) =>
    r.phase.title.isEmpty ? SP.phaseUntitled : r.phase.title;

TileSpec phaseSpec(BuildContext context, PlanTileData d, OverviewEnv env) {
  final CuraColors c = CuraColors.of(context);
  final CuraTypography t = CuraTypography.of(context);
  final TextStyle secondary = t.secondary.copyWith(color: c.text2);
  final PhaseSummary s = phaseSummaryOf(d, env.today);
  switch (s.kind) {
    case PhaseSummaryKind.emptyPlan:
      return TileSpec(
        title: SP.tilePhase,
        label: SP.sentences(<String>[SP.tilePhase, SP.noPhaseInPlan]),
        lines: <Widget>[Text(SP.noPhaseInPlan, style: secondary)],
      );
    case PhaseSummaryKind.noCurrentPhase:
      return TileSpec(
        title: SP.tilePhase,
        label: SP.sentences(<String>[SP.tilePhase, SP.noCurrentPhase]),
        lines: <Widget>[Text(SP.noCurrentPhase, style: secondary)],
      );
    case PhaseSummaryKind.current:
      final PhaseRow cur = s.current!;
      final String title = phaseTitleOf(cur);
      final List<String> label = <String>[
        SP.tilePhase,
        '${SP.phasePrefix}${cur.number}${SP.phaseOf(s.phaseCount)}',
        title,
      ];
      final List<Widget> lines = <Widget>[
        Text(title, style: t.body.copyWith(color: c.text1)),
      ];
      if (s.week != null || s.plannedUntilWeek != null) {
        final String weeks = SP.weekPlanned(s.week, s.plannedUntilWeek);
        lines.add(Text(weeks, style: secondary));
        label.add(weeks);
      }
      final String next = s.isLastPhase
          ? SP.lastPhaseInPlan
          : SP.nextGoal(
              s.nextGoalTitle!.isEmpty ? SP.phaseUntitled : s.nextGoalTitle!,
            );
      lines.add(Text(next, style: secondary));
      label.add(next);
      return TileSpec(
        title: SP.tilePhase,
        label: SP.sentences(label),
        corePrefix: SP.phasePrefix,
        core: '${cur.number}',
        coreSuffix: SP.phaseOf(s.phaseCount),
        lines: lines,
      );
  }
}

// ---------------------------------------------------------------------------
// Kachel 7: Fragen
// ---------------------------------------------------------------------------

TileSpec questionsSpec(
  BuildContext context,
  List<PracticeQuestion> list,
  OverviewEnv env,
) {
  final CuraColors c = CuraColors.of(context);
  final CuraTypography t = CuraTypography.of(context);
  final QuestionTile q = questionTile(list);
  if (q.isEmpty) {
    return TileSpec(
      title: SP.tileQuestions,
      label: SP.sentences(<String>[SP.tileQuestions, SP.noOpenQuestions]),
      lines: <Widget>[
        Text(SP.noOpenQuestions, style: t.secondary.copyWith(color: c.text2)),
      ],
    );
  }
  // Ab 130 % Schrift nur eine Frage, dafür vollständig.
  final List<PracticeQuestion> shown = env.largeText
      ? q.oldestOpen.take(1).toList()
      : q.oldestOpen;
  return TileSpec(
    title: SP.tileQuestions,
    label: SP.sentences(<String>[
      SP.tileQuestions,
      '${q.openCount}${SP.openSuffix}',
      for (final PracticeQuestion p in shown) p.text,
    ]),
    core: '${q.openCount}',
    coreSuffix: SP.openSuffix,
    lines: <Widget>[
      for (final PracticeQuestion p in shown)
        PreviewText(
          text: p.text,
          style: t.body.copyWith(color: c.text1),
          lines: CuraOverviewDim.questionPreviewLines,
          unlimited: env.largeText,
        ),
    ],
  );
}

// ---------------------------------------------------------------------------
// Kachel 8: Letzte Notiz
// ---------------------------------------------------------------------------

String noteMetaOf(PracticeNote n, OverviewEnv env, {bool spoken = false}) =>
    SP.noteMeta(
      n.authorName ?? SP.unknownAuthor,
      spoken ? env.spokenOf(n.createdAt) : env.dateOf(n.createdAt),
      noteShowsInjury(n, env.activeInjuryId) ? n.injuryLabel : null,
    );

TileSpec noteSpec(
  BuildContext context,
  List<PracticeNote> list,
  OverviewEnv env,
) {
  final CuraColors c = CuraColors.of(context);
  final CuraTypography t = CuraTypography.of(context);
  final PracticeNote? n = latestNote(list);
  if (n == null) {
    return TileSpec(
      title: SP.tileNote,
      label: SP.sentences(<String>[SP.tileNote, SP.noNoteYet]),
      lines: <Widget>[
        Text(SP.noNoteYet, style: t.secondary.copyWith(color: c.text2)),
      ],
    );
  }
  final String meta = noteMetaOf(n, env);
  return TileSpec(
    title: SP.tileNote,
    label: SP.sentences(<String>[
      SP.tileNote,
      n.text,
      noteMetaOf(n, env, spoken: true),
    ]),
    lines: <Widget>[
      PreviewText(
        text: n.text,
        style: t.body.copyWith(color: c.text1),
        lines: CuraOverviewDim.notePreviewLines,
        unlimited: env.largeText,
      ),
      Text(meta, style: t.secondary.copyWith(color: c.text2)),
    ],
  );
}
