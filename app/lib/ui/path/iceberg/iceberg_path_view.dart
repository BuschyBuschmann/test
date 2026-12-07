// `IcebergPathView` (Design-Brief v3 7.4, 7.6, E-V3-1 bis E-V3-4; Plan
// Redesign v3, V3-6): Pfad B, ein Eisberg je Phase. Ersetzt den Platzhalter
// aus V3-5; die Signatur ist die stabile Schnittstelle zum `PathScreen`
// (`model`, `header`, `host`, siehe `path_host.dart`).
//
// Aufbau von hinten nach vorn:
// - `SkyLayer`: Himmel der Tageszeit (3.7) voll flächig, auch hinter dem Kopf;
//   die Phase liefert `SkyHost` (Einstellung „Himmel“, Minuten-Timer, kein
//   Wechsel während einer Eingabe, ohne Überblendung).
// - Kopf (fest, Marker `ProbeKeys.header`): Titel „Woche N“, Untertitel
//   „Phase M · Verletzung“ bzw. im Reiter „Ziel“ „Return to Sport ·
//   Verletzung“, Tag „Beispielpfad“, Chips Streak und Freeze auf weißen
//   Plaketten; darunter die Reiter `PhaseTabs`.
// - `PageView` mit einer Seite je Reiter, synchron mit den Reitern: Phasen bis
//   12 Wochen als `IcebergScene`, längere Phasen als `WeekTable` mit
//   `phaseTooLongHint`, zuletzt `GoalTab`. Gebaut werden nur sichtbare Seiten.
//   Mit „Bewegung reduzieren“ wechseln Reiter ohne Schieben, mit einer
//   Überblendung von 120 ms.
// - Karte unten (`IcebergCard`) je Reiterzustand über dem Unterwasserteil,
//   über der Leiste (Reserve `BottomNav.occupiedHeight`).
//
// Beim Öffnen steht der Startreiter (aktuelle Phase bzw. „Ziel“, wenn Return to
// Sport dran ist). Das Eisberg-Bild wird einmal dekodiert und von allen Seiten
// geteilt; bei Hohem Kontrast gilt immer der Code-Eisberg.
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/widgets.dart';

import '../../../l10n/strings_de.dart';
import '../../../logic/path_view_model.dart';
import '../../../logic/plural.dart';
import '../../../logic/world_time.dart' show WorldPhase;
import '../../../state/sky_scope.dart';
import '../../../theme/cura_colors.dart';
import '../../../theme/cura_component_metrics.dart';
import '../../../theme/cura_icons.dart';
import '../../../theme/cura_metrics.dart';
import '../../../theme/cura_motion.dart';
import '../../../theme/cura_typography.dart';
import '../../../theme/iceberg_painter.dart';
import '../../../theme/iceberg_route.dart';
import '../../../theme/sky_tokens.dart';
import '../../components/bottom_nav.dart';
import '../../components/manny.dart';
import '../../components/probe_keys.dart';
import '../../components/size_reporter.dart';
import '../path_host.dart';
import '../schedule/week_table.dart';
import 'goal_tab.dart';
import 'iceberg_card.dart';
import 'iceberg_scene.dart';
import 'phase_tabs.dart';

/// Marker der Karte unten: ein schwebendes Element über dem Inhalt (Matrix).
const ValueKey<String> kIcebergCardKey = ValueKey<String>(
  'overlay:iceberg-card',
);

class IcebergPathView extends StatefulWidget {
  const IcebergPathView({
    super.key,
    required this.model,
    required this.header,
    required this.host,
  });

  final PathViewModel model;
  final PathHeaderData header;
  final PathHost host;

  @override
  State<IcebergPathView> createState() => _IcebergPathViewState();
}

class _IcebergPathViewState extends State<IcebergPathView>
    with SingleTickerProviderStateMixin {
  late int _selected = widget.model.startTabIndex;
  late int _start = widget.model.startTabIndex;
  late final PageController _page = PageController(initialPage: _selected);
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: CuraMotion.fastDuration,
    value: 1,
  );
  bool _programmatic = false;
  double _headerHeight = 0;
  int? _alongAnchor;

  /// Stand des Hinweises „Nicht aktuell“ im letzten Aufbau von `_along`: Fällt
  /// er weg, wird der Kopf festgesetzt und der Scrollbereich neu aufgebaut;
  /// der Anfangs-Scroll zu Manny läuft dann wie beim Öffnen noch einmal.
  bool _alongHadNotice = false;
  final ScrollController _alongScroll = ScrollController();
  double _cardHeight = 0;
  IcebergImageSource? _image;
  int _cacheWidth = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.highContrastOf(context)) return;
    final double w = MediaQuery.sizeOf(context).width;
    final double dpr = MediaQuery.devicePixelRatioOf(context);
    final int cw = (w * dpr * IcebergRoute.imageWidthFactor).ceil();
    if (_image == null || cw != _cacheWidth) {
      _image?.dispose();
      _cacheWidth = cw;
      _image = IcebergImageSource(IcebergImageSource.providerFor(cw))
        ..resolve(createLocalImageConfiguration(context));
    }
  }

  @override
  void didUpdateWidget(IcebergPathView old) {
    super.didUpdateWidget(old);
    final int start = widget.model.startTabIndex;
    final int count = widget.model.tabs.length;
    if (start != _start) {
      _start = start;
      _jumpTo(start);
    } else if (count > 0 && _selected >= count) {
      _jumpTo(count - 1);
    }
  }

  @override
  void dispose() {
    _page.dispose();
    _alongScroll.dispose();
    _fade.dispose();
    _image?.dispose();
    super.dispose();
  }

  void _jumpTo(int i) {
    _selected = i;
    if (_page.hasClients) _page.jumpToPage(i);
  }

  void _select(int i) {
    if (i == _selected) return;
    widget.host.onUserScroll();
    setState(() => _selected = i);
    if (!_page.hasClients) return;
    if (CuraMotion.of(context).reduced) {
      _page.jumpToPage(i);
      _fade.forward(from: CuraDim.fadeFrom);
      return;
    }
    _programmatic = true;
    _page
        .animateToPage(
          i,
          duration: CuraMotion.slowDuration,
          curve: CuraMotion.easing,
        )
        .whenComplete(() => _programmatic = false);
  }

  void _onPageChanged(int i) {
    if (_programmatic || i == _selected) return;
    widget.host.onUserScroll();
    setState(() => _selected = i);
  }

  void _report(ValueChanged<double> set, double v, double old) {
    if ((v - old).abs() < 0.5 || !mounted) return;
    setState(() => set(v));
  }

  /// Verletzung aus der Kopfzeile „Phase M · Verletzung“.
  String _injury() {
    final String line = widget.header.phaseLine;
    final String sep = S.labelWithMeta('', '');
    final int i = line.indexOf(sep);
    // Ohne Trenner nennt die Zeile keine Verletzung („Phase 2“, Akte ohne
    // Verletzung).
    return i < 0 ? '' : line.substring(i + sep.length);
  }

  String _subtitle() {
    final List<PathTab> tabs = widget.model.tabs;
    if (tabs.isEmpty) return widget.header.phaseLine;
    final PathTab tab = tabs[_selected.clamp(0, tabs.length - 1)];
    final String injury = _injury();
    if (injury.isEmpty) {
      return tab.isGoal ? S.unitBoss : S.phaseLineNoInjury(tab.phase!);
    }
    return tab.isGoal
        ? S.labelWithMeta(S.unitBoss, injury)
        : S.phaseLine(tab.phase!, injury);
  }

  /// Kopf, darunter (nur im Backend-Modus bei Zwischenspeicher) der Hinweis
  /// „Nicht aktuell“ (A8); er gehört zur gemeldeten Kopfhöhe.
  Widget _headerBlock(BuildContext context, WorldPhase sky) {
    final Widget header = _header(context, sky);
    final Widget? notice = widget.host.notice;
    if (notice == null) return header;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        header,
        Padding(
          padding: const EdgeInsets.fromLTRB(
            CuraSpace.pageMargin,
            0,
            CuraSpace.pageMargin,
            CuraSpace.s3,
          ),
          child: notice,
        ),
      ],
    );
  }

  Widget _header(BuildContext context, WorldPhase sky) {
    final CuraTypography t = CuraTypography.of(context);
    final SkyPhaseTokens tokens = SkyTokens.of(sky);
    final PathHeaderData d = widget.header;
    final Widget chips = plaqueTheme(
      context,
      Wrap(
        spacing: CuraSpace.s2,
        runSpacing: CuraSpace.s2,
        children: <Widget>[
          _SkyChip(
            icon: CuraIcons.flame,
            label: d.streakFrozen
                ? '${d.streakCount} ${S.streakFrozenWord}'
                : S.countLabel(d.streakCount),
            semanticLabel: d.streakFrozen
                ? S.streakFrozenLabel(tage(d.streakCount))
                : S.streakLabel(tage(d.streakCount)),
            lead: true,
          ),
          _SkyChip(
            icon: CuraIcons.snowflake,
            label: S.countLabel(d.freezes),
            semanticLabel: S.freezesLabel(d.freezes),
          ),
        ],
      ),
    );
    final bool stack =
        MediaQuery.textScalerOf(context).scale(CuraSize.textScaleUnit) >=
            CuraDim.columnHeadMaxScale ||
        MediaQuery.sizeOf(context).width <
            CuraDim.scheduleCompactBelowWidth + 2 * CuraSpace.pageMargin;
    final Widget title = Semantics(
      container: true,
      header: true,
      child: Text(d.title, style: t.titleXL.copyWith(color: tokens.title)),
    );
    final Widget sub = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: CuraSpace.s2,
      runSpacing: CuraSpace.s1,
      children: <Widget>[
        Text(_subtitle(), style: t.secondary.copyWith(color: tokens.subtitle)),
        if (d.sample)
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(CuraRadius.tile),
              border: Border.all(
                color: tokens.subtitle,
                width: CuraSize.controlBorder,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: CuraSpace.s2,
                vertical: CuraSpace.s1,
              ),
              child: Text(
                S.samplePathLabel,
                style: t.meta.copyWith(color: tokens.subtitle),
              ),
            ),
          ),
      ],
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        CuraSpace.pageMargin,
        MediaQuery.paddingOf(context).top + CuraDim.icebergHeaderTop,
        CuraSpace.pageMargin,
        CuraSpace.s3,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (stack) ...<Widget>[
            title,
            const SizedBox(height: CuraSpace.s2),
            chips,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: title),
                const SizedBox(width: CuraSpace.s3),
                chips,
              ],
            ),
          sub,
          if (widget.model.tabs.isNotEmpty) ...<Widget>[
            const SizedBox(height: CuraSpace.s3),
            PhaseTabs(
              tabs: widget.model.tabs,
              selected: _selected,
              onSelect: _select,
            ),
          ],
        ],
      ),
    );
  }

  Widget _pageFor(
    BuildContext context,
    int i,
    double reserve, {
    double? embeddedHeight,
  }) {
    final PathViewModel m = widget.model;
    final PathHost host = widget.host;
    final bool embedded = embeddedHeight != null;
    final Key? scrollKey = i == _selected && !embedded
        ? ProbeKeys.scroll
        : null;
    final bool hc = CuraColors.of(context).highContrast;
    if (i >= m.phases.length) {
      return GoalTab(
        model: m,
        host: host,
        bottomReserve: reserve,
        keyManny: m.goalState != GoalTabState.locked,
        scrollKey: scrollKey,
        embedded: embedded,
      );
    }
    final PhaseView p = m.phases[i];
    final bool current = p.tabState == PathTabState.current;
    if (p.tooLong) {
      return _TooLongPage(
        phase: p,
        model: m,
        host: host,
        reserve: reserve,
        showManny: current,
        scrollKey: scrollKey,
        embedded: embedded,
      );
    }
    return IcebergScene(
      key: ValueKey<String>('iceberg-phase-${p.number}'),
      phase: p,
      tabState: p.tabState,
      image: hc ? null : _image,
      host: host,
      topInset: _headerHeight,
      bottomReserve: reserve,
      showManny: current,
      keyManny: current,
      scrollKey: scrollKey,
      embeddedHeight: embeddedHeight,
    );
  }

  /// Große Schrift (ab 150 %, Brief 9): Kopf mit Reitern, die Seite des
  /// gewählten Reiters und die Karte stehen untereinander in **einem**
  /// Scrollbereich; der Knopf wandert ans Ende des Scrollinhalts. Reiter
  /// wechseln weiter per Tipp und Tastatur (Wischen ist nur ein Zusatz).
  Widget _along(BuildContext context, WorldPhase sky, double nav) {
    final PathViewModel m = widget.model;
    // Beim Öffnen: Kopf oben; nur wenn Manny (heutige Einheit) unter der
    // Leiste läge, so weit scrollen, dass er darüber ganz zu sehen ist.
    final bool hasNotice = widget.host.notice != null;
    final bool noticeGone = _alongHadNotice && !hasNotice;
    _alongHadNotice = hasNotice;
    if (_alongAnchor != _selected || noticeGone) {
      _alongAnchor = _selected;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // Mit dem Hinweis „Nicht aktuell“ im Scrollinhalt bleibt der Anfang
        // stehen: Kopf und Hinweis sollen beim Öffnen sichtbar sein.
        if (widget.host.notice != null) return;
        final RenderObject? ro = widget.host.mannyKey.currentContext
            ?.findRenderObject();
        final ScrollPosition? pos = _alongScroll.hasClients
            ? _alongScroll.position
            : null;
        if (!mounted || ro is! RenderBox || !ro.attached || pos == null) {
          return;
        }
        final double bottom = ro.localToGlobal(Offset(0, ro.size.height)).dy;
        final double limit =
            MediaQuery.sizeOf(context).height - nav - CuraSpace.s2;
        if (bottom > limit) {
          pos.jumpTo(
            (pos.pixels + bottom - limit).clamp(
              pos.minScrollExtent,
              pos.maxScrollExtent,
            ),
          );
        }
      });
    }
    final int count = m.tabs.length;
    final int shown = count == 0 ? 0 : _selected.clamp(0, count - 1);
    final double view = MediaQuery.sizeOf(context).height;
    // Niedriger Bildschirm bei normaler Schrift: der Kopf bleibt stehen (m3,
    // sonst scrollt beim Öffnen der Titel weg, damit Manny über der Leiste
    // steht); ab 150 % Schrift scrollt er mit (zu wenig Platz).
    // Mit dem Hinweis „Nicht aktuell“ (Zwischenspeicher) steht der Kopf nicht
    // fest: Kopf und Hinweis (zusammen 420 dp bei 320 × 568) ließen sonst nur
    // einen Streifen Szene übrig; beide scrollen mit dem Inhalt (F2-4b1-K).
    final bool pinHeader =
        widget.host.notice == null &&
        MediaQuery.textScalerOf(context).scale(CuraSize.textScaleUnit) <
            CuraDim.scheduleStackFromScale;
    final Widget header = KeyedSubtree(
      key: pinHeader ? ProbeKeys.header : ProbeKeys.scrollHeader,
      child: SizeReporter(
        key: pinHeader ? widget.host.headerKey : null,
        onSize: (Size s) =>
            _report((double v) => _headerHeight = v, s.height, _headerHeight),
        child: _headerBlock(context, sky),
      ),
    );
    final List<Widget> body = <Widget>[
      if (count > 0) ...<Widget>[
        _pageFor(
          context,
          shown,
          0,
          embeddedHeight: math.max(
            CuraSize.touchTarget,
            view - _headerHeight - nav,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            CuraSpace.pageMargin,
            CuraSpace.s3,
            CuraSpace.pageMargin,
            0,
          ),
          child: IcebergCard(
            content: IcebergCardContent.of(m, shown),
            onStart: widget.host.onOpenToday,
            onToCurrent: () => _select(m.startTabIndex),
          ),
        ),
      ],
      SizedBox(
        height: nav + CuraSpace.pageMargin + sceneExtra(context, widget.host),
      ),
    ];
    final Widget scroller = KeyedSubtree(
      key: ProbeKeys.scroll,
      child: SingleChildScrollView(
        controller: _alongScroll,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[if (!pinHeader) header, ...body],
        ),
      ),
    );
    return NotificationListener<ScrollNotification>(
      onNotification: (ScrollNotification n) {
        if (n is UserScrollNotification &&
            n.direction != ScrollDirection.idle) {
          widget.host.onUserScroll();
        }
        return false;
      },
      child: pinHeader
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                header,
                Expanded(child: scroller),
              ],
            )
          : scroller,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SkyHost(child: Builder(builder: _build));
  }

  Widget _build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final WorldPhase sky = SkyScope.of(context);
    final PathViewModel m = widget.model;
    final int count = m.tabs.length;
    final double nav = BottomNav.occupiedHeight(context);
    final double reserve = nav + CuraSpace.s3 + _cardHeight;
    final int shown = count == 0 ? 0 : _selected.clamp(0, count - 1);
    final Widget skyLayer = Positioned.fill(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            key: const ValueKey<String>('iceberg-sky'),
            painter: SkyPainter(phase: sky, highContrast: c.highContrast),
          ),
        ),
      ),
    );
    // Große Schrift (ab 150 %) oder zu wenig sichtbare Szene zwischen festem
    // Kopf und fester Karte (320 × 568): alles in einem Scrollbereich.
    final double visibleScene =
        MediaQuery.sizeOf(context).height -
        _headerHeight -
        nav -
        CuraSpace.s3 -
        _cardHeight;
    if (MediaQuery.textScalerOf(context).scale(CuraSize.textScaleUnit) >=
            CuraDim.scheduleStackFromScale ||
        (_headerHeight > 0 &&
            _cardHeight > 0 &&
            visibleScene < CuraDim.icebergMinVisibleScene)) {
      return Stack(
        fit: StackFit.expand,
        children: <Widget>[skyLayer, _along(context, sky, nav)],
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        skyLayer,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            KeyedSubtree(
              key: ProbeKeys.header,
              child: SizeReporter(
                key: widget.host.headerKey,
                onSize: (Size s) => _report(
                  (double v) => _headerHeight = v,
                  s.height,
                  _headerHeight,
                ),
                child: _headerBlock(context, sky),
              ),
            ),
            Expanded(
              child: FadeTransition(
                opacity: _fade,
                child: ClipRect(
                  child: PageView.builder(
                    key: const ValueKey<String>('iceberg-pages'),
                    controller: _page,
                    itemCount: count,
                    onPageChanged: _onPageChanged,
                    itemBuilder: (BuildContext context, int i) =>
                        _pageFor(context, i, reserve),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (count > 0)
          Positioned(
            left: CuraSpace.pageMargin,
            right: CuraSpace.pageMargin,
            bottom: nav + CuraSpace.s3,
            child: KeyedSubtree(
              key: kIcebergCardKey,
              child: SizeReporter(
                onSize: (Size s) => _report(
                  (double v) => _cardHeight = v,
                  s.height,
                  _cardHeight,
                ),
                child: IcebergCard(
                  content: IcebergCardContent.of(m, shown),
                  onStart: widget.host.onOpenToday,
                  onToCurrent: () => _select(m.startTabIndex),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Chip über dem Himmel: weiße Plakette, Symbol und Zahl (Brief 7.4, 3.7).
class _SkyChip extends StatelessWidget {
  const _SkyChip({
    required this.icon,
    required this.label,
    required this.semanticLabel,
    this.lead = false,
  });

  final CuraIconData icon;
  final String label;
  final String semanticLabel;

  /// Flamme in `leadText` (auf hellem Grund, Brief 3.1).
  final bool lead;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Semantics(
      container: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CuraDim.chipHeight),
        child: DecoratedBox(
          decoration: plaqueDecoration(c, radius: CuraRadius.tile),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CuraDim.chipPaddingH,
              vertical: CuraSpace.s1,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                CuraIcon(icon, color: lead ? c.leadText : c.text1),
                const SizedBox(width: CuraSpace.s2),
                Flexible(
                  child: Text(
                    label,
                    style: t.bodyStrong.copyWith(color: c.text1),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Phase mit mehr als 12 Wochen (E-V3-4): Spielplan dieser Phase (ohne Tafel)
/// mit dem Hinweis „Diese Phase hat W Wochen. Du siehst sie als Spielplan.“
class _TooLongPage extends StatelessWidget {
  const _TooLongPage({
    required this.phase,
    required this.model,
    required this.host,
    required this.reserve,
    required this.showManny,
    required this.scrollKey,
    this.embedded = false,
  });

  final PhaseView phase;
  final PathViewModel model;
  final PathHost host;
  final double reserve;
  final bool showManny;
  final Key? scrollKey;

  /// Große Schrift: ohne eigenen Scrollbereich im Scrollinhalt der Ansicht.
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final UnitView? today = model.today;
    final bool here = showManny && today != null;
    final Widget? manny = here
        ? KeyedSubtree(
            key: host.mannyKey,
            child: MannyIllustration(
              key: const ValueKey<String>('path-manny'),
              height:
                  CuraDim.scheduleMannyWidth *
                  CuraSize.mannyBodyHeight /
                  CuraSize.mannyBodyWidth,
              pose: host.mannyPose,
              onTap: host.onMannyTap,
            ),
          )
        : null;
    final Widget content = Padding(
      padding: EdgeInsets.fromLTRB(
        CuraSpace.pageMargin,
        CuraSpace.s3,
        CuraSpace.pageMargin,
        embedded
            ? CuraSpace.s3
            : reserve + CuraSpace.s4 + sceneExtra(context, host),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DecoratedBox(
            key: const ValueKey<String>('iceberg-too-long'),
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
            child: Padding(
              padding: const EdgeInsets.all(CuraSpace.s3),
              child: Row(
                children: <Widget>[
                  CuraIcon(CuraIcons.info, color: c.text1),
                  const SizedBox(width: CuraSpace.s3),
                  Expanded(
                    child: Text(
                      S.phaseTooLongHint(phase.weekCount),
                      style: t.body.copyWith(color: c.text1),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: CuraSpace.s4),
          WeekTable(
            phases: <PhaseView>[phase],
            activeWeek: today?.week,
            firstWeek: math.max(1, phase.firstWeek),
            onUnitTap: (UnitView u, Rect rect) => u.state == UnitState.today
                ? host.onOpenToday()
                : host.onHint(u.id, rect),
            manny: manny,
            mannyUnitId: here ? today.id : null,
          ),
        ],
      ),
    );
    return ColoredBox(
      color: c.page,
      child: embedded
          ? content
          : KeyedSubtree(
              key: scrollKey ?? const ValueKey<String>('iceberg-table-page'),
              child: SingleChildScrollView(child: content),
            ),
    );
  }
}
