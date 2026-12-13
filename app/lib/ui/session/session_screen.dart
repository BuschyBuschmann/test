// Vollbild der geführten Session (Plan F2-5, Brief E-V3-8): Packliste,
// Übungsbildschirm, Satzpause, Pausiert, „Training beenden?“ und „Schmerz
// melden“. Ohne Leiste auf `page`. Der Zustand liegt in der `BackendSession`
// (`SessionState`); hier stehen nur die Darstellung, der Sekundentakt, die
// Ansagen und die Halte-Zeit von „Übung geschafft“ (1,2 s, rein
// oberflächlich: die Maschine geht sofort zur nächsten Übung).
import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/framework.dart';
import '../../logic/packing_list.dart';
import '../../logic/session_machine.dart';
import '../../state/backend_session.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../components/cura_snackbar.dart';
import '../components/screen_frame.dart';
import '../routes/cura_fullscreen_route.dart';
import 'exercise_view.dart';
import 'packing_view.dart';
import 'session_dialogs.dart';
import 'session_format.dart';

/// Wie die Session geschlossen wurde.
enum SessionExit {
  /// „Beenden“ (E2): kein Abschluss.
  ended,

  /// Alle Übungen erledigt oder übersprungen: Weg zum Abschluss.
  finished,
}

class SessionScreen extends StatefulWidget {
  const SessionScreen({super.key, required this.session});

  final BackendSession session;

  static Route<SessionExit> route(
    BuildContext context,
    BackendSession session,
  ) => CuraFullscreenRoute<SessionExit>(
    context: context,
    routeLabel: S.sessionRouteLabel,
    builder: (BuildContext context) => SessionScreen(session: session),
  );

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen> {
  BackendSession get _s => widget.session;

  final SnackbarController _snack = SnackbarController();
  final FocusNode _nameFocus = FocusNode(debugLabel: 'Session-Name');
  final FocusNode _titleFocus = FocusNode(debugLabel: 'Packliste-Titel');
  final FocusNode _resumeFocus = FocusNode(debugLabel: 'Session-Fortsetzen');
  final FocusNode _surfaceFocus = FocusNode(debugLabel: 'Session-Fläche');
  final ScrollController _scroll = ScrollController();
  final ValueNotifier<double> _snackHeight = ValueNotifier<double>(0);

  SessionState? _last;
  Timer? _ticker;
  Timer? _holdTimer;
  AppLifecycleListener? _lifecycle;

  /// Index der Übung, die gerade „Übung geschafft“ zeigt.
  int? _hold;

  /// Dialog oder Sheet offen: die Pause dahinter bleibt unsichtbar.
  bool _overlay = false;
  bool _suppress = false;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _last = _s.guided;
    _s.addListener(_onSession);
    _ticker = Timer.periodic(CuraSessionDim.tick, _onTick);
    _lifecycle = AppLifecycleListener(
      onHide: _toBackground,
      onPause: _toBackground,
      onResume: _toForeground,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final SessionState? g = _s.guided;
      if (g == null) return;
      if (g.painPrompt) {
        unawaited(_openPain(alreadyReported: true));
      } else if (g.isPaused) {
        _resumeFocus.requestFocus();
      } else {
        _focusTop();
      }
    });
  }

  @override
  void dispose() {
    _s.removeListener(_onSession);
    _ticker?.cancel();
    _holdTimer?.cancel();
    _lifecycle?.dispose();
    _snack.dispose();
    _nameFocus.dispose();
    _titleFocus.dispose();
    _resumeFocus.dispose();
    _surfaceFocus.dispose();
    _scroll.dispose();
    _snackHeight.dispose();
    super.dispose();
  }

  // --- Namen --------------------------------------------------------------

  Exercise? _exerciseOf(SessionItem item) =>
      _s.framework?.exerciseById(item.exerciseId);

  String _nameOfItem(SessionItem item) =>
      _exerciseOf(item)?.name ?? item.exerciseName ?? '';

  String _nameOfPlanItem(String itemId) {
    final SessionState? g = _s.guided;
    if (g == null) return '';
    for (final SessionItem i in g.items) {
      if (i.itemId == itemId) return _nameOfItem(i);
    }
    return '';
  }

  // --- Takt, Hintergrund -----------------------------------------------------

  void _onTick(Timer timer) {
    if (!mounted || _closing) return;
    final SessionState? g = _s.guided;
    if (g == null) return;
    final bool running =
        (g.phase == SessionPhase.exercise || g.phase == SessionPhase.rest) &&
        !g.isPaused;
    if (running) unawaited(_s.sessionEvent(SessionEvent.tick));
    setState(() {});
  }

  void _toBackground() {
    final SessionState? g = _s.guided;
    if (_closing || g == null || g.isPaused) return;
    if (g.phase != SessionPhase.exercise && g.phase != SessionPhase.rest) {
      return;
    }
    _suppress = true;
    unawaited(
      _s.sessionEvent(SessionEvent.pause).whenComplete(() => _suppress = false),
    );
  }

  void _toForeground() {
    final SessionState? g = _s.guided;
    if (!mounted || g == null || !g.isPaused || g.painPrompt) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _resumeFocus.requestFocus();
    });
    _announce(<String>[S.annPaused]);
  }

  // --- Zustandswechsel ------------------------------------------------------

  void _announce(List<String> texts) {
    if (texts.isEmpty || !mounted) return;
    SemanticsService.sendAnnouncement(
      View.of(context),
      texts.join('. '),
      Directionality.of(context),
    );
  }

  void _focusTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_scroll.hasClients) _scroll.jumpTo(0);
      final SessionState? g = _s.guided;
      if (g == null) return;
      (g.phase == SessionPhase.packing ? _titleFocus : _nameFocus)
          .requestFocus();
    });
  }

  void _onSession() {
    final SessionState? before = _last;
    final SessionState? now = _s.guided;
    _last = now;
    if (_closing || !mounted) return;
    if (now == null) {
      _close(SessionExit.ended);
      return;
    }
    if (before != null) {
      final SessionChange change = sessionChange(
        before,
        now,
        _s.clock(),
        _nameOfItem,
      );
      if (!_suppress) _announce(change.announcements);
      if (change.snack != null) {
        _snack.show(CuraSnackbarMessage(text: change.snack!));
      }
      if (before.phase != SessionPhase.packing &&
          before.progress[before.index].outcome != ItemOutcome.done &&
          now.progress[before.index].outcome == ItemOutcome.done) {
        _startHold(before.index);
      }
      if (before.index != now.index || before.phase == SessionPhase.packing) {
        _focusTop();
      }
      if (before.isPaused && !now.isPaused && !now.painPrompt) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _surfaceFocus.requestFocus();
        });
      }
    }
    if (now.phase == SessionPhase.finished && _hold == null) {
      _close(SessionExit.finished);
      return;
    }
    setState(() {});
  }

  void _startHold(int index) {
    _hold = index;
    _holdTimer?.cancel();
    _holdTimer = Timer(CuraSessionDim.doneHold, _endHold);
  }

  void _endHold() {
    _holdTimer?.cancel();
    _holdTimer = null;
    if (!mounted || _hold == null) return;
    final SessionState? g = _s.guided;
    setState(() => _hold = null);
    if (g != null && g.phase == SessionPhase.finished) {
      _close(SessionExit.finished);
    } else {
      _focusTop();
    }
  }

  void _close(SessionExit exit) {
    if (_closing) return;
    _closing = true;
    if (mounted) Navigator.of(context).pop(exit);
  }

  Future<void> _send(SessionEvent e) async {
    if (_closing) return;
    await _s.sessionEvent(e);
  }

  // --- Beenden --------------------------------------------------------------

  Future<void> _requestEnd() async {
    if (_overlay || _closing || _hold != null) return;
    final SessionState? g = _s.guided;
    if (g == null) {
      _close(SessionExit.ended);
      return;
    }
    final bool weHold =
        g.phase != SessionPhase.packing && !g.isPaused && !g.painPrompt;
    setState(() => _overlay = true);
    if (weHold) {
      _suppress = true;
      await _s.sessionEvent(SessionEvent.pause);
      _suppress = false;
    }
    if (!mounted) return;
    final bool end = await showEndDialog(context, anyDone: g.doneCount > 0);
    if (!mounted) return;
    if (end) {
      _closing = true;
      await _s.endSession();
      if (mounted) Navigator.of(context).pop(SessionExit.ended);
      return;
    }
    if (weHold) {
      _suppress = true;
      await _s.sessionEvent(SessionEvent.resume);
      _suppress = false;
    }
    if (!mounted) return;
    setState(() => _overlay = false);
    _focusTop();
  }

  // --- Schmerz melden -------------------------------------------------------

  Future<void> _openPain({bool alreadyReported = false}) async {
    if (_overlay || _closing) return;
    setState(() => _overlay = true);
    if (!alreadyReported) {
      await _s.sessionEvent(SessionEvent.reportPain);
    }
    final SessionState? g = _s.guided;
    if (!mounted || g == null) return;
    final bool hasVariant =
        g.currentItem.variant != null && !g.currentProgress.variantUsed;
    final SessionEvent? choice = await Navigator.of(context)
        .push<SessionEvent>(painSheetRoute(context, hasVariant: hasVariant));
    if (!mounted) return;
    await _s.sessionEvent(choice ?? SessionEvent.dismissPain);
    if (!mounted) return;
    setState(() => _overlay = false);
  }

  // --- Packliste ------------------------------------------------------------

  Future<void> _swap(PackingEntry entry) async {
    final SessionState? g = _s.guided;
    if (g == null) return;
    String? id;
    if (entry.itemIds.length == 1) {
      id = entry.itemIds.first;
    } else {
      id = await Navigator.of(context).push<String>(
        swapChoiceRoute(
          context,
          state: g,
          itemIds: entry.itemIds,
          nameOf: _nameOfPlanItem,
          hasCandidate: (String i) => _s.packingSwapTargetFor(i) != null,
        ),
      );
    }
    if (id == null || !mounted) return;
    final String old = _nameOfPlanItem(id);
    final PlanEdit edit = _s.swapPackingItem(id);
    if (edit.write != PlanWrite.applied) return;
    final SessionState? after = _s.guided;
    String fresh = '';
    if (after != null) {
      for (final SessionItem i in after.items) {
        if (i.itemId == edit.itemId) fresh = _nameOfItem(i);
      }
    }
    final String text = S.packSwapped(fresh, old);
    _snack.show(CuraSnackbarMessage(text: text));
    _announce(<String>[text]);
    _focusTop();
  }

  // --- Bau -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final SessionState? g = _s.guided;
    final Widget body;
    if (g == null) {
      body = const SizedBox.shrink();
    } else if (g.phase == SessionPhase.packing) {
      body = PackingView(
        state: g,
        entries: _s.packingEntries(),
        nameOf: _nameOfPlanItem,
        hasCandidate: (String i) => _s.packingSwapTargetFor(i) != null,
        titleFocus: _titleFocus,
        onToggle: (PackingEntry e) =>
            unawaited(_send(SessionEvent.togglePacked(e.key))),
        onSwap: (PackingEntry e) => unawaited(_swap(e)),
        onStart: () => unawaited(_send(SessionEvent.start)),
        onClose: () => unawaited(_requestEnd()),
      );
    } else {
      final int last = g.items.length - 1;
      final int index = _hold ?? (g.index > last ? last : g.index);
      final SessionItem target = g.targetOf(index);
      body = SessionExerciseView(
        state: g,
        index: index,
        now: _s.clock(),
        exercise: _exerciseOf(target),
        name: _nameOfItem(target),
        held: _hold != null,
        paused: g.isPaused && !g.painPrompt && !_overlay,
        nameFocus: _nameFocus,
        resumeFocus: _resumeFocus,
        surfaceFocus: _surfaceFocus,
        onEvent: (SessionEvent e) => unawaited(_send(e)),
        onClose: () => unawaited(_requestEnd()),
        onPain: () => unawaited(_openPain()),
        onContinue: _endHold,
      );
    }
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    final bool fixedPacking =
        g != null &&
        g.phase == SessionPhase.packing &&
        packingButtonFixed(context);
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) unawaited(_requestEnd());
      },
      child: ScreenFrame(
        overlays: <Widget>[
          Positioned.fill(
            child: SnackbarHost(
              controller: _snack,
              onHeightChanged: (double h) => _snackHeight.value = h,
              bottomOffset:
                  bottomInset +
                  CuraSpace.snackbarGap +
                  (fixedPacking ? kPackingBarHeight : 0),
            ),
          ),
        ],
        child: SafeArea(
          child: fixedPacking
              ? body
              : SingleChildScrollView(
                  controller: _scroll,
                  padding: const EdgeInsets.symmetric(
                    horizontal: CuraSpace.pageMargin,
                  ),
                  child: body,
                ),
        ),
      ),
    );
  }
}
