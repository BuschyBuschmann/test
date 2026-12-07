// `WeekTable` (Design-Brief v3 4, 7.5): die Wochentabelle des Spielplans.
// Spaltenköpfe „Woche · Tag 1 · Tag 2 · Tag 3 · Ziel“ (`meta`) über den
// Kästchen, darunter eine Karte mit je einer Zeile je Woche und dem
// Phasen-Abschluss (`MilestoneRow`) nach der letzten Woche jeder Phase.
//
// - Erledigte Wochen gedämpft (Label `text2`, „erledigt“), ausgelassene bzw.
//   teilweise (↷ plus Wort, Label `text1`; Vorrang erledigt, heute, gesperrt),
//   gesperrte mit
//   Schloss und „gesperrt“, die Woche der heutigen Einheit mit Fläche `raised`,
//   Balken 4 dp links, „Tag N heute“ bzw. „Ziel heute“ und Manny rechts.
// - Die Spalte „Ziel“ ist das Ziel-Training: ein normales Kästchen mit den
//   Zuständen offen, heute, erledigt (E-V3-2).
// - Bis 12 Wochen je Phase oder mehr: die Tabelle bekommt die Phasen als
//   Liste; V3-6 nutzt sie je Phase ohne Tafel (`phases` mit einer Phase,
//   `showHeader` nach Bedarf).
import 'package:flutter/widgets.dart';

import '../../../l10n/strings_de.dart';
import '../../../logic/path_model.dart' show UnitKind;
import '../../../logic/path_view_model.dart';
import '../../../theme/cura_colors.dart';
import '../../../theme/cura_component_metrics.dart';
import '../../../theme/cura_icons.dart';
import '../../../theme/cura_metrics.dart';
import '../../../theme/cura_typography.dart';
import 'day_box.dart';
import 'milestone_row.dart';

/// Tipp auf ein Kästchen oder einen Phasen-Abschluss: die Einheit und das
/// Rechteck des Elements (global) für die Platzierung des Hinweises.
typedef UnitTapCallback = void Function(UnitView unit, Rect globalRect);

Rect _rectOf(BuildContext context) {
  final RenderObject? ro = context.findRenderObject();
  if (ro is! RenderBox || !ro.attached) return Rect.zero;
  return ro.localToGlobal(Offset.zero) & ro.size;
}

class WeekTable extends StatelessWidget {
  const WeekTable({
    super.key,
    required this.phases,
    required this.activeWeek,
    required this.onUnitTap,
    this.manny,
    this.mannyUnitId,
    this.currentKey,
    this.showHeader = true,
    this.firstWeek = 1,
  });

  /// Phasen mit ihren Wochen (Spielplan: alle; Eisberg bei zu langer Phase:
  /// eine).
  final List<PhaseView> phases;

  /// Woche der heutigen Einheit; spätere Wochen sind gesperrt. `null`, wenn
  /// nichts mehr dran ist.
  final int? activeWeek;
  final UnitTapCallback onUnitTap;

  /// Manny und die Einheit, in deren Zeile er steht.
  final Widget? manny;
  final String? mannyUnitId;

  /// Schlüssel der Zeile der heutigen Einheit (Scroll-Ziel beim Öffnen).
  final GlobalKey? currentKey;
  final bool showHeader;

  /// Erste gezeigte Woche (Spielplan: die Woche vor der heutigen Einheit,
  /// Brief 7.5); frühere Wochen und Phasen-Abschlüsse davor entfallen.
  final int firstWeek;

  /// Screenreader-Label eines Kästchens: „Woche 5, Tag 2, erledigt“.
  static String boxLabel(WeekView w, UnitView u) {
    final String name = u.kind == UnitKind.weekGoal
        ? S.unitGoalTraining
        : S.tableDay(u.unit.dayNumber);
    final String status = switch (u.state) {
      UnitState.done => S.statusDone,
      UnitState.today => S.todayWord,
      UnitState.skipped => S.statusSkipped,
      UnitState.open => S.statusLocked,
    };
    return S.labelWithValue(
      S.labelWithValue(S.weekTitle(w.week), name),
      status,
    );
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final double scale = MediaQuery.textScalerOf(context)
        .scale(CuraSize.textScaleUnit);
    final bool bigText = scale >= CuraDim.scheduleStackFromScale;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final bool compact = box.maxWidth < CuraDim.scheduleCompactBelowWidth;
        // Zweizeilig (Wochenlabel mit Status über den Kästchen): schmale
        // Geräte und große Schrift. Die Kästchen beginnen dann links, sonst
        // hinter dem Wochenlabel; die Spaltenköpfe folgen derselben Lage.
        final bool twoLine = bigText || compact;
        final double indent = twoLine ? 0 : CuraDim.scheduleLabelWidth;
        final List<Widget> rows = <Widget>[];
        void divider() {
          if (rows.isNotEmpty) {
            rows.add(
              SizedBox(
                height: CuraSize.hairline,
                child: ColoredBox(color: c.hair),
              ),
            );
          }
        }

        for (final PhaseView p in phases) {
          for (final WeekView w in p.weeks) {
            if (w.week < firstWeek) continue;
            divider();
            rows.add(_weekRow(context, c, t, w, indent, twoLine));
          }
          if (p.end.week < firstWeek) continue;
          divider();
          final bool mannyHere = manny != null && mannyUnitId == p.end.id;
          rows.add(
            Builder(
              builder: (BuildContext ctx) => MilestoneRow(
                key: p.end.state == UnitState.today ? currentKey : null,
                phase: p,
                stacked: twoLine,
                manny: mannyHere ? manny : null,
                onPressed: () => onUnitTap(p.end, _rectOf(ctx)),
              ),
            ),
          );
        }

        final Widget head = showHeader
            ? WeekTableHead(twoLine: twoLine)
            : const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            head,
            DecoratedBox(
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
              child: ClipRRect(
                borderRadius: BorderRadius.circular(CuraRadius.card),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: rows,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _weekRow(
    BuildContext context,
    CuraColors c,
    CuraTypography t,
    WeekView w,
    double indent,
    bool twoLine,
  ) {
    final bool current = w.hasToday;
    final bool locked = !current && activeWeek != null && w.week > activeWeek!;
    final bool done = w.nodeState == UnitState.done;
    final UnitView? todayUnit = current
        ? w.trainings.firstWhere((UnitView u) => u.state == UnitState.today)
        : null;
    final String? sub = todayUnit == null
        ? null
        : todayUnit.kind == UnitKind.weekGoal
        ? S.goalToday
        : S.dayToday(todayUnit.unit.dayNumber);
    final bool mannyHere =
        manny != null && w.trainings.any((UnitView u) => u.id == mannyUnitId);

    Widget? status;
    if (done) {
      status = Text(S.statusDone, style: t.secondary.copyWith(color: c.text2));
    } else if (locked) {
      status = Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: CuraSpace.s1,
        children: <Widget>[
          CuraIcon(CuraIcons.lock, color: c.text2, size: CuraDim.lockIcon),
          Text(S.statusLocked, style: t.secondary.copyWith(color: c.text2)),
        ],
      );
    } else {
      // Ausgelassenes vor der aktuellen Woche (E-V3-7, UI-V3-95): Vorrang
      // erledigt, heute, gesperrt; das Wochenlabel bleibt `text1`.
      final String? markText = switch (w.mark) {
        WeekMark.skipped => S.statusSkipped,
        WeekMark.partial => S.statusPartial,
        WeekMark.none => null,
      };
      if (markText != null) {
        status = Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: CuraSpace.s1,
          children: <Widget>[
            CuraIcon(CuraIcons.skip, color: c.text2, size: CuraDim.lockIcon),
            Text(markText, style: t.secondary.copyWith(color: c.text2)),
          ],
        );
      }
    }

    final Text weekText = Text(
      S.weekTitle(w.week),
      style: t.rowLabel.copyWith(color: done ? c.text2 : c.text1),
    );
    final Text? subText = sub == null
        ? null
        : Text(sub, style: t.secondary.copyWith(color: c.text1));

    Widget box(UnitView u) => SizedBox(
      width: CuraDim.scheduleColumn,
      child: Center(
        child: Builder(
          builder: (BuildContext ctx) => DayBox(
            state: u.state,
            kind: u.kind == UnitKind.weekGoal
                ? DayBoxKind.goal
                : DayBoxKind.day,
            semanticLabel: boxLabel(w, u),
            onPressed: () => onUnitTap(u, _rectOf(ctx)),
          ),
        ),
      ),
    );
    final List<Widget> boxes = <Widget>[
      for (final UnitView u in w.trainings) box(u),
    ];

    const EdgeInsets pad = EdgeInsets.symmetric(
      horizontal: CuraDim.scheduleInset,
      vertical: CuraSpace.s1,
    );
    final Widget content;
    if (twoLine || current) {
      // Wochenlabel, Zusatz und Status in einer Zeile, Manny rechts; darunter
      // die Kästchen (Hit-Areas 48 dp, 8 dp Abstand zu Manny und zur Nachbarzeile).
      content = Padding(
        padding: pad,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Expanded(
                  child: Wrap(
                    spacing: CuraSpace.s3,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[weekText, ?subText, ?status],
                  ),
                ),
                if (mannyHere) manny!,
              ],
            ),
            if (mannyHere) const SizedBox(height: CuraSpace.s2),
            Row(
              children: <Widget>[
                SizedBox(width: indent),
                ...boxes,
              ],
            ),
          ],
        ),
      );
    } else {
      content = ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CuraDim.scheduleRowHeight),
        child: Padding(
          padding: pad,
          child: Row(
            children: <Widget>[
              SizedBox(
                width: indent,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[weekText, ?status],
                ),
              ),
              ...boxes,
            ],
          ),
        ),
      );
    }
    final Widget row = current
        ? DecoratedBox(
            decoration: BoxDecoration(color: c.raised),
            child: Stack(
              children: <Widget>[
                content,
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: CuraDim.scheduleBar,
                  child: ColoredBox(color: c.text1),
                ),
              ],
            ),
          )
        : content;
    return KeyedSubtree(key: current ? currentKey : null, child: row);
  }
}

/// Spaltenköpfe „Woche · Tag 1 · Tag 2 · Tag 3 · Ziel“ der Wochentabelle. Der
/// Spielplan hält sie als feste Zeile über der Liste (m4); die Tabelle zeigt
/// sie sonst selbst (`showHeader`). Wachsen nur bis 130 % Schrift mit (E-V3-5).
class WeekTableHead extends StatelessWidget {
  const WeekTableHead({super.key, required this.twoLine});

  /// Zweizeilige Wochenzeilen (schmal oder große Schrift): kein Wochenlabel
  /// links, die Köpfe stehen über den Kästchen am linken Rand.
  final bool twoLine;

  /// Zweizeilig bei Tabellenbreite unter [CuraDim.scheduleCompactBelowWidth]
  /// oder ab [CuraDim.scheduleStackFromScale] Schrift (wie [WeekTable]).
  static bool twoLineFor(double tableWidth, double scale) =>
      scale >= CuraDim.scheduleStackFromScale ||
      tableWidth < CuraDim.scheduleCompactBelowWidth;

  /// Höhe der Zeile bei der Schrift [scaler] (für feste Köpfe in Slivern).
  static double heightFor(BuildContext context) {
    final CuraTypography t = CuraTypography.of(context);
    final TextPainter p = TextPainter(
      text: TextSpan(text: S.tableWeek, style: t.meta),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context)
          .clamp(maxScaleFactor: CuraDim.columnHeadMaxScale),
    )..layout();
    final double h = p.height + CuraSpace.s2;
    p.dispose();
    return h;
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    const double pitch = CuraDim.scheduleColumn;
    final double indent = twoLine ? 0 : CuraDim.scheduleLabelWidth;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        CuraDim.scheduleInset + CuraSize.hairline,
        0,
        CuraDim.scheduleInset,
        CuraSpace.s2,
      ),
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: MediaQuery.textScalerOf(context)
              .clamp(maxScaleFactor: CuraDim.columnHeadMaxScale),
        ),
        child: Row(
          children: <Widget>[
            if (!twoLine)
              SizedBox(
                width: indent,
                child: Text(
                  S.tableWeek,
                  style: t.meta.copyWith(color: c.text2),
                ),
              ),
            for (final String h in <String>[
              S.tableDay(1),
              S.tableDay(2),
              S.tableDay(3),
              S.tableGoal,
            ])
              SizedBox(
                width: pitch,
                child: Center(
                  child: Text(
                    h,
                    textAlign: TextAlign.center,
                    style: t.meta.copyWith(color: c.text2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
