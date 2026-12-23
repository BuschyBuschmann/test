// `PhysioShell` (Ergänzung 6, 2): der Rahmen des angemeldeten Physio-Bereichs.
// Unter 840 dp die Leiste (`BottomNav`, vier Ziele), ab 840 dp die
// Seitenleiste (`SideNav`, 240 dp) und der Inhalt höchstens 1200 dp mittig.
// Die Seiten laufen in einem eigenen `Navigator`: Zielwechsel ersetzen den
// Stapel (mit Rückfrage bei ungespeicherten Änderungen), Unterseiten werden
// daraufgelegt. Am Handy fehlt die Leiste auf Neuer Patient, Zugangsanzeige,
// Plan und Akte (Vollbild) und bei geöffneter Tastatur; am Rechner bleibt die
// Seitenleiste überall. Tab-Reihenfolge am Rechner: „Zum Inhalt springen“,
// Seitenleiste, Inhalt (rückwärts mit Umschalt); am Handy Inhalt, dann Leiste.
//
// Browser- und System-Zurück gehen erst an den Inhalts-Navigator (samt Rückfrage
// seiner Seiten), erst am Anfang des Stapels verlassen sie die App. Während ein
// Schreibvorgang läuft (`PhysioUnsavedGuard.isBusy`), wechselt kein Ziel.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../ui/components/bottom_nav.dart';
import '../../ui/components/cura_pressable.dart';
import '../../ui/components/cura_snackbar.dart';
import '../../ui/components/side_nav.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_typography.dart';
import '../account/account_page.dart';
import '../exercises/exercise_list_page.dart';
import '../patients/patient_list_page.dart';
import '../state/physio_scope.dart';
import 'physio_chrome.dart';
import 'physio_routes.dart';
import 'placeholder_pages.dart';

class PhysioShell extends StatefulWidget {
  const PhysioShell({
    super.key,
    this.initial = PhysioDestination.patients,
    this.covered = false,
  });

  final PhysioDestination initial;

  /// Die Anmeldung liegt über der Shell (Sitzung abgelaufen): Zurück darf die
  /// verdeckte Seite nicht schließen und ihren Entwurf nicht verlassen.
  final bool covered;

  @override
  State<PhysioShell> createState() => _PhysioShellState();
}

class _PhysioShellState extends State<PhysioShell> {
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>(
    debugLabel: 'Physio-Inhalt',
  );
  final GlobalKey _contentKey = GlobalKey(debugLabel: 'Physio-Inhalt-Rahmen');
  final SnackbarController _snackbars = SnackbarController();
  final PhysioUnsavedGuard _guard = PhysioUnsavedGuard();
  final PhysioFooterHeight _footer = PhysioFooterHeight();
  // Gemessene Höhe der sichtbaren Snackbar (0: keine): Seiten lassen am Ende
  // so viel Platz, damit sie nichts verdeckt.
  final ValueNotifier<double> _snackbarHeight = ValueNotifier<double>(0);
  // Am Rand des Inhalts führt Tab weiter in die Navigation der Shell.
  final FocusScopeNode _contentScope = FocusScopeNode(
    debugLabel: 'Physio-Inhalt',
    traversalEdgeBehavior: TraversalEdgeBehavior.parentScope,
  );
  final ValueNotifier<String?> _topName = ValueNotifier<String?>(null);
  late final _TopRouteObserver _observer = _TopRouteObserver(_topName);
  late PhysioDestination _dest = widget.initial;

  @override
  void dispose() {
    _observer.dispose();
    _snackbars.dispose();
    _contentScope.dispose();
    _footer.dispose();
    _snackbarHeight.dispose();
    _topName.dispose();
    super.dispose();
  }

  Route<void> _rootRoute(BuildContext context, PhysioDestination d) =>
      physioRoute<void>(
        context,
        PhysioRoutes.of(d),
        (BuildContext context) => switch (d) {
          PhysioDestination.patients => const PatientListPage(),
          PhysioDestination.exercises => const ExerciseListPage(),
          PhysioDestination.messages => const MessagesPage(),
          PhysioDestination.account => const AccountPage(),
        },
      );

  Future<void> _select(PhysioDestination d) async {
    final NavigatorState? nav = _navKey.currentState;
    if (nav == null) return;
    final bool atRoot = !nav.canPop();
    if (d == _dest && atRoot) return;
    // Der Server speichert gerade: weder wechseln noch „Verwerfen“ anbieten.
    // Rückmeldung, damit der Tipp nicht folgenlos wirkt (die Snackbar ist
    // eine Live-Region und wird vorgelesen).
    if (_guard.isBusy) {
      _snackbars.show(const CuraSnackbarMessage(text: SP.navBusy));
      return;
    }
    if (_guard.hasUnsavedChanges) {
      final bool ok = await askPhysioDiscard(
        context,
        message: _guard.unsavedMessage,
      );
      if (!ok || !mounted || _guard.isBusy) return;
    }
    _snackbars.close();
    setState(() => _dest = d);
    nav.pushAndRemoveUntil<void>(_rootRoute(nav.context, d), (_) => false);
  }

  List<BottomNavItem> _navItems() => <BottomNavItem>[
    BottomNavItem(icon: CuraIcons.users, label: SP.navPatients),
    BottomNavItem(icon: CuraIcons.dumbbell, label: SP.navExercises),
    BottomNavItem(icon: CuraIcons.chat, label: SP.navChats),
    BottomNavItem(icon: CuraIcons.user, label: SP.navAccount),
  ];

  List<SideNavItem> _sideItems() => <SideNavItem>[
    SideNavItem(
      icon: CuraIcons.users,
      label: SP.navPatients,
      selectedLabel: SP.navCurrent(SP.navPatients),
    ),
    SideNavItem(
      icon: CuraIcons.dumbbell,
      label: SP.navExercises,
      selectedLabel: SP.navCurrent(SP.navExercises),
    ),
    SideNavItem(
      icon: CuraIcons.chat,
      label: SP.navChats,
      selectedLabel: SP.navCurrent(SP.navChats),
    ),
    SideNavItem(
      icon: CuraIcons.user,
      label: SP.navAccount,
      selectedLabel: SP.navCurrent(SP.navAccount),
    ),
  ];

  void _skipToContent() {
    _contentScope.requestFocus();
    if (_contentScope.focusedChild == null) _contentScope.nextFocus();
  }

  /// Zurück des Browsers bzw. Systems: wie „Zurück“ in der App (Brief 2.3).
  void _onSystemBack() {
    if (widget.covered) return;
    _navKey.currentState?.maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final String practice = PhysioScope.of(context).profile?.practiceName ?? '';
    final double keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final bool wide = box.maxWidth >= CuraSize.sideNavBreakpoint;
        final Widget content = KeyedSubtree(
          key: _contentKey,
          child: FocusScope(
            node: _contentScope,
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  // Eigene Semantik-Grenze: Die Schranke (`ModalBarrier`) der
                  // Routen blockiert sonst die Semantik der früher gemalten
                  // Seitenleiste neben dem Navigator; sie fehlte im
                  // Zugänglichkeitsbaum (Befund F2-7e).
                  child: Semantics(
                    container: true,
                    explicitChildNodes: true,
                    child: Navigator(
                      key: _navKey,
                      // Panels und Dialoge halten den Fokus; Seiten geben ihn
                      // am Rand weiter (siehe `physioRoute`).
                      routeTraversalEdgeBehavior:
                          TraversalEdgeBehavior.closedLoop,
                      observers: <NavigatorObserver>[_observer],
                      onGenerateInitialRoutes: (
                        NavigatorState nav,
                        String name,
                      ) => <Route<void>>[_rootRoute(nav.context, _dest)],
                    ),
                  ),
                ),
                Positioned.fill(
                  child: ListenableBuilder(
                    listenable: _footer,
                    builder: (BuildContext context, _) => SnackbarHost(
                      controller: _snackbars,
                      // Über dem festen Fußknopf, nicht darauf.
                      bottomOffset: _footer.value,
                      onHeightChanged: (double h) {
                        if (mounted) _snackbarHeight.value = h;
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        final Widget body = wide
            ? Stack(
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _TabGroup(
                        order: 2,
                        child: SideNav(
                          items: _sideItems(),
                          selectedIndex: _dest.index,
                          onSelected: (int i) =>
                              _select(PhysioDestination.values[i]),
                          groupLabel: SP.navGroupLabel,
                          brand: SP.brandName,
                          role: SP.brandRole,
                          practice: practice.isEmpty ? null : practice,
                        ),
                      ),
                      Expanded(child: _TabGroup(order: 3, child: content)),
                    ],
                  ),
                  PositionedDirectional(
                    top: CuraSpace.s2,
                    start: CuraSpace.s2,
                    child: _TabGroup(
                      order: 1,
                      child: _SkipLink(onActivate: _skipToContent),
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(child: _TabGroup(order: 1, child: content)),
                  ValueListenableBuilder<String?>(
                    valueListenable: _topName,
                    builder: (BuildContext context, String? name, _) {
                      final bool show =
                          !PhysioRoutes.hidesNavOnPhone(name) && keyboard <= 0;
                      if (!show) return const SizedBox.shrink();
                      return _TabGroup(
                        order: 2,
                        child: BottomNav(
                          items: _navItems(),
                          selectedIndex: _dest.index,
                          onSelected: (int i) =>
                              _select(PhysioDestination.values[i]),
                        ),
                      );
                    },
                  ),
                ],
              );
        return PhysioShellScope(
          wide: wide,
          keyboardVisible: keyboard > 0,
          snackbars: _snackbars,
          guard: _guard,
          footerHeight: _footer,
          snackbarHeight: _snackbarHeight,
          child: NavigatorPopHandler<Object?>(
            onPopWithResult: (Object? _) => _onSystemBack(),
            child: ColoredBox(
              color: c.page,
              child: Padding(
                padding: EdgeInsets.only(bottom: keyboard),
                child: MediaQuery.removeViewInsets(
                  context: context,
                  removeBottom: true,
                  child: FocusTraversalGroup(
                    policy: OrderedTraversalPolicy(),
                    child: body,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Ein Block der Tab-Reihenfolge (Skip-Link, Navigation, Inhalt): innen gilt
/// die Lesereihenfolge.
class _TabGroup extends StatelessWidget {
  const _TabGroup({required this.order, required this.child});

  final double order;
  final Widget child;

  @override
  Widget build(BuildContext context) => FocusTraversalOrder(
    order: NumericFocusOrder(order),
    child: FocusTraversalGroup(child: child),
  );
}

/// Merkt sich den Namen der obersten Route des Inhalts-Navigators.
class _TopRouteObserver extends NavigatorObserver {
  _TopRouteObserver(this._name);

  final ValueNotifier<String?> _name;
  bool _disposed = false;

  /// Nach dem Abbau des Rahmens darf kein Frame-Callback mehr schreiben.
  void dispose() => _disposed = true;

  void _set(Route<dynamic>? route) {
    // Dialoge und Sheets sind keine Seiten: Sie dürfen die Leiste der Seite
    // darunter nicht ändern (sonst erschiene sie am Handy über dem Plan-Editor
    // und der Akte, sobald ein Panel oder Dialog aufgeht).
    if (route is PopupRoute<dynamic>) return;
    final String? name = route?.settings.name;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed) return;
      if (_name.value != name) _name.value = name;
    });
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _set(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute<dynamic>) return;
    _set(previousRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute<dynamic>) return;
    _set(previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _set(newRoute);
}

/// „Zum Inhalt springen“: nur bei Fokus sichtbar (48 dp, `card` mit Rand),
/// sonst unsichtbar, aber erster Tab-Stopp.
class _SkipLink extends StatefulWidget {
  const _SkipLink({required this.onActivate});

  final VoidCallback onActivate;

  @override
  State<_SkipLink> createState() => _SkipLinkState();
}

class _SkipLinkState extends State<_SkipLink> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (bool f) => setState(() => _focused = f),
      // Unsichtbar bis zum Fokus, aber im Zugänglichkeitsbaum: Ohne
      // `alwaysIncludeSemantics` fehlte der Link dort (Befund F2-7e).
      child: IgnorePointer(
        ignoring: !_focused,
        child: Opacity(
          opacity: _focused ? 1 : 0,
          alwaysIncludeSemantics: true,
          child: CuraPressable(
            onPressed: widget.onActivate,
            semanticLabel: SP.skipToContent,
            ringRadius: CuraRadius.control,
            builder: (BuildContext context, bool pressed) => ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: CuraPhysioDim.skipLinkHeight,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(CuraRadius.control),
                  border: Border.all(
                    color: c.control,
                    width: CuraSize.controlBorder,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: CuraSpace.s4,
                    vertical: CuraSpace.s2,
                  ),
                  child: Center(
                    widthFactor: 1,
                    child: Text(
                      SP.skipToContent,
                      style: t.bodyStrong.copyWith(color: c.text1),
                    ),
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
