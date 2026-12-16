// Abschluss als Vollbild (Brief v3 7.8, Ergänzung 4, Abschnitt 8; Mockup
// `v4d-abschluss`): Manny, „Geschafft“, „Trainingstag 3 · Woche 5“, die
// Zahlenzeile (Zeit nur bei geführter Session, sonst zwei gleich breite
// Zellen), die Belohnungskarte, „Weiter zum Check-up“ und „Später“. Beide
// Wege (Ende der Session, „Fertig für heute“) öffnen denselben Abschluss. Das
// X wirkt wie „Später“. Der Titel bleibt auch bei „1 von 3“ „Geschafft“.
//
// Der Abschluss ändert selbst nichts außer über [BackendSession.postponeCheckup]
// („Später“); der Check-up entsteht im Sheet. Statisch (keine Animation).
import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/abschluss_view.dart';
import '../../logic/session_checkup_draft.dart';
import '../../state/backend_session.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../theme/tokens.dart' show TypeScale;
import '../checkup/checkup_sheet.dart';
import '../components/cura_buttons.dart';
import '../components/cura_card.dart';
import '../components/cura_icon_button.dart';
import '../components/manny.dart';
import '../components/scoreboard.dart';
import '../components/screen_frame.dart';
import '../components/segment_bar.dart';
import '../components/word_fit.dart';
import '../path/schedule/day_box.dart' show rewardFieldOf;
import '../routes/cura_fullscreen_route.dart';

/// Wie der Abschluss endete.
enum AbschlussExit {
  /// Der Check-up wurde gespeichert.
  checkupSaved,

  /// „Später“ (oder X): der Eintrag steht bis Tagesende auf Heute.
  later,
}

class AbschlussScreen extends StatefulWidget {
  const AbschlussScreen({super.key, required this.session});

  final BackendSession session;

  static Route<AbschlussExit> route(
    BuildContext context,
    BackendSession session,
  ) => CuraFullscreenRoute<AbschlussExit>(
    context: context,
    routeLabel: S.abschlussRouteLabel,
    builder: (BuildContext context) => AbschlussScreen(session: session),
  );

  @override
  State<AbschlussScreen> createState() => _AbschlussScreenState();
}

class _AbschlussScreenState extends State<AbschlussScreen> {
  late final AbschlussView? _view = widget.session.abschluss();
  final CheckupDraftBox _box = CheckupDraftBox();
  final FocusNode _titleFocus = FocusNode(debugLabel: 'Abschluss-Titel');
  final FocusNode _checkupFocus = FocusNode(debugLabel: 'Abschluss-Check-up');
  bool _busy = false;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) return;
      _titleFocus.requestFocus();
      final AbschlussView? v = _view;
      if (v != null) {
        SemanticsService.sendAnnouncement(
          View.of(context),
          S.abschlussAnnouncement(S.cuSubtitle(v.unitName, v.week)),
          Directionality.of(context),
        );
      }
    });
  }

  @override
  void dispose() {
    _titleFocus.dispose();
    _checkupFocus.dispose();
    super.dispose();
  }

  String _nameOf(CheckupBlock b) {
    final String? fromFramework = widget.session.framework
        ?.exerciseById(b.exerciseId)
        ?.name;
    return fromFramework ?? b.exerciseName ?? '';
  }

  void _close(AbschlussExit exit) {
    if (_closed || !mounted) return;
    _closed = true;
    Navigator.of(context).pop(exit);
  }

  /// „Später“, X und Zurück: der Check-up bleibt bis Tagesende auf Heute.
  Future<void> _later() async {
    if (_busy || _closed) return;
    setState(() => _busy = true);
    try {
      await widget.session.postponeCheckup();
    } on Object catch (e) {
      debugPrint('Später nicht gesetzt: ${e.runtimeType}');
    }
    _close(AbschlussExit.later);
  }

  Future<void> _openCheckup() async {
    if (_busy || _closed) return;
    final CheckupExit? exit = await Navigator.of(context).push<CheckupExit>(
      CheckupSheet.route(
        context,
        session: widget.session,
        box: _box,
        view: _view,
        nameOf: _nameOf,
      ),
    );
    if (!mounted) return;
    switch (exit) {
      case CheckupExit.saved:
        _close(AbschlussExit.checkupSaved);
      case CheckupExit.later:
        _close(AbschlussExit.later);
      case null:
        _checkupFocus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final AbschlussView? v = _view;
    final Size size = MediaQuery.sizeOf(context);
    final double scale = MediaQuery.textScalerOf(context)
        .scale(CuraSize.textScaleUnit);
    final bool fixed =
        size.height >= CuraCheckupDim.footerFixedMinHeight &&
        scale < CuraCheckupDim.stackFromScale;
    final Widget buttons = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PrimaryButton(
          label: S.toCheckup,
          focusNode: _checkupFocus,
          onPressed: _busy ? null : () => unawaited(_openCheckup()),
        ),
        const SizedBox(height: CuraSpace.s2),
        CuraTextButton(
          label: S.later,
          onPressed: _busy ? null : () => unawaited(_later()),
        ),
      ],
    );
    final Widget content = v == null
        ? const SizedBox.shrink()
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Center(
                child: MannyIllustration(
                  height: CuraCheckupDim.mannyHeight,
                  pose: MannyPose.feiernd,
                  excludeSemantics: true,
                ),
              ),
              const SizedBox(height: CuraSpace.s4),
              Focus(
                focusNode: _titleFocus,
                child: Semantics(
                  header: true,
                  // Die Zahl wächst nur bis 130 % mit (Brief 8).
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: textScalerFor(
                        TypeScale.resultNumber,
                        MediaQuery.textScalerOf(context),
                      ),
                    ),
                    child: Text(
                      S.doneTitle,
                      textAlign: TextAlign.center,
                      style: t.resultNumber.copyWith(color: c.text1),
                    ),
                  ),
                ),
              ),
              Text(
                S.cuSubtitle(v.unitName, v.week),
                textAlign: TextAlign.center,
                style: t.body.copyWith(color: c.text2),
              ),
              const SizedBox(height: CuraSpace.s5),
              AbschlussNumbers(view: v),
              const SizedBox(height: CuraSpace.s3),
              _RewardCard(view: v),
              const SizedBox(height: CuraSpace.s4),
              if (!fixed) buttons,
            ],
          );
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) unawaited(_later());
      },
      child: ScreenFrame(
        child: SafeArea(
          child: Column(
            children: <Widget>[
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(
                    right: CuraSpace.s2,
                    top: CuraSpace.s2,
                  ),
                  child: CuraIconButton(
                    icon: CuraIcons.close,
                    tooltip: S.close,
                    onPressed: _busy ? null : () => unawaited(_later()),
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: CuraSpace.pageMargin,
                  ),
                  child: content,
                ),
              ),
              if (fixed && v != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    CuraSpace.pageMargin,
                    CuraSpace.s2,
                    CuraSpace.pageMargin,
                    CuraSpace.s4,
                  ),
                  child: buttons,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Zahlenzeile: drei Zellen (Zeit, Übungen, Streak) bzw. zwei gleich breite
/// ohne Zeit; ab 160 % Schrift untereinander.
class AbschlussNumbers extends StatelessWidget {
  const AbschlussNumbers({super.key, required this.view});

  final AbschlussView view;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final bool compact =
        MediaQuery.sizeOf(context).width < kBoardCompactBelowWidth;
    final double scale = MediaQuery.textScalerOf(context)
        .scale(CuraSize.textScaleUnit);
    final int? minutes = view.minutes;
    final List<Widget> cells = <Widget>[
      if (minutes != null)
        StatCell(
          label: S.statTime,
          value: minutes.toString(),
          unit: S.unitMin,
          semanticLabel: S.statTimeLabel(minutes),
          onCard: true,
          compact: compact,
        ),
      StatCell(
        label: S.statExercises,
        value: view.doneCount.toString(),
        unit: S.ofN(view.totalCount),
        semanticLabel: S.statExercisesLabel(view.doneCount, view.totalCount),
        onCard: true,
        compact: compact,
      ),
      StatCell(
        label: S.statStreak,
        value: view.streakDays.toString(),
        unit: view.streakDays == 1 ? S.unitDay : S.unitDays,
        semanticLabel: S.streakLabel(
          view.streakDays == 1 ? S.dayOne : S.dayMany(view.streakDays),
        ),
        onCard: true,
        compact: compact,
      ),
    ];
    final Widget divider = ColoredBox(color: c.hair);
    final CuraTypography t = CuraTypography.of(context);
    final String streakUnit = view.streakDays == 1 ? S.unitDay : S.unitDays;
    final List<(String, String, String)> specs = <(String, String, String)>[
      if (minutes != null) (S.statTime, minutes.toString(), S.unitMin),
      (S.statExercises, view.doneCount.toString(), S.ofN(view.totalCount)),
      (S.statStreak, view.streakDays.toString(), streakUnit),
    ];
    // Zellen nebeneinander nur, wenn kein Wort bricht (Label und Einheit
    // neben der Zahl); sonst gestapelt.
    bool sideBySide(double width) {
      final TextStyle number = compact ? t.boardNumberCompact : t.boardNumber;
      final TextScaler numberScaler = textScalerFor(
        TypeScale.boardNumber,
        MediaQuery.textScalerOf(context),
      );
      final double cell =
          (width -
              (specs.length - 1) * (CuraSize.hairline + 2 * CuraSpace.s3)) /
          specs.length;
      for (final (String, String, String) sp in specs) {
        if (!wordsFit(context, sp.$1, t.meta, cell)) return false;
        final TextPainter painter = TextPainter(
          text: TextSpan(text: sp.$2, style: number),
          textDirection: TextDirection.ltr,
          textScaler: numberScaler,
        )..layout();
        final double valueWidth = painter.width;
        painter.dispose();
        if (!wordsFit(
          context,
          sp.$3,
          t.statUnit,
          cell - valueWidth - CuraSpace.s1,
        )) {
          return false;
        }
      }
      return true;
    }

    return CuraCard(
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) =>
            scale >= CuraCheckupDim.cellsStackFromScale ||
                !sideBySide(box.maxWidth)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (int i = 0; i < cells.length; i++) ...<Widget>[
                    if (i > 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: CuraSpace.s3,
                        ),
                        child: SizedBox(
                          height: CuraSize.hairline,
                          child: divider,
                        ),
                      ),
                    cells[i],
                  ],
                ],
              )
            : IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (int i = 0; i < cells.length; i++) ...<Widget>[
                      if (i > 0)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: CuraSpace.s3,
                          ),
                          child: SizedBox(
                            width: CuraSize.hairline,
                            child: divider,
                          ),
                        ),
                      Expanded(child: cells[i]),
                    ],
                  ],
                ),
              ),
      ),
    );
  }
}

/// Belohnungskarte (E-V3-2): Wochenziel mit „Als Nächstes“, „Wochenziel
/// geschafft“ mit Stern, „Phase N geschafft“ bzw. „Return to Sport
/// geschafft“ mit Pokal.
class _RewardCard extends StatelessWidget {
  const _RewardCard({required this.view});

  final AbschlussView view;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final (
      String title,
      String? line,
      CuraIconData? symbol,
    ) = switch (view.reward) {
      AbschlussReward.weekProgress => (
        S.weekGoalCount(view.weekDone, view.weekTotal),
        null,
        null,
      ),
      AbschlussReward.weekGoal => (
        S.weekGoalDone,
        S.weekGoalLine(view.weekDone, view.weekTotal),
        CuraIcons.star,
      ),
      AbschlussReward.phaseDone => (
        S.phaseDone(view.phase ?? 0),
        null,
        CuraIcons.trophy,
      ),
      AbschlussReward.returnToSport => (S.bossDone, null, CuraIcons.trophy),
    };
    final bool bar =
        view.reward == AbschlussReward.weekProgress ||
        view.reward == AbschlussReward.weekGoal;
    final String? next = view.nextName == null
        ? null
        : S.nextUnit(view.nextName!);
    final Widget texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(title, style: t.heading.copyWith(color: c.text1)),
        if (line != null)
          Text(line, style: t.secondary.copyWith(color: c.text2)),
        if (bar) ...<Widget>[
          const SizedBox(height: CuraSpace.s2),
          SegmentBar(count: view.weekTotal, filled: view.weekDone),
        ],
        if (next != null) ...<Widget>[
          const SizedBox(height: CuraSpace.s2),
          Text(next, style: t.secondary.copyWith(color: c.text2)),
        ],
      ],
    );
    final String label = <String>[title, ?line, ?next].join('. ');
    return Semantics(
      container: true,
      label: label,
      excludeSemantics: true,
      child: CuraCard(
        child: symbol == null
            ? texts
            : Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  SizedBox.square(
                    dimension: CuraCheckupDim.rewardField,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: rewardFieldOf(c),
                        borderRadius: BorderRadius.circular(CuraRadius.control),
                        border: c.isDark
                            ? Border.all(
                                color: c.cardBorder,
                                width: CuraSize.hairline,
                              )
                            : null,
                      ),
                      child: Center(
                        child: CuraIcon(symbol, color: c.reward, filled: true),
                      ),
                    ),
                  ),
                  const SizedBox(width: CuraSpace.s3),
                  Expanded(child: texts),
                ],
              ),
      ),
    );
  }
}
