// `BottomNav` (Design-Brief v3 4, 5.1): Leiste 80 dp inklusive Safe Area unten,
// `card`, Haarlinie oben, opak (kein Blur). Ziele mit Symbol (24) und Label
// (`meta`, wächst bis 130 %); aktiv: Label und Symbol `text1`, Balken
// 32 × 3 dp oben; inaktiv `text3`. Chats-Zähler als Zahl im Feld `error`.
// Sichtbarkeit je Route steuert der Aufrufer (V3-3).
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'cura_pressable.dart';

class BottomNavItem {
  const BottomNavItem({
    required this.icon,
    required this.label,
    this.badge = 0,
  });

  final CuraIconData icon;
  final String label;

  /// Ungelesen-Zähler (0 = keiner).
  final int badge;
}

class BottomNav extends StatelessWidget {
  const BottomNav({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  }) : assert(items.length >= 2);

  final List<BottomNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Höhe der Leiste samt Safe Area unten: Grundlage der Scroll-Reserven der
  /// Ziele (Brief 7: Leiste plus 16 dp).
  static double occupiedHeight(BuildContext context) {
    final double inset = MediaQuery.paddingOf(context).bottom;
    // Das Symbol wächst mit der Systemschrift; die Leiste wächst mit.
    final double grow =
        CuraIcon.scaledSize(context, CuraIconSize.nav) - CuraIconSize.nav;
    return CuraSize.bottomNavHeight > CuraDim.navContentMin + inset
        ? CuraSize.bottomNavHeight + grow
        : CuraDim.navContentMin + inset + grow;
  }

  /// Schrift auf dem Zähler: auf `error` lesbar (hell Weiß, dunkel `page`).
  static Color onError(CuraColors c) => c.isDark ? c.page : c.onLead;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final double inset = MediaQuery.paddingOf(context).bottom;
    final double height = occupiedHeight(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.card,
          border: Border(
            top: BorderSide(
              color: c.cardBorder,
              width: c.highContrast
                  ? CuraSize.controlBorder
                  : CuraSize.hairline,
            ),
          ),
        ),
        child: SizedBox(
          height: height,
          child: Padding(
            padding: EdgeInsets.only(bottom: inset),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int i = 0; i < items.length; i++)
                  // 4 dp je Seite: zwischen zwei Zielen bleiben 8 dp (Brief 3.3).
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: CuraSpace.s1,
                      ),
                      child: _NavCell(
                        item: items[i],
                        selected: i == selectedIndex,
                        onPressed: () => onSelected(i),
                        colors: c,
                        type: t,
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

class _NavCell extends StatelessWidget {
  const _NavCell({
    required this.item,
    required this.selected,
    required this.onPressed,
    required this.colors,
    required this.type,
  });

  final BottomNavItem item;
  final bool selected;
  final VoidCallback onPressed;
  final CuraColors colors;
  final CuraTypography type;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = colors;
    final Color ink = selected ? c.text1 : c.text3;
    final String label = item.badge > 0
        ? S.navUnread(item.label, item.badge)
        : item.label;
    return CuraPressable(
      onPressed: onPressed,
      selected: selected,
      semanticLabel: label,
      ringRadius: CuraRadius.control,
      builder: (BuildContext context, bool pressed) => Column(
        children: <Widget>[
          SizedBox(
            height: CuraDim.navBarHeight,
            width: CuraDim.navBarWidth,
            child: selected ? ColoredBox(color: c.text1) : null,
          ),
          const Spacer(),
          Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              CuraIcon(item.icon, color: ink, size: CuraIconSize.nav),
              if (item.badge > 0)
                PositionedDirectional(
                  start: CuraIconSize.nav - CuraSpace.s2,
                  top: -CuraSpace.s1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: CuraDim.navBadge,
                      minHeight: CuraDim.navBadge,
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: c.error,
                        borderRadius: BorderRadius.circular(CuraRadius.tile),
                      ),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: CuraSpace.s1,
                          ),
                          child: Text(
                            S.countLabel(item.badge),
                            style: type.meta.copyWith(
                              color: BottomNav.onError(c),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: MediaQuery.textScalerOf(context)
                  .clamp(maxScaleFactor: CuraDim.navLabelMaxScale),
            ),
            child: Text(
              item.label,
              textAlign: TextAlign.center,
              style: type.meta.copyWith(
                color: ink,
                fontWeight: selected ? FontWeight.w600 : null,
              ),
            ),
          ),
          const Spacer(),
        ],
      ),
    );
  }
}
