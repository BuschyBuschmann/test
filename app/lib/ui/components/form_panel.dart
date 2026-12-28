// `FormPanel` (Ergänzung 6, 1.3): ein Muster für alle Eingaben außerhalb von
// Seiten. Unter 840 dp ein `CuraSheetRoute` (Radius 20, opak, Kopf mit Titel
// und Schließen, Fußbereich fest); ab 840 dp ein Seitenpanel von rechts, 400 dp
// breit (unter 1200 dp Fensterbreite 360 dp), Radius 12 links, `card` mit
// Haarlinie, Scrim über dem Rest, Öffnen 200 ms von rechts (bei reduzierter
// Bewegung Einblenden). Esc schließt (`maybePop`, ein `PopScope` im Inhalt
// kann es verhindern, etwa für „Änderungen verwerfen?“); der Fokus bleibt in
// der Route und kehrt zum Auslöser zurück ([showFormPanel] mit `trigger`).
import 'package:flutter/material.dart' show Material, MaterialType;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_motion.dart';
import '../routes/cura_sheet_route.dart';
import '../routes/route_focus.dart';
import 'sheet_title_bar.dart';

/// Ab dieser Fensterbreite steht das Panel als Seitenpanel.
bool formPanelIsSide(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= CuraSize.sideNavBreakpoint;

/// Öffnet ein Formular-Panel und gibt den Fokus an [trigger] zurück.
Future<T?> showFormPanel<T>({
  required BuildContext context,
  required String title,
  required WidgetBuilder bodyBuilder,
  WidgetBuilder? footerBuilder,
  bool footerDivider = false,
  String? subtitle,
  FocusNode? trigger,
}) {
  final NavigatorState navigator = Navigator.of(context);
  final Route<T> route = formPanelIsSide(context)
      ? _SidePanelRoute<T>(
          context: context,
          routeLabel: title,
          builder: (BuildContext context) => _SidePanelFrame(
            title: title,
            subtitle: subtitle,
            body: bodyBuilder(context),
            footer: footerBuilder?.call(context),
            footerDivider: footerDivider,
          ),
        )
      : CuraSheetRoute<T>(
          context: context,
          routeLabel: title,
          builder: (BuildContext context) => CuraSheetFrame(
            header: SheetTitleBar(title: title, subtitle: subtitle),
            body: bodyBuilder(context),
            footer: footerBuilder?.call(context),
            footerDivider: footerDivider,
          ),
        );
  return pushReturningFocus<T>(navigator, route, trigger: trigger);
}

class _SidePanelRoute<T> extends PopupRoute<T> {
  _SidePanelRoute({
    required BuildContext context,
    required this.builder,
    required this.routeLabel,
  }) : _scrim = CuraColors.of(context).scrim,
       _reduced = CuraMotion.of(context).reduced,
       _width =
           MediaQuery.sizeOf(context).width < CuraPhysioDim.panelNarrowBelow
           ? CuraPhysioDim.panelWidthNarrow
           : CuraPhysioDim.panelWidth;

  final WidgetBuilder builder;
  final String routeLabel;
  final Color _scrim;
  final bool _reduced;
  final double _width;

  @override
  Color? get barrierColor => _scrim;

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => S.close;

  @override
  Duration get transitionDuration =>
      _reduced ? Duration.zero : CuraMotion.baseDuration;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: routeLabel,
      child: Material(
        type: MaterialType.transparency,
        animationDuration: Duration.zero,
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: SizedBox(
            width: _width,
            height: double.infinity,
            child: CallbackShortcuts(
              bindings: <ShortcutActivator, VoidCallback>{
                const SingleActivator(LogicalKeyboardKey.escape): () =>
                    Navigator.of(context).maybePop(),
              },
              child: FocusScope(autofocus: true, child: builder(context)),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final Animation<double> curved = animation.drive(
      CurveTween(curve: CuraMotion.easing),
    );
    if (_reduced) return child;
    return SlideTransition(
      position: curved.drive(
        Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero),
      ),
      child: child,
    );
  }
}

class _SidePanelFrame extends StatelessWidget {
  const _SidePanelFrame({
    required this.title,
    required this.body,
    this.subtitle,
    this.footer,
    this.footerDivider = false,
  });

  final bool footerDivider;
  final String title;
  final String? subtitle;
  final Widget body;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    const BorderRadiusGeometry shape = BorderRadiusDirectional.horizontal(
      start: Radius.circular(CuraRadius.card),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: CuraShadow.floatingLarge(dark: c.isDark),
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.card,
            border: Border.all(
              color: c.highContrast ? c.text1 : c.cardBorder,
              width: c.highContrast
                  ? CuraSize.controlBorder
                  : CuraSize.hairline,
            ),
          ),
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SheetTitleBar(title: title, subtitle: subtitle),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: CuraSpace.pageMargin,
                    ),
                    child: body,
                  ),
                ),
                if (footer != null && footerDivider)
                  Container(
                    height: CuraSize.hairline,
                    color: c.highContrast ? c.text1 : c.cardBorder,
                  ),
                if (footer != null)
                  Padding(
                    padding: const EdgeInsets.all(CuraSpace.pageMargin),
                    child: footer,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
