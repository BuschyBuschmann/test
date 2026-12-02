// `GoalTab` (Design-Brief v3 7.6, Erratum E-V3-4; UI-V3-47, UI-V3-48): der
// Reiter „Ziel“ mit Return to Sport. Von oben: Himmel (aus der Ansicht), die
// `FinaleCard` mit Kupferpokal und Untertitel je Zustand („Heute · dein
// letztes Training im Plan“, „Nach Phase N“, „Geschafft“), darunter die
// gesperrte `OutlookRow` „Prävention & Gesundheitssport“ auf weißer Plakette
// (Ausblick im Himmel), unten Meer und eine kleine Scholle (Code-Polygon) mit
// Manny: `freudig`, wenn Return to Sport heute dran oder geschafft ist, sonst
// `normal`. Die Karte unten mit „Starten“ setzt die Ansicht. Der Reiter ist
// gesperrt, bis die letzte Phase geschafft ist, ansehen kann man ihn immer.
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/widgets.dart';

import '../../../l10n/strings_de.dart';
import '../../../logic/path_generator.dart' show kPathOutlookHintId;
import '../../../logic/path_view_model.dart';
import '../../../logic/world_time.dart' show WorldPhase;
import '../../../state/sky_scope.dart';
import '../../../theme/cura_colors.dart';
import '../../../theme/cura_component_metrics.dart';
import '../../../theme/cura_metrics.dart';
import '../../../theme/iceberg_painter.dart';
import '../../../theme/iceberg_route.dart';
import '../../../logic/iceberg_layout.dart' show MannyBox, icebergScale;
import '../../components/manny.dart';
import '../path_host.dart';
import '../schedule/finale_card.dart';
import '../schedule/outlook_row.dart';
import 'iceberg_scene.dart'
    show mannyBoxFor, plaqueDecoration, plaqueTheme, sceneExtra;

/// Untertitel der `FinaleCard` im Reiter „Ziel“ (E-V3-4).
String goalSubtitle(GoalTabState s, int phases) => switch (s) {
  GoalTabState.today => S.rtsLastTraining,
  GoalTabState.done => S.doneTitle,
  GoalTabState.locked => S.rtsAfterPhase(phases),
};

class GoalTab extends StatelessWidget {
  const GoalTab({
    super.key,
    required this.model,
    required this.host,
    required this.bottomReserve,
    required this.keyManny,
    this.scrollKey,
    this.embedded = false,
  });

  /// Große Schrift (ab 150 %): ohne eigenen Scrollbereich im Scrollinhalt der
  /// Ansicht; die Karte folgt dort im Fluss.
  final bool embedded;

  final PathViewModel model;
  final PathHost host;
  final double bottomReserve;

  /// Der Schlüssel `host.mannyKey` hängt an diesem Manny (Return to Sport ist
  /// der aktuelle Reiter).
  final bool keyManny;
  final Key? scrollKey;

  Rect _rectOf(BuildContext context) {
    final RenderObject? ro = context.findRenderObject();
    if (ro is! RenderBox || !ro.attached) return Rect.zero;
    return ro.localToGlobal(Offset.zero) & ro.size;
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final WorldPhase sky = SkyScope.of(context);
    final UnitView? boss = model.boss;
    final GoalTabState state = model.goalState;
    final bool happy = state != GoalTabState.locked;
    final MannyBox box = mannyBoxFor(CuraDim.floeMannyWidth);

    final Widget finale = boss == null
        ? const SizedBox.shrink()
        : Builder(
            builder: (BuildContext ctx) => FinaleCard(
              state: boss.state,
              week: boss.week,
              trophy: true,
              subtitle: goalSubtitle(state, model.phases.length),
              onPressed: () => boss.state == UnitState.today
                  ? host.onOpenToday()
                  : host.onHint(boss.id, _rectOf(ctx)),
            ),
          );
    final Widget outlook = plaqueTheme(
      context,
      Builder(
        builder: (BuildContext ctx) => DecoratedBox(
          decoration: plaqueDecoration(CuraColors.of(ctx)),
          child: OutlookRow(
            onPressed: () => host.onHint(kPathOutlookHintId, _rectOf(ctx)),
          ),
        ),
      ),
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        final double k = icebergScale(width);
        final double mannyTop = box.insetTop + CuraSpace.s2;
        final double seaLine =
            mannyTop + box.feetFromTop - IcebergRoute.floeStand * k;
        final double blockHeight =
            seaLine + CuraDim.floeSeaAboveCard + (embedded ? 0 : bottomReserve);
        final Widget manny = MannyIllustration(
          key: const ValueKey<String>('goal-manny'),
          height: box.height,
          pose: happy ? MannyPose.feiernd : MannyPose.neutral,
          onTap: host.onMannyTap,
        );
        final Widget floe = SizedBox(
          height: blockHeight + sceneExtra(context, host),
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: ExcludeSemantics(
                  child: CustomPaint(
                    painter: SeaPainter(
                      top: seaLine,
                      phase: sky,
                      highContrast: c.highContrast,
                    ),
                    foregroundPainter: FloePainter(
                      seaLine: seaLine,
                      centerX: width * CuraDim.half,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: (width - box.width) * CuraDim.half - box.insetX,
                top: mannyTop - box.insetTop,
                child: keyManny
                    ? KeyedSubtree(key: host.mannyKey, child: manny)
                    : manny,
              ),
            ],
          ),
        );
        if (embedded) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const SizedBox(height: CuraSpace.s6),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: CuraSpace.pageMargin,
                ),
                child: finale,
              ),
              const SizedBox(height: CuraSpace.s3),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: CuraSpace.pageMargin,
                ),
                child: outlook,
              ),
              const SizedBox(height: CuraSpace.s6),
              floe,
            ],
          );
        }
        return NotificationListener<ScrollNotification>(
          onNotification: (ScrollNotification n) {
            if (n is UserScrollNotification &&
                n.direction != ScrollDirection.idle) {
              host.onUserScroll();
            }
            return false;
          },
          child: KeyedSubtree(
            key: scrollKey ?? const ValueKey<String>('goal-page'),
            child: CustomScrollView(
              slivers: <Widget>[
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const Spacer(flex: 3),
                      const SizedBox(height: CuraSpace.s4),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: CuraSpace.pageMargin,
                        ),
                        child: finale,
                      ),
                      const SizedBox(height: CuraSpace.s3),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: CuraSpace.pageMargin,
                        ),
                        child: outlook,
                      ),
                      const Spacer(flex: 2),
                      floe,
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
