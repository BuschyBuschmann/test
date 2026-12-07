// `PathScreen` (Design-Brief v3 7.4 bis 7.6; Plan Redesign v3, V3-5): das Ziel
// „Pfad“. Der Screen hält die Quelle (Beispielpfad über `PathViewModel`), den
// Ladezustand, die Manny-Blase und den Hinweis; die **Ansicht** wählt die
// Einstellung `pathView` (Profil → Darstellung): Eisberg (Standard;
// `IcebergPathView`, bis V3-6 ein Platzhalter mit dem Spielplan) oder
// Spielplan (`ScheduleView`). Ein Wechsel wirkt sofort, weil der Screen die
// Einstellung abonniert. Beide Ansichten bekommen dieselben Daten und denselben
// [PathHost] (`path_host.dart`). Hintergrund ist `page` (keine Welt).
//
// - Tipp auf die heutige Einheit wechselt zu Heute; Tipp auf Manny öffnet den
//   Chat (Ziel bleibt). Erledigte, gesperrte und erklärungsbedürftige Stellen
//   zeigen einen Hinweis in `MannyBubble`-Form mit X.
// - Blase und Hinweis sind **feste Overlays über der Ansicht**: platziert beim
//   Erscheinen (`placeBubble`), nie über der Leiste; scrollt der Nutzer, tippt
//   irgendwo, drückt Escape/Zurück oder wechselt das Ziel, schließen sie
//   (RF-N10: Zurück schließt zuerst Blase und Hinweis, dann führt es zu Heute).
// - Blasen beim Sichtbarwerden des Ziels (`onPathVisible`): einmal pro Anlass
//   und Tag. Der Ring-Puls der Feier (v2) entfällt (AN-4).
// - Laden und Fehler (Brief 8): `StartLoadingScreen` und `PathErrorView`.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter/scheduler.dart';

import '../../l10n/strings_de.dart';
import '../../logic/display_settings.dart' as settings show PathView;
import '../../logic/manny_occasions.dart'
    show BubbleDecision, MannyOccasion, MannyPose;
import '../../logic/path_generator.dart';
import '../../logic/path_model.dart';
import '../../logic/path_view_model.dart';
import '../../state/app_controller.dart';
import '../../state/app_scope.dart';
import '../../state/backend_session.dart';
import '../../state/display_scope.dart';
import '../../state/session_scope.dart';
import '../../state/transient_ui.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_roles.dart';
import '../../theme/cura_typography.dart';
import '../../theme/tokens.dart';
import '../components/bottom_nav.dart';
import '../components/manny_bubble.dart';
import '../components/probe_keys.dart';
import '../components/stale_notice.dart';
import '../home/home_shell.dart';
import '../start/start_loading_screen.dart';
import 'iceberg/iceberg_path_view.dart';
import 'overlay_placement.dart';
import 'path_data.dart';
import 'path_empty_view.dart';
import 'path_error_view.dart';
import 'path_host.dart';
import 'path_source.dart';
import 'schedule/schedule_view.dart';

class PathScreen extends StatefulWidget {
  const PathScreen({super.key, required this.load, required this.onRetry});

  /// Ladezustand (verwaltet die `HomeShell`).
  final PathLoadState load;
  final VoidCallback onRetry;

  @override
  State<PathScreen> createState() => _PathScreenState();
}

class _PathScreenState extends State<PathScreen> {
  final GlobalKey _rootKey = GlobalKey();
  final GlobalKey _mannyKey = GlobalKey();
  final GlobalKey _noticeKey = GlobalKey(debugLabel: 'Nicht aktuell');
  final GlobalKey _headKey = GlobalKey(debugLabel: 'Kopf mit Reitern');

  AppController? _controllerRef;
  bool _wasActive = false;
  bool _visitScheduled = false;
  Timer? _hintTimer;
  String? _timedHint;

  /// Rechteck der angetippten Stelle (global) für den Hinweis.
  Rect? _hintAnchor;
  final Map<String, Size> _measures = <String, Size>{};

  AppController get _controller =>
      _controllerRef ??
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;

  TransientUi get _transient => _controller.transient;

  @override
  void initState() {
    super.initState();
    _controllerRef = context
        .getInheritedWidgetOfExactType<AppScope>()!
        .notifier;
    _transient.addListener(_onTransient);
  }

  @override
  void dispose() {
    _transient.removeListener(_onTransient);
    _hintTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool active = HomeShellScope.of(context).activeTab == HomeTab.path;
    if (active && !_wasActive) _scheduleVisit();
    _wasActive = active;
  }

  @override
  void didUpdateWidget(PathScreen old) {
    super.didUpdateWidget(old);
    if (widget.load == PathLoadState.ready && old.load != PathLoadState.ready) {
      _scheduleVisit();
    }
  }

  // -------------------------------------------------------------------------
  // Besuch: Blase
  // -------------------------------------------------------------------------

  void _scheduleVisit() {
    if (_visitScheduled) return;
    _visitScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _visitScheduled = false;
      if (mounted) _visit();
    });
  }

  void _visit() {
    if (widget.load != PathLoadState.ready) return;
    final HomeShellState shell = HomeShellScope.of(context);
    if (shell.activeTab != HomeTab.path) return;
    // Backend-Modus: keine Beispielblasen (Tagessatz, Feier) für einen
    // gebundenen Patienten; Manny-Anlässe aus dem Plan folgen mit F2-4b2.
    if (SessionScope.read(context) != null) return;
    // Liegt eine Route über Home (Sheet, Chat), erscheint keine Blase darunter:
    // sie zählte sonst unbemerkt als gezeigt.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final AppController c = _controller;
    if (c.transient.visibleBubble != null) return;
    final PathVisit visit = c.onPathVisible();
    if (visit.dayChange.changed) shell.dayChanged();
    final BubbleDecision? decision = visit.bubble;
    if (decision == null) return;
    _transient.showBubble(decision);
    if (decision.occasion == MannyOccasion.celebration) {
      // Die Feier gilt ab jetzt als gezeigt.
      _controller.consumeCelebration();
    }
  }

  // -------------------------------------------------------------------------
  // Overlays: Zeitgeber, Schließen, Tipps
  // -------------------------------------------------------------------------

  void _onTransient() {
    final String? hint = _transient.hintUnitId;
    if (hint != _timedHint) {
      _hintTimer?.cancel();
      _hintTimer = null;
      _timedHint = hint;
      final bool screenReader =
          context
              .getInheritedWidgetOfExactType<MediaQuery>()
              ?.data
              .accessibleNavigation ??
          false;
      if (hint != null && !screenReader) {
        _hintTimer = Timer(SnackbarTokens.medium, _transient.dismissHint);
      }
    }
    if (!mounted) return;
    // Nie mitten im Bauen/Layouten neu bauen lassen.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  void _dismissOverlays() => HomeShellScope.of(context).dismissPathOverlays();

  void _openToday() {
    final HomeShellState shell = HomeShellScope.of(context);
    shell.closeBubble();
    shell.selectTab(HomeTab.today);
  }

  void _onHint(String id, Rect globalRect) {
    HomeShellScope.of(context).closeBubble();
    _hintAnchor = globalRect;
    _transient.showHint(id);
  }

  // -------------------------------------------------------------------------
  // Hinweis- und Blasentexte, Platzierung
  // -------------------------------------------------------------------------

  String? _hintText(PathViewModel m, int week, String id) {
    if (id == kPathOutlookHintId) return S.outlookHint;
    final UnitView? u = m.unitById(id);
    if (u == null) return null;
    final String? skipped = m.skippedHintFor(u);
    if (skipped != null) return skipped;
    if (u.kind == UnitKind.weekGoal && u.state != UnitState.done) {
      return S.goalTrainingHint;
    }
    final UnitStatus status = switch (u.state) {
      UnitState.done => UnitStatus.done,
      UnitState.today => UnitStatus.current,
      _ => UnitStatus.locked,
    };
    return nodeHintText(u.unit, status, week);
  }

  Size _measureText(
    String text,
    TextStyle style,
    double maxWidth,
    TextScaler scaler,
  ) {
    final String key = '${style.fontSize}|${scaler.scale(1)}|$maxWidth|$text';
    return _measures.putIfAbsent(key, () {
      final TextStyle effective = DefaultTextStyle.of(context).style
          .merge(style);
      final TextPainter tp = TextPainter(
        text: TextSpan(text: text, style: effective),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout(maxWidth: math.max(0, maxWidth));
      final Size s = Size(
        tp.width.ceilToDouble() + CuraSize.measureSlack,
        tp.height,
      );
      tp.dispose();
      return s;
    });
  }

  Size _bubbleSize(
    String text,
    BubbleArrow arrow,
    double maxWidth,
    CuraTypography type,
    TextScaler scaler,
  ) {
    final bool side = arrow == BubbleArrow.left;
    final double chrome =
        CuraSize.bubblePaddingHorizontal +
        CuraSize.touchTarget +
        (side ? CuraComponent.bubbleArrow : 0);
    final Size t = _measureText(text, type.bubble, maxWidth - chrome, scaler);
    final double body = math.max(
      CuraSize.touchTarget,
      t.height + 2 * CuraSize.bubblePaddingVertical,
    );
    return Size(
      t.width + chrome,
      body + (side ? 0 : CuraComponent.bubbleArrow),
    );
  }

  Rect? _rectOfKey(GlobalKey key) {
    final RenderObject? ro = key.currentContext?.findRenderObject();
    if (ro is! RenderBox || !ro.attached) return null;
    return ro.localToGlobal(Offset.zero) & ro.size;
  }

  /// Unterkante des feststehenden Kopfes samt Reitern im Eisberg (lokal im
  /// Root, plus Abstand): Ein Hinweis zu etwas weit oben in der Szene (Fahne
  /// einer ausgelassenen Phase) darf die Reiter nicht überdecken (F2-4b1-7).
  /// `0`, wenn kein feststehender Kopf im Baum steht (Spielplan, große
  /// Schrift: der Kopf scrollt mit).
  double _pinnedHeadFloor(RenderBox root) {
    final RenderObject? head = _headKey.currentContext?.findRenderObject();
    if (head is! RenderBox || !head.attached || !head.hasSize) return 0;
    final double bottom = root
        .globalToLocal(head.localToGlobal(Offset(0, head.size.height)))
        .dy;
    return bottom + CuraSpace.s2;
  }

  /// Blase oder Hinweis über dem Ziel [target] (lokal im Root).
  Widget _bubble({
    required Key probe,
    required String text,
    required Rect target,
    required Size viewport,
    required bool allowSide,
    VoidCallback? onClose,
    double topFloor = 0,
  }) {
    final CuraTypography type = CuraTypography.of(context);
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final BubblePlacement plan = placeBubble(
      manny: target,
      allowSide: allowSide,
      viewport: viewport,
      cluster: null,
      textScale: scaler.scale(CuraSize.textScaleUnit),
      measure: (BubbleArrow arrow, double maxWidth) =>
          _bubbleSize(text, arrow, maxWidth, type, scaler),
      topLimit: math.max(
        MediaQuery.paddingOf(context).top + kOverlayTopLimit,
        topFloor,
      ),
    );
    final double top = math.max(
      MediaQuery.paddingOf(context).top + kOverlayTopLimit,
      topFloor,
    );
    final double floor =
        viewport.height - BottomNav.occupiedHeight(context) - CuraSpace.s2;
    // Oben kein Platz (Ziel am oberen Rand der Liste): die Blase steht unter
    // dem Ziel, Pfeil nach oben.
    final bool below =
        plan.arrow == BubbleArrow.down &&
        (plan.limited || plan.rect.top < top - 0.01) &&
        target.bottom + plan.rect.height <= floor;
    final BubblePlacement shown = below
        ? BubblePlacement(
            arrow: BubbleArrow.up,
            rect: Rect.fromLTWH(
              plan.rect.left,
              target.bottom,
              plan.rect.width,
              plan.rect.height,
            ),
            arrowOffset: plan.arrowOffset,
          )
        : plan;
    final bool anchorBottom = shown.arrow == BubbleArrow.down;
    return Positioned(
      left: shown.rect.left,
      top: anchorBottom ? null : shown.rect.top,
      bottom: anchorBottom ? viewport.height - shown.rect.bottom : null,
      width: shown.rect.width,
      child: KeyedSubtree(
        key: probe,
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          child: MannyBubble(
            text: text,
            arrow: shown.arrow,
            arrowOffset: shown.arrowOffset,
            maxBodyHeight: shown.maxBodyHeight,
            onClose: onClose ?? _dismissOverlays,
          ),
        ),
      ),
    );
  }

  List<Widget> _overlays(PathViewModel m, int week, {required bool iceberg}) {
    final RenderObject? root = _rootKey.currentContext?.findRenderObject();
    if (root is! RenderBox || !root.attached || !root.hasSize) {
      final bool want =
          _transient.hintUnitId != null || _transient.visibleBubble != null;
      if (want) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() {});
        });
      }
      return const <Widget>[];
    }
    Rect local(Rect g) => root.globalToLocal(g.topLeft) & g.size;
    final List<Widget> out = <Widget>[];
    final String? hintId = _transient.hintUnitId;
    final Rect? anchor = _hintAnchor;
    if (hintId != null && anchor != null) {
      final String? text = _hintText(m, week, hintId);
      if (text != null) {
        out.add(
          _bubble(
            probe: ProbeKeys.hint,
            text: text,
            target: local(anchor),
            viewport: root.size,
            allowSide: false,
            topFloor: iceberg ? _pinnedHeadFloor(root) : 0,
          ),
        );
      }
    }
    final BubbleDecision? bubble = _transient.visibleBubble;
    final Rect? manny = _rectOfKey(_mannyKey);
    if (bubble != null && manny != null) {
      out.add(
        _bubble(
          probe: ProbeKeys.bubble,
          text: _controller.bubbleText(bubble),
          target: local(manny),
          viewport: root.size,
          allowSide: true,
        ),
      );
    }
    return out;
  }

  /// „Aktualisieren“ (A5, A8): lädt den Plan neu; `true`, wenn der Stand danach
  /// aktuell ist.
  Future<bool> _refresh(BackendSession session) async {
    try {
      await session.refreshFramework();
    } on Object catch (e) {
      debugPrint('Plan nicht aktualisiert: $e');
      return false;
    }
    return !session.frameworkStale;
  }

  // -------------------------------------------------------------------------
  // Bauen
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    switch (widget.load) {
      case PathLoadState.loading:
        return const StartLoadingScreen();
      case PathLoadState.error:
        return PathErrorView(onRetry: widget.onRetry, message: S.pathLoadError);
      case PathLoadState.ready:
        break;
    }
    final PathData data = resolvePathData(context);
    // Ein gebundener Patient ohne Plan sieht nie den Beispielpfad (Plan 8.2):
    // bis der Plan da ist, gilt der Ladezustand.
    if (!data.available) return const StartLoadingScreen();
    final BackendSession? session = data.session;
    final Widget? notice = session != null && data.stale
        ? StaleNotice(
            key: _noticeKey,
            savedAt: data.staleSince ?? session.clock(),
            clock: session.clock,
            onRefresh: () => _refresh(session),
          )
        : null;
    if (data.isEmpty && session != null) {
      return PathEmptyView(
        injuryLabel: data.injuryLabel,
        onRefresh: () => _refresh(session),
        notice: notice,
      );
    }
    final PathViewModel model = data.model;
    final PathHeaderData header = data.header;
    final BubbleDecision? bubble = _transient.visibleBubble;
    final PathHost host = PathHost(
      onOpenToday: _openToday,
      onMannyTap: () => HomeShellScope.of(context).openChat(),
      onHint: _onHint,
      onUserScroll: () =>
          HomeShellScope.maybeOf(context)?.dismissPathOverlays(),
      mannyPose: bubble?.pose ?? MannyPose.neutral,
      mannyKey: _mannyKey,
      extraBottom: _transient.hintUnitId == null ? 0 : CuraDim.hintReserve,
      notice: notice,
      headerKey: _headKey,
    );
    final bool schedule =
        DisplayScope.maybeOf(context)?.settings.pathView ==
        settings.PathView.schedule;
    final Widget view = schedule
        ? ScheduleView(model: model, header: header, host: host)
        : IcebergPathView(model: model, header: header, host: host);
    return TapAnywhereDismiss(
      onDismiss: _dismissOverlays,
      child: Stack(
        key: _rootKey,
        fit: StackFit.expand,
        children: <Widget>[
          view,
          ..._overlays(model, data.week, iceberg: !schedule),
        ],
      ),
    );
  }
}
