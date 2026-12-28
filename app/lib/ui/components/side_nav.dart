// `SideNav` (Design-Brief v3 4; Ergänzung 6, 2.2): Seitenleiste des
// Physio-Bereichs ab 840 dp, 240 dp breit (wächst ab Schrift 130 % bis 280 dp
// bei 150 %), `card`, Haarlinie rechts. Kopf mit
// Wortmarke, Rolle und Praxisname (bricht um), darunter die Ziele: Zeile 48 dp
// Hit (Optik 40 dp), Symbol 20 dp links, Label `bodyStrong`. Aktiv: Fläche
// `raised`, Balken 3 dp links in `text1`, Gewicht 600; inaktiv: Hover Fläche
// `raised`, Fokus Ring 3 dp. Labels brechen um (nie abgeschnitten, auch bei
// 200 %). Pfeil auf und ab wechseln den Fokus zwischen den Zielen, Tab
// durchläuft sie ebenfalls. Texte kommen vom Aufrufer (Regel 8).
import 'dart:ui' show SemanticsRole;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'cura_pressable.dart';

class SideNavItem {
  const SideNavItem({
    required this.icon,
    required this.label,
    required this.selectedLabel,
  });

  final CuraIconData icon;
  final String label;

  /// Screenreader-Label des aktiven Ziels („Patienten, aktuell“).
  final String selectedLabel;
}

class SideNav extends StatefulWidget {
  const SideNav({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.groupLabel,
    required this.brand,
    this.role,
    this.practice,
  }) : assert(items.length >= 2);

  final List<SideNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Name der Navigation („Hauptnavigation“).
  final String groupLabel;

  /// Wortmarke („CuraOne“), Rolle („Physio“) und Praxisname im Kopf.
  final String brand;
  final String? role;
  final String? practice;

  @override
  State<SideNav> createState() => _SideNavState();
}

class _SideNavState extends State<SideNav> {
  late List<FocusNode> _nodes;

  @override
  void initState() {
    super.initState();
    _nodes = _makeNodes(widget.items.length);
  }

  List<FocusNode> _makeNodes(int n) => <FocusNode>[
    for (int i = 0; i < n; i++) FocusNode(debugLabel: 'SideNav $i'),
  ];

  @override
  void didUpdateWidget(SideNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) {
      for (final FocusNode n in _nodes) {
        n.dispose();
      }
      _nodes = _makeNodes(widget.items.length);
    }
  }

  @override
  void dispose() {
    for (final FocusNode n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final int delta = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowDown => 1,
      LogicalKeyboardKey.arrowUp => -1,
      _ => 0,
    };
    final bool home = event.logicalKey == LogicalKeyboardKey.home;
    final bool end = event.logicalKey == LogicalKeyboardKey.end;
    if (delta == 0 && !home && !end) return KeyEventResult.ignored;
    final int n = _nodes.length;
    final int current = _nodes.indexWhere((FocusNode f) => f.hasFocus);
    final int next = home
        ? 0
        : end
        ? n - 1
        : (current < 0 ? 0 : (current + delta + n) % n);
    _nodes[next].requestFocus();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return SizedBox(
      width: CuraPhysioDim.sideNavWidthFor(
        MediaQuery.textScalerOf(context).scale(CuraSize.textScaleUnit),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.card,
          border: Border(
            right: BorderSide(
              color: c.cardBorder,
              width: c.highContrast
                  ? CuraSize.controlBorder
                  : CuraSize.hairline,
            ),
          ),
        ),
        child: SafeArea(
          right: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(CuraSpace.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Semantics(
                  container: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        widget.brand,
                        style: t.title.copyWith(color: c.text1),
                      ),
                      if (widget.role != null)
                        Text(
                          widget.role!,
                          style: t.meta.copyWith(color: c.text2),
                        ),
                      if (widget.practice != null)
                        Text(
                          widget.practice!,
                          style: t.secondary.copyWith(color: c.text2),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: CuraSpace.s6),
                Semantics(
                  container: true,
                  explicitChildNodes: true,
                  role: SemanticsRole.navigation,
                  label: widget.groupLabel,
                  child: Focus(
                    canRequestFocus: false,
                    skipTraversal: true,
                    onKeyEvent: _onKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (int i = 0; i < widget.items.length; i++)
                          _SideNavRow(
                            item: widget.items[i],
                            selected: i == widget.selectedIndex,
                            focusNode: _nodes[i],
                            onPressed: () => widget.onSelected(i),
                          ),
                      ],
                    ),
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

class _SideNavRow extends StatefulWidget {
  const _SideNavRow({
    required this.item,
    required this.selected,
    required this.focusNode,
    required this.onPressed,
  });

  final SideNavItem item;
  final bool selected;
  final FocusNode focusNode;
  final VoidCallback onPressed;

  @override
  State<_SideNavRow> createState() => _SideNavRowState();
}

class _SideNavRowState extends State<_SideNavRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool selected = widget.selected;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: CuraPressable(
        onPressed: widget.onPressed,
        focusNode: widget.focusNode,
        selected: selected,
        ringRadius: CuraRadius.control,
        semanticLabel: selected ? widget.item.selectedLabel : widget.item.label,
        builder: (BuildContext context, bool pressed) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: CuraSize.touchTarget),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: CuraPhysioDim.sideNavRowVisible,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: selected || _hover || pressed ? c.raised : null,
                  borderRadius: BorderRadius.circular(CuraRadius.control),
                  border: selected && c.highContrast
                      ? Border.all(
                          color: c.text1,
                          width: CuraSize.controlBorder,
                        )
                      : null,
                ),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      SizedBox(
                        width: CuraPhysioDim.sideNavBarWidth,
                        child: selected ? ColoredBox(color: c.text1) : null,
                      ),
                      const SizedBox(width: CuraSpace.s3),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: CuraSpace.s2,
                        ),
                        child: CuraIcon(
                          widget.item.icon,
                          color: c.text1,
                          size: CuraIconSize.row,
                          maxScaled: CuraPhysioDim.sideNavIconMaxScaled,
                        ),
                      ),
                      const SizedBox(width: CuraSpace.s3),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: CuraSpace.s2,
                          ),
                          child: Text(
                            widget.item.label,
                            style: (selected ? t.bodyStrong : t.body).copyWith(
                              color: c.text1,
                              fontWeight: selected ? FontWeight.w600 : null,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: CuraSpace.s2),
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
