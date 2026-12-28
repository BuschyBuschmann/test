// `PhaseTabs` (Design-Brief v3 7.6, E-V3-4; UI-V3-47a): die Reiterreihe
// „Phase 1 · … · Phase n · Ziel“ unter dem Kopf des Eisbergs.
//
// - `Segmented`-Optik: Rahmen `card` 90 % mit Haarlinie über dem Himmel
//   (Hoher Kontrast: deckend mit Rand), Reiter 40 dp sichtbar, Treffer 48 dp,
//   8 dp zwischen den Treffern; der gewählte Reiter `ink`/`onInk`.
// - Geschaffte Phasen tragen ✓, gesperrte ein Schloss, ausgelassene oder
//   teilweise erledigte ↷ mit gestricheltem Rand 1,5 dp (E-V3-7; gewählt ohne
//   Rand); der Zustand steht auch im Screenreader-Label („Phase 2, aktuell,
//   Reiter 2 von 4“, „Phase 1, teilweise erledigt, Reiter 1 von 4“).
// - Tab-Gruppe für den Screenreader (Rolle `SemanticsRole.tab` mit Zustand
//   „ausgewählt“; die Rolle `tabBar` verlangt Tabs als direkte Kinder und
//   verträgt keine Zwischenknoten der Leiste), jeder Reiter
//   ist ein Fokusziel; Pfeiltasten links/rechts wechseln Reiter und Fokus.
// - Passt die Reihe nicht in die Breite (mehr als 4 Phasen, große Schrift,
//   320 dp), scrollt **nur sie** horizontal; der gewählte Reiter wird sichtbar
//   gehalten. Die Seite scrollt nie seitlich.
import 'dart:math' as math;

import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../../l10n/strings_de.dart';
import '../../../logic/path_view_model.dart';
import '../../../theme/cura_colors.dart';
import '../../../theme/cura_component_metrics.dart';
import '../../../theme/cura_icons.dart';
import '../../../theme/cura_metrics.dart';
import '../../../theme/cura_motion.dart';
import '../../../theme/cura_typography.dart';
import '../../components/cura_pressable.dart';
import '../schedule/dashed_border.dart';

/// Schrift der Reiter: `secondary` (14/20), gewählt 600 (Mockup h6: 15 px;
/// so passen vier Reiter mit 8 dp Abstand in 390 dp).
TextStyle tabTextStyle(
  CuraTypography t,
  bool selected, {
  bool compact = false,
}) {
  final TextStyle base = compact ? t.meta : t.secondary;
  return selected ? base.copyWith(fontWeight: FontWeight.w600) : base;
}

/// Bis zu so vielen Reitern (4 Phasen plus „Ziel“) bricht die Reihe um,
/// statt zu scrollen (E-V3-4: Scrollen erst bei mehr als 4 Phasen).
const int kTabsWrapMax = 5;

/// Text des Reiters: „Phase 2“ bzw. „Ziel“.
String phaseTabTitle(PathTab tab) =>
    tab.isGoal ? S.icebergGoalTab : S.icebergPhaseTab(tab.phase!);

/// Zustandswort: geschafft, aktuell, gesperrt, ausgelassen, teilweise erledigt
/// (E-V3-7). [partial] trennt „teilweise erledigt“ von „ausgelassen“ und gilt
/// nur bei `skipped`.
String phaseTabStatus(PathTabState s, {bool partial = false}) => switch (s) {
  PathTabState.done => S.phaseTabDone,
  PathTabState.skipped => partial ? S.phaseTabPartial : S.phaseTabSkipped,
  PathTabState.current => S.statusCurrent,
  PathTabState.locked => S.statusLocked,
};

/// Screenreader-Label eines Reiters ([index] 0-basiert).
String phaseTabSemantics(PathTab tab, int index, int total) => tab.isGoal
    ? S.goalTabLabel(phaseTabStatus(tab.state), index + 1, total)
    : S.phaseTabLabel(
        tab.phase!,
        phaseTabStatus(tab.state, partial: tab.partial),
        index + 1,
        total,
      );

class PhaseTabs extends StatefulWidget {
  const PhaseTabs({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onSelect,
  });

  final List<PathTab> tabs;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  State<PhaseTabs> createState() => _PhaseTabsState();
}

class _PhaseTabsState extends State<PhaseTabs> {
  final ScrollController _scroll = ScrollController();
  List<FocusNode> _focus = <FocusNode>[];
  final List<GlobalKey> _keys = <GlobalKey>[];

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(PhaseTabs old) {
    super.didUpdateWidget(old);
    _sync();
    if (old.selected != widget.selected) _reveal();
  }

  void _sync() {
    final int n = widget.tabs.length;
    if (_focus.length != n) {
      for (final FocusNode f in _focus) {
        f.dispose();
      }
      _focus = <FocusNode>[
        for (int i = 0; i < n; i++) FocusNode(debugLabel: 'Reiter ${i + 1}'),
      ];
      _keys
        ..clear()
        ..addAll(<GlobalKey>[for (int i = 0; i < n; i++) GlobalKey()]);
      _reveal();
    }
  }

  /// Hält den gewählten Reiter in einer scrollenden Reihe sichtbar.
  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      if (_scroll.position.maxScrollExtent <= 0) return;
      final BuildContext? ctx = _keys[widget.selected].currentContext;
      if (ctx == null) return;
      final bool reduced = CuraMotion.of(context).reduced;
      Scrollable.ensureVisible(
        ctx,
        alignment: CuraDim.half,
        duration: reduced ? Duration.zero : CuraMotion.baseDuration,
        curve: CuraMotion.easing,
      );
    });
  }

  @override
  void dispose() {
    for (final FocusNode f in _focus) {
      f.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  void _step(int delta) {
    final int n = widget.tabs.length;
    if (n == 0) return;
    final int focused = _focus.indexWhere((FocusNode f) => f.hasFocus);
    final int from = focused < 0 ? widget.selected : focused;
    final int next = (from + delta).clamp(0, n - 1);
    if (next == from) return;
    widget.onSelect(next);
    _focus[next].requestFocus();
  }

  double _naturalWidth(
    BuildContext context,
    int i,
    CuraTypography t, {
    bool compact = false,
    bool tight = false,
  }) {
    final PathTab tab = widget.tabs[i];
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: phaseTabTitle(tab),
        style: DefaultTextStyle.of(context).style
            .merge(tabTextStyle(t, i == widget.selected, compact: compact)),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final double w = tp.width;
    tp.dispose();
    final bool icon = tab.state != PathTabState.current;
    return math.max(
      CuraSize.touchTarget,
      w +
          2 * (tight ? CuraDim.tabPaddingHTight : CuraDim.tabPaddingH) +
          (icon
              ? CuraDim.tabIcon + (tight ? CuraDim.tabGapTight : CuraSpace.s1)
              : 0) +
          CuraSize.measureSlack,
    );
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final int n = widget.tabs.length;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        const double pad = CuraRadius.segmentPadding;
        final double inner = box.maxWidth - 2 * pad - 2 * CuraSize.hairline;
        final double equal = n == 0
            ? 0
            : (inner - (n - 1) * CuraDim.tabGap) / n;
        // Gleich breite Reiter, wenn alle passen; sonst die natürlichen Breiten
        // plus gleichmäßig verteiltem Rest, wenn ihre Summe passt; sonst mit
        // Schrift `meta` (13 sp, Mindestgröße) noch einmal.
        (bool, bool, List<double>) plan(bool compact, {bool tight = false}) {
          final List<double> natural = <double>[
            for (int i = 0; i < n; i++)
              _naturalWidth(context, i, t, compact: compact, tight: tight),
          ];
          final bool equalFits = natural.every((double w) => w <= equal + 1e-6);
          final double sum = natural.fold<double>(
            0,
            (double a, double w) => a + w,
          );
          final double free = inner - (n - 1) * CuraDim.tabGap - sum;
          final bool fits = equalFits || free >= 0;
          return (
            fits,
            compact,
            <double>[
              for (final double w in natural)
                equalFits
                    ? equal
                    : fits
                    ? w + free / n
                    : math.min(inner, math.max(w, equal)),
            ],
          );
        }

        (bool, bool, List<double>) chosen = plan(false);
        bool tight = false;
        if (!chosen.$1) {
          final (bool, bool, List<double>) small = plan(true);
          if (small.$1) {
            chosen = small;
          } else {
            // Letzte Stufe vor dem Umbruch (F2-4b1-K): `meta` mit engerem
            // Innenabstand und Symbolabstand; belegt: fünf Reiter (4 Phasen
            // plus Ziel) stehen bei 390 dp und Skala 1,0 einzeilig. Bei 320 dp
            // und bei 390 dp mit Skala 1,3 bricht die Reihe weiter um.
            final (bool, bool, List<double>) snug = plan(true, tight: true);
            if (snug.$1) {
              chosen = snug;
              tight = true;
            }
          }
        }
        final bool fits = chosen.$1;
        final bool compact = chosen.$2;
        final List<double> widths = chosen.$3;
        final List<Widget> tabs = <Widget>[
          for (int i = 0; i < n; i++)
            SizedBox(
              key: _keys[i],
              width: widths[i],
              child: _Tab(
                tab: widget.tabs[i],
                selected: i == widget.selected,
                label: phaseTabSemantics(widget.tabs[i], i, n),
                focusNode: _focus[i],
                compact: compact,
                tight: tight,
                onPressed: () => widget.onSelect(i),
              ),
            ),
        ];
        // Passt die Reihe nicht: bei mehr als 4 Phasen scrollt sie horizontal
        // (E-V3-4); bis 4 Phasen (große Schrift, 320 dp) bricht sie in Zeilen
        // um, damit jeder Reiter ohne Scrollen sichtbar bleibt.
        final bool scrolls = !fits && n > kTabsWrapMax;
        final Widget row = Semantics(
          container: true,
          explicitChildNodes: true,
          child: fits || scrolls
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (int i = 0; i < n; i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: CuraDim.tabGap),
                      tabs[i],
                    ],
                  ],
                )
              : SizedBox(
                  width: inner,
                  child: Wrap(
                    spacing: CuraDim.tabGap,
                    runSpacing: CuraDim.tabGap,
                    children: tabs,
                  ),
                ),
        );
        // Mit einem ausgelassenen Reiter steht der Rahmen deckend: Der
        // gestrichelte Rand (`control`, 3,6:1 auf `card`) fiele sonst, mit
        // 10 % Himmel darunter, im dunklen Thema über Tageshimmel und im
        // hellen über Nacht auf 2,8 bis 2,9:1 (F2-4b1-7; UI-V3-86 verlangt
        // 3:1). Ohne ausgelassenen Reiter bleibt der Rahmen wie bisher.
        final bool anySkipped = widget.tabs.any(
          (PathTab t) => t.state == PathTabState.skipped,
        );
        final Color frame = c.highContrast || anySkipped
            ? c.card
            : c.card.withValues(alpha: CuraDim.tabFrameAlpha);
        return Focus(
          canRequestFocus: false,
          skipTraversal: true,
          includeSemantics: false,
          onKeyEvent: (FocusNode _, KeyEvent event) {
            if (event is! KeyDownEvent) return KeyEventResult.ignored;
            if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
              _step(1);
              return KeyEventResult.handled;
            }
            if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
              _step(-1);
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: frame,
              borderRadius: BorderRadius.circular(CuraRadius.segmentFrame),
              border: Border.all(
                color: c.highContrast ? c.cardBorder : c.hair,
                width: c.highContrast
                    ? CuraSize.controlBorder
                    : CuraSize.hairline,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: pad),
              child: !scrolls
                  ? row
                  : SingleChildScrollView(
                      controller: _scroll,
                      scrollDirection: Axis.horizontal,
                      child: row,
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.tab,
    required this.selected,
    required this.label,
    required this.focusNode,
    required this.onPressed,
    this.compact = false,
    this.tight = false,
  });

  final PathTab tab;
  final bool selected;
  final String label;
  final FocusNode focusNode;
  final VoidCallback onPressed;
  final bool compact;
  final bool tight;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool sel = selected;
    final Color ink = sel ? c.onInk : c.text2;
    final CuraIconData? icon = switch (tab.state) {
      PathTabState.done => CuraIcons.check,
      PathTabState.skipped => CuraIcons.skip,
      PathTabState.locked => CuraIcons.lock,
      PathTabState.current => null,
    };
    // Ausgelassen oder teilweise erledigt (E-V3-7, 3.1): nicht gewählt mit
    // gestricheltem Rand 1,5 dp `control`; gewählt ohne Rand (die Füllung zeigt
    // die Wahl, das Symbol den Zustand).
    final bool dashed = tab.state == PathTabState.skipped && !sel;
    // Ein Knoten mit Tab-Rolle: `CuraPressable` trägt Rolle, Label, Zustand
    // „ausgewählt“, Tipp und Fokus.
    return CuraPressable(
      role: SemanticsRole.tab,
      onPressed: onPressed,
      focusNode: focusNode,
      selected: sel,
      semanticLabel: label,
      ringRadius: CuraRadius.segmentInner,
      builder: (BuildContext context, bool pressed) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CuraSize.touchTarget),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: CuraRadius.segmentPadding,
          ),
          child: _DashedIf(
            dashed: dashed,
            color: c.control,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: sel ? c.ink : null,
                borderRadius: BorderRadius.circular(CuraRadius.segmentInner),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: CuraDim.segmentVisible,
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: tight
                        ? CuraDim.tabPaddingHTight
                        : CuraDim.tabPaddingH,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      if (icon != null) ...<Widget>[
                        CuraIcon(
                          icon,
                          color: ink,
                          size: CuraDim.tabIcon,
                          scaleWithText: false,
                        ),
                        SizedBox(
                          width: tight ? CuraDim.tabGapTight : CuraSpace.s1,
                        ),
                      ],
                      Flexible(
                        child: Text(
                          phaseTabTitle(tab),
                          textAlign: TextAlign.center,
                          style: tabTextStyle(
                            t,
                            sel,
                            compact: compact,
                          ).copyWith(color: ink),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Gestrichelter Rand 1,5 dp um die sichtbare Fläche eines ausgelassenen
/// Reiters (E-V3-7, 3.1); sonst unverändert das Kind.
class _DashedIf extends StatelessWidget {
  const _DashedIf({
    required this.dashed,
    required this.color,
    required this.child,
  });

  final bool dashed;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => dashed
      ? DashedBorder(
          color: color,
          radius: CuraRadius.segmentInner,
          strokeWidth: CuraSize.controlBorder,
          child: child,
        )
      : child;
}
