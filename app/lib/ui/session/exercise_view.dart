// Übungsbildschirm der Session (Brief E-V3-8, 1.1, 2.1, 3.1): Kopf, Bild,
// Name, Kurzanleitung, Chips, Arbeitsfläche mit „−1“, Hauptknopf-Slot und
// untere Reihe. Reine Darstellung: Ereignisse gehen über Rückrufe an
// `SessionScreen`.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/framework.dart';
import '../../logic/session_machine.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/cura_buttons.dart';
import '../components/cura_icon_button.dart';
import '../components/cura_pressable.dart';
import '../components/info_chip.dart';
import '../components/segment_bar.dart';
import '../exercise_images/patient_exercise_images.dart';
import 'session_format.dart';
import 'work_surface.dart';

/// Gestapelt (Kopf, „−1“, Knopfreihen): unter 360 dp oder ab 130 % Schrift.
bool sessionStacked(BuildContext context) =>
    MediaQuery.sizeOf(context).width < CuraSessionDim.compactBelowWidth ||
    MediaQuery.textScalerOf(context).scale(CuraSize.textScaleUnit) >=
        CuraSessionDim.stackFromScale;

/// Inhalt der Arbeitsfläche für die Übung [index] (Tabelle 2.1, Abschnitt 3.1).
SurfaceContent surfaceContentFor({
  required SessionState state,
  required int index,
  required DateTime now,
  required bool held,
  required bool paused,
}) {
  final SessionItem target = state.targetOf(index);
  final ItemProgress p = state.progress[index];
  final int done = p.setsDone;
  final int total = p.setsTarget;
  final int setNo = done + 1 > total ? total : done + 1;
  if (held) {
    return const SurfaceContent(
      meta: '',
      big: '',
      done: true,
      line1: S.exerciseDoneTitle,
      line1Title: true,
    );
  }
  final bool live = index == state.index;
  final int? remaining = live ? state.remainingMs(now) : null;
  switch (target.kind) {
    case ExerciseKind.reps:
      final String big = '${live ? state.count : 0} / ${target.reps}';
      if (state.phase == SessionPhase.rest && live) {
        return SurfaceContent(
          meta: paused ? S.pausedTitle : S.restTitle,
          big: formatRemaining(remaining ?? 0),
          paused: paused,
          bigDim: paused,
          line1: paused ? S.pausedLine : S.restSetDone(done, total),
          line2: paused ? null : S.restNext(setNo, total),
        );
      }
      final int x = live ? state.count : 0;
      return SurfaceContent(
        meta: paused ? S.pausedTitle : S.counterKind,
        big: big,
        paused: paused,
        bigDim: paused,
        line1: paused
            ? S.pausedLine
            : (x == 0
                  ? S.counterFirstHint
                  : (x >= (target.reps ?? 0) ? S.counterGoal : null)),
      );
    case ExerciseKind.timed:
      final bool resting = state.phase == SessionPhase.rest && live;
      final bool running = !resting && live && state.segmentStartedAt != null;
      final int ms = resting || running
          ? (remaining ?? 0)
          : (target.durationSec ?? 0) * CuraSessionDim.millisPerSecond;
      final bool ten =
          running &&
          (state.tenSecondsCued || ms <= CuraSessionDim.tenSecondsMs);
      if (paused) {
        return SurfaceContent(
          meta: S.pausedTitle,
          big: formatRemaining(ms),
          paused: true,
          bigDim: true,
          line1: S.pausedLine,
        );
      }
      if (resting) {
        return SurfaceContent(
          meta: S.restTitle,
          big: formatRemaining(ms),
          line1: S.restSetDone(done, total),
          line2: S.restNext(setNo, total),
        );
      }
      return SurfaceContent(
        meta: S.timeKind,
        big: formatRemaining(ms),
        bigDim: !running,
        line1: running ? (ten ? S.timerTenLeft : S.timerRunning) : S.timerReady,
        line2: !running && target.reps != null
            ? S.holdRepsPerSet(target.reps!)
            : null,
      );
    case ExerciseKind.setsOnly:
      final bool resting = state.phase == SessionPhase.rest && live;
      if (resting && !paused) {
        return SurfaceContent(
          meta: S.restTitle,
          big: formatRemaining(remaining ?? 0),
          line1: S.restSetDone(done, total),
          line2: S.restNext(setNo, total),
        );
      }
      return SurfaceContent(
        meta: paused ? S.pausedTitle : S.setsKind,
        big: resting ? formatRemaining(remaining ?? 0) : '$done / $total',
        paused: paused,
        bigDim: paused,
        line1: paused ? S.pausedLine : S.setsOnlyHint,
      );
  }
}

class SessionExerciseView extends StatelessWidget {
  const SessionExerciseView({
    super.key,
    required this.state,
    required this.index,
    required this.now,
    required this.exercise,
    required this.name,
    required this.held,
    required this.paused,
    required this.nameFocus,
    required this.resumeFocus,
    required this.surfaceFocus,
    required this.onEvent,
    required this.onClose,
    required this.onPain,
    required this.onContinue,
  });

  final SessionState state;

  /// Angezeigte Übung (während „Übung geschafft“ die gerade erledigte).
  final int index;
  final DateTime now;
  final Exercise? exercise;
  final String name;
  final bool held;
  final bool paused;
  final FocusNode nameFocus;
  final FocusNode resumeFocus;
  final FocusNode surfaceFocus;
  final void Function(SessionEvent event) onEvent;
  final VoidCallback onClose;
  final VoidCallback onPain;
  final VoidCallback onContinue;

  String? _instruction() {
    final Exercise? e = exercise;
    if (e == null) return null;
    final String? s = e.shortInstruction;
    if (s != null && s.trim().isNotEmpty) return s.trim();
    final String d = e.description.trim();
    if (d.isEmpty) return null;
    return d.split('\n').first.trim();
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool stacked = sessionStacked(context);
    final double height = MediaQuery.sizeOf(context).height;
    final double scale = MediaQuery.textScalerOf(context)
        .scale(CuraSize.textScaleUnit);
    // Niedrige Fenster (< 600 dp) lassen den dekorativen Bild-Platzhalter
    // weg (UI-L4-4: Hauptknopf ohne Scrollen); ab 130 % Schrift bleibt er
    // klein, dort scrollt der Inhalt ohnehin.
    final bool lowWindow = height < CuraSessionDim.imageSmallBelowHeight;
    final bool bigText = scale >= CuraSessionDim.stackFromScale;
    final double? imageHeight = bigText
        ? (scale >= CuraSessionDim.imageLargeFromScale
              ? CuraSessionDim.imageHeightLarge
              : CuraSessionDim.imageHeightSmall)
        : (lowWindow
              ? null
              : (height < CuraSessionDim.imageMidBelowHeight
                    ? CuraSessionDim.imageHeightMid
                    : CuraSessionDim.imageHeight));
    final SessionItem target = state.targetOf(index);
    final ItemProgress p = state.progress[index];
    final int total = state.items.length;
    final bool live = index == state.index && !held;
    final SurfaceContent content = surfaceContentFor(
      state: state,
      index: index,
      now: now,
      held: held,
      paused: paused,
    );
    final bool resting = live && state.phase == SessionPhase.rest;
    final ExerciseKind kind = target.kind;
    final bool timedRunning =
        live &&
        !resting &&
        kind == ExerciseKind.timed &&
        state.segmentStartedAt != null;
    final int x = live ? state.count : 0;
    final int goal = target.reps ?? 0;
    final bool canCount =
        live && !paused && !resting && kind == ExerciseKind.reps;

    // Hauptknopf-Slot (Tabelle 2.1, Abschnitt 3.1): genau ein Knopf.
    final Widget main;
    if (held) {
      main = PrimaryButton(label: S.continueNext, onPressed: onContinue);
    } else if (paused) {
      main = PrimaryButton(
        label: S.resume,
        start: true,
        focusNode: resumeFocus,
        onPressed: () => onEvent(SessionEvent.resume),
      );
    } else if (resting) {
      main = Center(
        child: SecondaryButton(
          label: S.restSkip,
          onPressed: () => onEvent(SessionEvent.skipRest),
        ),
      );
    } else if (kind == ExerciseKind.timed && !timedRunning) {
      main = PrimaryButton(
        label: S.timerStart,
        start: true,
        onPressed: () => onEvent(SessionEvent.startTimer),
      );
    } else if (kind == ExerciseKind.timed) {
      main = Center(
        child: SecondaryButton(
          label: S.setDone,
          onPressed: () => onEvent(SessionEvent.setDone),
        ),
      );
    } else if (kind == ExerciseKind.reps) {
      main = PrimaryButton(
        label: S.setDone,
        icon: x >= goal && x >= 1 ? CuraIcons.check : null,
        semanticHint: x == 0 ? S.setDoneNeedsRep : null,
        onPressed: x >= 1 ? () => onEvent(SessionEvent.setDone) : null,
      );
    } else {
      main = PrimaryButton(
        label: S.setDone,
        onPressed: () => onEvent(SessionEvent.setDone),
      );
    }
    final Widget slot = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: CuraSize.primaryButton),
      child: main,
    );

    final bool minusInside = canCount && lowWindow && !bigText;
    final Widget surface = WorkSurface(
      content: content,
      bigInset: minusInside
          ? CuraSessionDim.checkHit +
                CuraSpace.s2 * 2 -
                CuraSessionDim.surfacePadding
          : 0,
      focusNode: surfaceFocus,
      onTap: canCount ? () => onEvent(SessionEvent.tapCount) : null,
      semanticLabel: canCount && !held ? S.counterValue(x, goal) : null,
    );
    final bool showMinus = canCount;
    final Widget minus = _MinusButton(
      enabled: x > 0,
      stacked: stacked && !minusInside,
      onPressed: () => onEvent(SessionEvent.undoCount),
    );
    // Niedrige Fenster (< 600 dp, < 130 %): „−1“ sitzt in der Fläche, damit
    // der Hauptknopf ohne Scrollen im Bild bleibt (UI-L4-4); die Fläche
    // behält in allen Zuständen dieselben Außenmaße.
    final Widget surfaceRow = minusInside
        ? Stack(
            children: <Widget>[
              surface,
              Positioned.fill(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: CuraSpace.s2),
                    child: SizedBox.square(
                      dimension: CuraSessionDim.checkHit,
                      child: minus,
                    ),
                  ),
                ),
              ),
            ],
          )
        : showMinus && !stacked
        ? IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(child: surface),
                const SizedBox(width: CuraSpace.s2),
                SizedBox(width: CuraSessionDim.minusWidth, child: minus),
              ],
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              surface,
              if (showMinus) ...<Widget>[
                const SizedBox(height: CuraSpace.s2),
                minus,
              ],
            ],
          );

    final bool actionsOn = !held;
    final List<Widget> bottom = <Widget>[
      if (!paused)
        SecondaryButton(
          label: S.pause,
          onPressed: actionsOn ? () => onEvent(SessionEvent.pause) : null,
        ),
      SecondaryButton(
        label: S.skipExercise,
        semanticLabel: S.skipExerciseLabel,
        onPressed: actionsOn ? () => onEvent(SessionEvent.skipExercise) : null,
      ),
      SecondaryButton(
        label: S.reportPain,
        onPressed: actionsOn ? onPain : null,
      ),
    ];
    final Widget bottomRow = stacked
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < bottom.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: CuraSpace.s2),
                bottom[i],
              ],
            ],
          )
        : _ButtonRow(
            labels: <String>[
              if (!paused) S.pause,
              S.skipExercise,
              S.reportPain,
            ],
            children: bottom,
          );

    final String? instruction = _instruction();
    final int setNo = p.setsDone + 1 > p.setsTarget
        ? p.setsTarget
        : p.setsDone + 1;
    final List<Widget> chips = <Widget>[
      if (p.variantUsed)
        InfoChip(icon: CuraIcons.heartPulse, label: S.variantChip),
      InfoChip(
        icon: CuraIcons.dumbbell,
        label: S.setOfN(held ? p.setsTarget : setNo, p.setsTarget),
      ),
      if (exercise != null && exercise!.materials.isNotEmpty)
        InfoChip(icon: CuraIcons.swap, label: exercise!.materials.join(', ')),
      if (exercise != null && exercise!.locations.isNotEmpty)
        InfoChip(
          icon: CuraIcons.pin,
          label: exercise!.locations.map(S.locationLabel).join(', '),
        ),
    ];

    final int minutes = totalMinutes(state.activeSecondsAt(now));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Header(
          index: index,
          total: total,
          seconds: state.activeSecondsAt(now),
          minutes: minutes,
          dim: paused,
          stacked: stacked,
          compact: lowWindow && !bigText,
          onClose: onClose,
        ),
        const SizedBox(height: CuraSpace.s2),
        ExcludeSemantics(
          child: SegmentBar(
            count: total,
            filled: state.progress
                .where((ItemProgress e) => e.outcome == ItemOutcome.done)
                .length,
            height: CuraSessionDim.segmentHeight,
          ),
        ),
        if (imageHeight != null) ...<Widget>[
          const SizedBox(height: CuraSpace.s3),
          PatientSessionImage(
            image: exercise == null ? null : titleImageOf(exercise!),
            height: imageHeight,
            fallback: ExcludeSemantics(
              child: SizedBox(
                height: imageHeight,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(CuraRadius.card),
                    border: Border.all(
                      color: c.cardBorder,
                      width: c.highContrast
                          ? CuraSize.controlBorder
                          : CuraSize.hairline,
                    ),
                  ),
                  child: Center(
                    child: CuraIcon(
                      CuraIcons.dumbbell,
                      color: c.text3,
                      size: CuraSessionDim.imageIconSize,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
        SizedBox(height: imageHeight == null ? CuraSpace.s3 : CuraSpace.s4),
        Focus(
          focusNode: nameFocus,
          child: Semantics(
            header: true,
            label: S.exerciseHeading(index + 1, total, name),
            excludeSemantics: true,
            child: Text(name, style: t.title.copyWith(color: c.text1)),
          ),
        ),
        if (instruction != null) ...<Widget>[
          const SizedBox(height: CuraSpace.s2),
          Text(instruction, style: t.body.copyWith(color: c.text1)),
        ],
        const SizedBox(height: CuraSpace.s3),
        Wrap(spacing: CuraSpace.s2, runSpacing: CuraSpace.s2, children: chips),
        const SizedBox(height: CuraSpace.s4),
        surfaceRow,
        const SizedBox(height: CuraSpace.s3),
        slot,
        const SizedBox(height: CuraSpace.s4),
        bottomRow,
        const SizedBox(height: CuraSpace.s4),
      ],
    );
  }
}

class _MinusButton extends StatelessWidget {
  const _MinusButton({
    required this.enabled,
    required this.stacked,
    required this.onPressed,
  });

  final bool enabled;
  final bool stacked;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    if (stacked) {
      return SecondaryButton(
        label: S.counterUndoLabel,
        icon: CuraIcons.minus,
        onPressed: enabled ? onPressed : null,
      );
    }
    final Color ink = enabled ? c.text1 : c.text3;
    return CuraPressable(
      onPressed: enabled ? onPressed : null,
      ringRadius: CuraRadius.control,
      semanticLabel: S.counterUndoLabel,
      builder: (BuildContext context, bool pressed) => DecoratedBox(
        decoration: BoxDecoration(
          color: c.raised,
          borderRadius: BorderRadius.circular(CuraRadius.control),
          border: Border.all(
            color: enabled && !c.highContrast ? c.cardBorder : c.control,
            width: CuraSize.controlBorder,
          ),
        ),
        child: Center(
          child: Text(S.counterUndo, style: t.title.copyWith(color: ink)),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.index,
    required this.total,
    required this.seconds,
    required this.minutes,
    required this.dim,
    required this.stacked,
    required this.compact,
    required this.onClose,
  });

  final int index;
  final int total;
  final int seconds;
  final int minutes;
  final bool dim;
  final bool stacked;

  /// Niedriges Fenster: Titel und Gesamtzeit stehen neben dem Schließen-Knopf.
  final bool compact;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final Widget title = Text(
      S.exerciseOfN(index + 1, total),
      style: t.bodyStrong.copyWith(color: c.text1),
    );
    final Color timeInk = dim ? c.text2 : c.text1;
    final Widget time = Semantics(
      container: true,
      label: S.sessionTotalLabel(minutes),
      excludeSemantics: true,
      child: stacked
          ? Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Text(
                  S.sessionTotalTime,
                  style: t.meta.copyWith(color: c.text2),
                ),
                const SizedBox(width: CuraSpace.s2),
                Text(
                  formatClock(seconds),
                  style: t.sessionTotal.copyWith(color: timeInk),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: stacked
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  S.sessionTotalTime,
                  style: t.meta.copyWith(color: c.text2),
                ),
                Text(
                  formatClock(seconds),
                  style: t.sessionTotal.copyWith(color: timeInk),
                ),
              ],
            ),
    );
    final Widget close = CuraIconButton(
      icon: CuraIcons.close,
      tooltip: S.close,
      onPressed: onClose,
    );
    if (stacked && compact) {
      return Row(
        children: <Widget>[
          close,
          const SizedBox(width: CuraSpace.s2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[title, time],
            ),
          ),
        ],
      );
    }
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              close,
              const SizedBox(width: CuraSpace.s2),
              Expanded(child: title),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: CuraSpace.s2),
            child: time,
          ),
        ],
      );
    }
    return Row(
      children: <Widget>[
        close,
        const SizedBox(width: CuraSpace.s2),
        Expanded(child: title),
        time,
      ],
    );
  }
}

/// Untere Dreierreihe: ein Wort bricht nie mitten im Wort. Jeder Knopf
/// bekommt mindestens die Breite seines längsten Wortes (plus Innenrand), der
/// Rest wird gleich verteilt; reicht die Breite nicht, stehen die Knöpfe
/// untereinander.
class _ButtonRow extends StatelessWidget {
  const _ButtonRow({required this.labels, required this.children});

  final List<String> labels;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final CuraTypography t = CuraTypography.of(context);
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final TextDirection dir = Directionality.of(context);
    double word(String label) {
      double widest = 0;
      for (final String w in label.split(' ')) {
        final TextPainter p = TextPainter(
          text: TextSpan(text: w, style: t.button),
          textDirection: dir,
          textScaler: scaler,
        )..layout();
        if (p.width > widest) widest = p.width;
        p.dispose();
      }
      return widest + CuraDim.buttonPaddingH * 2;
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final List<double> least = <double>[
          for (final String l in labels) word(l),
        ];
        final double gaps = CuraSpace.s2 * (labels.length - 1);
        final double spare =
            box.maxWidth -
            gaps -
            least.fold<double>(0, (double a, double b) => a + b);
        if (spare < 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < children.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: CuraSpace.s2),
                children[i],
              ],
            ],
          );
        }
        final double extra = spare / labels.length;
        // Alle Knöpfe der Zeile sind gleich hoch (auch wenn einer umbricht).
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < children.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: CuraSpace.s2),
                SizedBox(width: least[i] + extra, child: children[i]),
              ],
            ],
          ),
        );
      },
    );
  }
}
