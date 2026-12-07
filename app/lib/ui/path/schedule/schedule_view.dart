// `ScheduleView` (Design-Brief v3 7.4, 7.5, 7.1a): Pfad A, der Spielplan.
//
// Von oben: die Tafel (`board`) mit Kopf (Titel „Woche N“, „Phase M ·
// Verletzung“, Tag „Beispielpfad“, Chips Streak und Freeze), der
// `SeasonStrip` und die Zeile „Return to Sport kommt in Woche 12“; darunter
// die scrollende Liste mit der `WeekTable`, der `FinaleCard` und der
// `OutlookRow`. Ab Textskalierung 1,5 läuft die Tafel als erstes Element in
// der Liste mit (Brief 9). Beim Öffnen steht die Woche der heutigen Einheit im
// oberen Drittel der Liste. Der Hintergrund ist `page` (keine Welt).
//
// Tipps: heutige Einheit → Heute; erledigte, gesperrte und erklärungs-
// bedürftige Stellen (auch „Ziel“, Return to Sport, Ausblick) → Hinweis über
// `PathHost.onHint`.
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/widgets.dart';

import '../../../l10n/strings_de.dart';
import '../../../logic/path_generator.dart' show kPathOutlookHintId;
import '../../../logic/path_model.dart' show UnitKind;
import '../../../logic/path_view_model.dart';
import '../../../logic/plural.dart';
import '../../../theme/cura_colors.dart';
import '../../../theme/cura_component_metrics.dart';
import '../../../theme/cura_icons.dart';
import '../../../theme/cura_metrics.dart';
import '../../../theme/cura_typography.dart';
import '../../components/bottom_nav.dart';
import '../../components/info_chip.dart';
import '../../components/manny.dart';
import '../../components/probe_keys.dart';
import '../../components/scoreboard.dart' show boardTitleColor;
import '../path_host.dart';
import 'finale_card.dart';
import 'outlook_row.dart';
import 'season_strip.dart';
import 'week_table.dart';

class ScheduleView extends StatefulWidget {
  const ScheduleView({
    super.key,
    required this.model,
    required this.header,
    required this.host,
  });

  final PathViewModel model;
  final PathHeaderData header;
  final PathHost host;

  @override
  State<ScheduleView> createState() => _ScheduleViewState();
}

typedef _Anchor = (String?, double, double, double);

class _ScheduleViewState extends State<ScheduleView> {
  final ScrollController _scroll = ScrollController();
  final GlobalKey _currentKey = GlobalKey();
  final GlobalKey _scrollKey = GlobalKey();
  _Anchor? _anchor;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Rect _rectOf(BuildContext context) {
    final RenderObject? ro = context.findRenderObject();
    if (ro is! RenderBox || !ro.attached) return Rect.zero;
    return ro.localToGlobal(Offset.zero) & ro.size;
  }

  /// Springt so, dass die Zeile der heutigen Einheit im oberen Drittel der
  /// Liste steht (beim Öffnen und bei neuer Lage, ohne Animation).
  void _jump() {
    if (!mounted || !_scroll.hasClients) return;
    final RenderObject? row = _currentKey.currentContext?.findRenderObject();
    final RenderObject? view = _scrollKey.currentContext?.findRenderObject();
    if (row is! RenderBox || view is! RenderBox) return;
    if (!row.attached || !view.attached) return;
    final double rowTop =
        row.localToGlobal(Offset.zero).dy - view.localToGlobal(Offset.zero).dy;
    final ScrollPosition p = _scroll.position;
    final double target =
        p.pixels +
        rowTop -
        (view.size.height - BottomNav.occupiedHeight(context)) *
            CuraDim.listAnchor;
    p.jumpTo(target.clamp(p.minScrollExtent, p.maxScrollExtent));
  }

  void _unitTap(UnitView u, Rect rect) {
    final PathHost h = widget.host;
    if (u.state == UnitState.today) {
      h.onOpenToday();
      return;
    }
    h.onHint(u.id, rect);
  }

  static const double _mannyHeight =
      CuraDim.scheduleMannyWidth *
      CuraSize.mannyBodyHeight /
      CuraSize.mannyBodyWidth;

  Widget _manny() {
    final PathHost h = widget.host;
    return KeyedSubtree(
      key: h.mannyKey,
      child: MannyIllustration(
        key: const ValueKey<String>('path-manny'),
        height: _mannyHeight,
        pose: h.mannyPose,
        onTap: h.onMannyTap,
      ),
    );
  }

  Widget _board(BuildContext context, {required bool along}) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final PathHeaderData d = widget.header;
    final PathViewModel m = widget.model;
    final Color flame = c.isDark ? c.reward : c.onLead;
    final Widget chips = Wrap(
      spacing: CuraSpace.s2,
      runSpacing: CuraSpace.s2,
      children: <Widget>[
        InfoChip(
          icon: CuraIcons.flame,
          iconColor: flame,
          tone: InfoChipTone.board,
          label: d.streakFrozen
              ? '${d.streakCount} ${S.streakFrozenWord}'
              : '${d.streakCount}',
          semanticLabel: d.streakFrozen
              ? S.streakFrozenLabel(tage(d.streakCount))
              : S.streakLabel(tage(d.streakCount)),
        ),
        InfoChip(
          icon: CuraIcons.snowflake,
          tone: InfoChipTone.board,
          label: '${d.freezes}',
          semanticLabel: S.freezesLabel(d.freezes),
        ),
      ],
    );
    final bool stackChips =
        MediaQuery.textScalerOf(context).scale(CuraSize.textScaleUnit) >=
            CuraDim.columnHeadMaxScale ||
        MediaQuery.sizeOf(context).width <
            CuraDim.scheduleCompactBelowWidth + 2 * CuraSpace.pageMargin;
    final Widget titleText = Semantics(
      header: true,
      child: Text(
        d.title,
        style: t.titleXL.copyWith(color: boardTitleColor(c)),
      ),
    );
    final UnitView? boss = m.boss;
    final String line = boss == null
        ? ''
        : switch (boss.state) {
            UnitState.done => S.bossDone,
            UnitState.today => S.rtsLastTraining,
            _ => S.hintBossComesInWeek(boss.week),
          };
    final Widget board = ColoredBox(
      color: c.board,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          CuraSpace.pageMargin,
          MediaQuery.paddingOf(context).top + CuraDim.boardPaddingTop,
          CuraSpace.pageMargin,
          CuraSpace.s4,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (stackChips) ...<Widget>[
              titleText,
              const SizedBox(height: CuraSpace.s2),
              chips,
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: titleText),
                  const SizedBox(width: CuraSpace.s3),
                  chips,
                ],
              ),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: CuraSpace.s2,
              runSpacing: CuraSpace.s1,
              children: <Widget>[
                Text(
                  d.phaseLine,
                  style: t.secondary.copyWith(color: c.boardText2),
                ),
                if (d.sample)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(CuraRadius.tile),
                      border: Border.all(
                        color: c.boardText2,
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
                        style: t.meta.copyWith(color: c.boardText2),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: CuraSpace.s4),
            SeasonStrip(phases: m.phases, finale: boss?.state),
            if (line.isNotEmpty) ...<Widget>[
              const SizedBox(height: CuraSpace.s3),
              Row(
                children: <Widget>[
                  CuraIcon(CuraIcons.flag, color: c.boardNum),
                  const SizedBox(width: CuraSpace.s3),
                  Expanded(
                    child: Text(
                      line,
                      style: t.body.copyWith(color: boardTitleColor(c)),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
    final Widget header = KeyedSubtree(
      key: along ? ProbeKeys.scrollHeader : ProbeKeys.header,
      child: board,
    );
    final Widget? notice = widget.host.notice;
    if (notice == null) return header;
    // Hinweis „Nicht aktuell“ (A8) unter der Tafel, auf der Seitenfläche.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        header,
        ColoredBox(
          color: c.page,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              CuraSpace.pageMargin,
              CuraSpace.s3,
              CuraSpace.pageMargin,
              0,
            ),
            child: notice,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final PathViewModel m = widget.model;
    final PathHost host = widget.host;
    final double scale = MediaQuery.textScalerOf(context)
        .scale(CuraSize.textScaleUnit);
    // Die Tafel scrollt mit bei großer Schrift und auf niedrigen Bildschirmen
    // (sonst bliebe zu wenig Platz für die Liste, m4).
    final bool along =
        scale >= CuraDim.scheduleStackFromScale ||
        MediaQuery.sizeOf(context).height <
            CuraDim.scheduleBoardAlongBelowHeight;
    final UnitView? today = m.today;
    final int lastWeek = m.weeks.isEmpty ? 1 : m.weeks.last.week;
    final String? mannyUnit = today?.id;
    final double reserve =
        BottomNav.occupiedHeight(context) +
        CuraSpace.pageMargin +
        host.extraBottom;

    // Manny steht in der Zeile der heutigen Einheit; ohne Zeile (Return to
    // Sport heute, Endfall) auf der Karte Return to Sport.
    final bool onTable = today != null && today.kind != UnitKind.boss;
    final UnitView? boss = m.boss;
    final Widget manny = _manny();

    // Die Spaltenköpfe stehen als feste Zeile über der Liste (m4); die Tafel
    // scrollt auf kleinen Bildschirmen mit.
    final double tableWidth =
        MediaQuery.sizeOf(context).width - 2 * CuraSpace.pageMargin;
    final Widget head = ColoredBox(
      color: c.page,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          CuraSpace.pageMargin,
          CuraSpace.s3,
          CuraSpace.pageMargin,
          0,
        ),
        child: WeekTableHead(
          twoLine: WeekTableHead.twoLineFor(tableWidth, scale),
        ),
      ),
    );
    final double headHeight = CuraSpace.s3 + WeekTableHead.heightFor(context);

    final Widget list = Padding(
      padding: EdgeInsets.fromLTRB(
        CuraSpace.pageMargin,
        0,
        CuraSpace.pageMargin,
        reserve,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          WeekTable(
            phases: m.phases,
            activeWeek: today?.week,
            firstWeek: math.max(1, (today?.week ?? lastWeek) - 1),
            onUnitTap: _unitTap,
            showHeader: false,
            manny: onTable ? manny : null,
            mannyUnitId: mannyUnit,
            currentKey: _currentKey,
          ),
          if (boss != null) ...<Widget>[
            const SizedBox(height: CuraSpace.s4),
            if (!onTable)
              Padding(
                padding: const EdgeInsets.only(
                  top: _mannyHeight + CuraSpace.s2,
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    KeyedSubtree(
                      key: _currentKey,
                      child: Builder(
                        builder: (BuildContext ctx) => FinaleCard(
                          state: boss.state,
                          week: boss.week,
                          onPressed: () => boss.state == UnitState.today
                              ? host.onOpenToday()
                              : host.onHint(boss.id, _rectOf(ctx)),
                        ),
                      ),
                    ),
                    Positioned(
                      top: -(_mannyHeight + CuraSpace.s2),
                      right: CuraSpace.s4,
                      child: manny,
                    ),
                  ],
                ),
              )
            else
              Builder(
                builder: (BuildContext ctx) => FinaleCard(
                  state: boss.state,
                  week: boss.week,
                  onPressed: () => host.onHint(boss.id, _rectOf(ctx)),
                ),
              ),
          ],
          const SizedBox(height: CuraSpace.s2),
          Builder(
            builder: (BuildContext ctx) => OutlookRow(
              onPressed: () => host.onHint(kPathOutlookHintId, _rectOf(ctx)),
            ),
          ),
        ],
      ),
    );

    // Steht ein Hinweis, ist die Liste mindestens so hoch wie der Bildschirm
    // plus Reserve: sie lässt sich immer unter dem Hinweis wegscrollen.
    final Widget scrollable = host.extraBottom > 0
        ? ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: MediaQuery.sizeOf(context).height + host.extraBottom,
            ),
            child: list,
          )
        : list;
    final Widget scroll = NotificationListener<ScrollNotification>(
      onNotification: (ScrollNotification n) {
        if (n is UserScrollNotification &&
            n.direction != ScrollDirection.idle) {
          host.onUserScroll();
        }
        return false;
      },
      child: KeyedSubtree(
        key: ProbeKeys.scroll,
        child: CustomScrollView(
          key: _scrollKey,
          controller: _scroll,
          slivers: <Widget>[
            if (along) SliverToBoxAdapter(child: _board(context, along: true)),
            SliverPersistentHeader(
              pinned: true,
              delegate: _PinnedHeadDelegate(
                height: headHeight,
                child: KeyedSubtree(key: ProbeKeys.pinnedHead, child: head),
              ),
            ),
            SliverToBoxAdapter(child: scrollable),
          ],
        ),
      ),
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final _Anchor anchor = (today?.id, box.maxWidth, box.maxHeight, scale);
        if (anchor != _anchor) {
          _anchor = anchor;
          WidgetsBinding.instance.addPostFrameCallback((_) => _jump());
        }
        return ColoredBox(
          color: c.page,
          child: along
              ? scroll
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _board(context, along: false),
                    Expanded(child: scroll),
                  ],
                ),
        );
      },
    );
  }
}

/// Feste Zeile (Spaltenköpfe) am oberen Rand der Liste.
class _PinnedHeadDelegate extends SliverPersistentHeaderDelegate {
  const _PinnedHeadDelegate({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => SizedBox(height: height, child: child);

  @override
  bool shouldRebuild(_PinnedHeadDelegate old) =>
      old.height != height || old.child != child;
}
