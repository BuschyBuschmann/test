// Abschnitt „Timer“ bzw. „Mitzählen“ im Übungsdetail (TR-3.1; Brief E-V3-8,
// Abschnitt 10; Plan F2-5d). Nur für die gezeigte Übung, ohne Session: Der
// Stand lebt nur, solange das Sheet offen ist, und es wird nichts
// geschrieben (kein Haken, kein Streak, kein Wochenziel). Bausteine der
// Session: `WorkSurface` (kompakt), `formatRemaining`, Cues und Ansagen.
//
// Die Anzeige leitet alles aus dem Zustand und der Uhr der App ab; der
// Sekundentakt löst nur Neuzeichnen, Signale und Ansagen aus. Hintergrund und
// Sperre halten den Timer an („Pausiert“, wie Brief 3.1).
import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../../l10n/strings_de.dart';
import '../../../logic/clock.dart';
import '../../../logic/detail_timer.dart';
import '../../../logic/session_cues.dart';
import '../../../state/app_scope.dart';
import '../../../state/session_scope.dart';
import '../../../theme/cura_colors.dart';
import '../../../theme/cura_component_metrics.dart';
import '../../../theme/cura_icons.dart';
import '../../../theme/cura_metrics.dart';
import '../../../theme/cura_typography.dart';
import '../../components/cura_buttons.dart';
import '../../session/exercise_view.dart' show sessionStacked;
import '../../session/session_format.dart';
import '../../session/work_surface.dart';

class DetailTimerSection extends StatefulWidget {
  const DetailTimerSection({super.key, required this.goal});

  final DetailGoal goal;

  @override
  State<DetailTimerSection> createState() => _DetailTimerSectionState();
}

class _DetailTimerSectionState extends State<DetailTimerSection> {
  final FocusNode _surfaceFocus = FocusNode(debugLabel: 'Detail-Fläche');
  final FocusNode _resumeFocus = FocusNode(debugLabel: 'Detail-Fortsetzen');
  final FocusNode _startFocus = FocusNode(debugLabel: 'Detail-Start');
  final FocusNode _againFocus = FocusNode(debugLabel: 'Detail-Nochmal');
  final FocusNode _pauseFocus = FocusNode(debugLabel: 'Detail-Pause');
  late DetailTimer _timer = DetailTimer.ready(widget.goal.seconds);
  late DetailCounter _counter = DetailCounter(goal: widget.goal.reps);
  Timer? _ticker;
  AppLifecycleListener? _lifecycle;
  late Clock _clock;
  SessionCues? _cues;

  bool get _isTimer => widget.goal.kind == DetailKind.timer;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: _toBackground,
      onPause: _toBackground,
      onResume: _toForeground,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clock = AppScope.of(context).clock;
    _cues = SessionScope.read(context)?.cues;
  }

  @override
  void didUpdateWidget(DetailTimerSection old) {
    super.didUpdateWidget(old);
    if (old.goal != widget.goal) {
      _timer = DetailTimer.ready(widget.goal.seconds);
      _counter = DetailCounter(goal: widget.goal.reps);
      _syncTicker();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _lifecycle?.dispose();
    _surfaceFocus.dispose();
    _pauseFocus.dispose();
    _startFocus.dispose();
    _againFocus.dispose();
    _resumeFocus.dispose();
    super.dispose();
  }

  // --- Takt, Hintergrund -----------------------------------------------------

  void _announce(String text) {
    if (!mounted) return;
    SemanticsService.sendAnnouncement(
      View.of(context),
      text,
      Directionality.of(context),
    );
  }

  /// Rechnet den Timer bis jetzt: Ablauf, Signale und Ansagen je einmal.
  void _settle() {
    if (!_isTimer) return;
    final DetailTick r = _timer.tick(_clock());
    if (identical(r.timer, _timer)) return;
    _timer = r.timer;
    for (final SessionCue cue in r.cues) {
      _cues?.emit(cue);
      if (cue == SessionCue.timerEnd) _focusAfter(_againFocus);
      _announce(switch (cue) {
        SessionCue.tenSecondsLeft => S.timerTenLeftAnn,
        SessionCue.timerEnd => S.timerEnded,
        SessionCue.exerciseDone => S.annDone,
      });
    }
  }

  /// Der Sekundentakt läuft nur, solange der Timer läuft.
  void _syncTicker() {
    final bool running = _isTimer && _timer.phase == DetailTimerPhase.running;
    if (running && _ticker == null) {
      _ticker = Timer.periodic(CuraSessionDim.tick, (Timer _) => _onTick());
    } else if (!running) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  void _onTick() {
    if (!mounted) return;
    setState(_settle);
    _syncTicker();
  }

  void _toBackground() {
    if (!mounted || !_isTimer) return;
    setState(() {
      _settle();
      _timer = _timer.pause(_clock());
    });
    _syncTicker();
  }

  void _toForeground() {
    if (!mounted || !_isTimer) return;
    if (_timer.phase != DetailTimerPhase.paused) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _resumeFocus.requestFocus();
    });
    _announce(S.annPaused);
  }

  // --- Aktionen ---------------------------------------------------------------

  void _start() {
    setState(() => _timer = _timer.start(_clock()));
    _syncTicker();
    _announce(S.timerRunningAnn);
    _focusAfter(_pauseFocus);
  }

  /// Fokus auf einen sichtbar bedienbaren Knopf, der nach dem Wechsel steht.
  void _focusAfter(FocusNode node) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) node.requestFocus();
    });
  }

  void _pause() {
    setState(() {
      _settle();
      _timer = _timer.pause(_clock());
    });
    _syncTicker();
    if (_timer.phase == DetailTimerPhase.paused) {
      _announce(S.annPaused);
      _focusAfter(_resumeFocus);
    }
  }

  void _resume() {
    setState(() => _timer = _timer.resume(_clock()));
    _syncTicker();
    _announce(S.annResumed);
    _focusAfter(_pauseFocus);
  }

  void _reset() {
    setState(() {
      _timer = _timer.reset();
      _counter = _counter.reset();
    });
    _syncTicker();
    if (_isTimer) _focusAfter(_startFocus);
  }

  void _plus() {
    final bool reached = _counter.goalReached;
    setState(() => _counter = _counter.plus());
    if (!reached && _counter.goalReached) _announce(S.annGoal);
  }

  void _minus() => setState(() => _counter = _counter.minus());

  // --- Inhalt -----------------------------------------------------------------

  SurfaceContent _content(DetailTimer timer, DateTime now) {
    if (!_isTimer) {
      final int x = _counter.count;
      return SurfaceContent(
        meta: S.counterKind,
        big: '$x / ${_counter.goal}',
        line1: _counter.goalReached ? S.counterGoal : null,
      );
    }
    final String big = formatRemaining(timer.remainingMs(now));
    switch (timer.phase) {
      case DetailTimerPhase.ready:
        return SurfaceContent(
          meta: S.timeKind,
          big: big,
          bigDim: true,
          line1: S.timerReady,
        );
      case DetailTimerPhase.running:
        return SurfaceContent(
          meta: S.timeKind,
          big: big,
          line1: timer.tenLeft(now) ? S.timerTenLeft : S.timerRunning,
        );
      case DetailTimerPhase.paused:
        return SurfaceContent(
          meta: S.pausedTitle,
          big: big,
          paused: true,
          bigDim: true,
        );
      case DetailTimerPhase.ended:
        return SurfaceContent(meta: S.timeKind, big: big, line1: S.timerEnded);
    }
  }

  Widget _buttons(BuildContext context, DetailTimer timer) {
    final bool stacked = sessionStacked(context);
    final Widget reset = CuraTextButton(
      label: S.detailReset,
      onPressed: _reset,
    );
    final Widget main;
    final bool withReset;
    if (!_isTimer) {
      withReset = true;
      main = SecondaryButton(
        label: stacked ? S.counterUndoLabel : S.counterUndo,
        semanticLabel: S.counterUndoLabel,
        icon: stacked ? CuraIcons.minus : null,
        quietWhenDisabled: true,
        onPressed: _counter.count > 0 ? _minus : null,
      );
    } else {
      switch (timer.phase) {
        case DetailTimerPhase.ready:
          withReset = false;
          main = PrimaryButton(
            label: S.timerStart,
            focusNode: _startFocus,
            icon: CuraIcons.play,
            compact: true,
            onPressed: _start,
          );
        case DetailTimerPhase.running:
          withReset = true;
          main = SecondaryButton(
            label: S.pause,
            focusNode: _pauseFocus,
            onPressed: _pause,
          );
        case DetailTimerPhase.paused:
          withReset = true;
          main = PrimaryButton(
            label: S.resume,
            compact: true,
            focusNode: _resumeFocus,
            onPressed: _resume,
          );
        case DetailTimerPhase.ended:
          withReset = false;
          main = PrimaryButton(
            label: S.detailAgain,
            focusNode: _againFocus,
            compact: true,
            onPressed: _start,
          );
      }
    }
    if (!withReset) return main;
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          main,
          const SizedBox(height: CuraSpace.s2),
          reset,
        ],
      );
    }
    // Kein `IntrinsicHeight`: der Primärknopf misst über einen `LayoutBuilder`.
    return Row(
      children: <Widget>[
        Expanded(child: main),
        const SizedBox(width: CuraSpace.s2),
        Expanded(child: reset),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final DateTime now = _clock();
    final DetailTimer timer = _isTimer ? _timer.tick(now).timer : _timer;
    final SurfaceContent content = _content(timer, now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            _isTimer ? S.detailTimer : S.detailCount,
            style: t.heading.copyWith(color: c.text1),
          ),
        ),
        const SizedBox(height: CuraSpace.s2),
        WorkSurface(
          compact: true,
          content: content,
          focusNode: _surfaceFocus,
          onTap: _isTimer ? null : _plus,
          semanticLabel: _isTimer
              ? null
              : S.counterValue(_counter.count, _counter.goal),
        ),
        const SizedBox(height: CuraSpace.s2),
        _buttons(context, timer),
        const SizedBox(height: CuraSpace.s2),
        Text(S.detailNotSaved, style: t.secondary.copyWith(color: c.text2)),
        const SizedBox(height: CuraSpace.s4),
      ],
    );
  }
}
