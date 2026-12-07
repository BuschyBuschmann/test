// `HomeShell` (Design-Brief v3 5.1; Plan 3.3, 4.1, 4.3, 4.6): die Home-Route
// mit den vier Zielen Pfad, Heute, Chats und Profil in einem `IndexedStack`
// (Scroll-Position und Zustand bleiben je Ziel erhalten), der opaken Leiste
// (`BottomNav`) und dem Snackbar-Host. Jedes Ziel läuft in `TickerMode`: das
// inaktive hält keine Animation (UI-8) und nimmt weder Fokus noch Semantik an.
//
// - Startziel ist **Heute** (Nutzerentscheidung 2026-11-30; bisher Pfad).
// - Die Ziele sind eine Liste ([HomeDestination]): ein fünftes Ziel (Feed, ab
//   Ausschnitt 4) kommt an Position 3 dazu, indem ein Eintrag in den Enum, in
//   [HomeShellState._item] und in [HomeShellState._page] tritt; bis dahin gibt
//   es kein Feed-Ziel und keinen Platzhalter (V2-15).
// - Leiste (Brief 5.1): sichtbar nur auf der Home-Route, immer opak (kein
//   Blur, keine Ruhe/Aktiv-Zustände). Session, Chat-Vollbilder, Onboarding,
//   Sheets und Dialoge sind Routen **über** der Home-Route: sie decken die
//   Leiste ab (Scrim, keine Semantik, kein Fokus; V2-19).
// - Grund: `page` einfarbig (Eisberg und Spielplan bringen ihre eigene Fläche
//   mit).
// - Zurück (Android-Taste, Browser-Zurück; RF-N10): auf Heute verlässt es die
//   App (`SystemNavigator.pop`; auf iOS und im Web wirkungslos); aus Pfad,
//   Chats und Profil führt es zu Heute, auf dem Pfad erst eine sichtbare
//   Manny-Blase bzw. einen `NodeHint` schließend. Sheets und Dialoge schließt
//   ihre eigene Route.
// - Tageswechsel (Ergänzung 1, 3.4; Plan 4.6): geprüft beim Fortsetzen der App
//   (`AppLifecycleListener.onResume`) und bei jedem Zielwechsel. Reihenfolge:
//   Zustand anwenden (Controller), alle Heute-Routen schließen und das Ende der
//   Entfernung abwarten, dann prüfen, ob Heute aktiv **und** die Home-Route
//   oberste Route ist; nur dann Snackbar „Neuer Tag, neues Programm“ und
//   Ansage.
// - Zielwechsel beendet das Rückgängig-Fenster, den `NodeHint` und die Snackbar;
//   verlässt man den Pfad, schließt auch die Blase (zählt als gezeigt).
// - Manny-Zugang (Brief 5.1, 6): **kein schwebender Knopf mehr.** Tipp auf
//   Manny (Pfad, Heute, Abschluss) und der angeheftete Eintrag in Chats öffnen
//   den Manny-Chat ([openChat]). Bis V3-7 steht auf Heute noch der Knopf in der
//   Primärbutton-Reihe des Tabs.
// - Öffnen von Manny-Chat und Beispiel-Chats ([openFullscreen]): vorher das
//   Rückgängig-Fenster beenden, `NodeHint` und Blase schließen (zählt als
//   gezeigt) und die Snackbar schließen; nach dem Schließen der Route kehrt der
//   Fokus an den auslösenden Knopf bzw. die Zeile zurück (A-38).
// - Pfad (U3a): `PathScreen`. Der Ladezustand kommt aus der `PathSource`;
//   „Nochmal versuchen“ bereitet den Pfad erneut vor. Escape und Zurück
//   schließen zuerst Blase und Hinweis ([dismissPathOverlays]).
// - Deine Daten (U4): [openDataSheet] öffnet das Sheet über der Home-Route (die
//   Leiste bleibt darunter, unter dem Scrim); der Fokus kehrt an das Symbol in
//   der Kopf-Karte des Pfads ([dataButtonFocus]) bzw. die Profil-Zeile zurück.
// - Heute (U3b): `TodayScreen` baut die Primärbutton-Reihe selbst (nur im
//   Standard-Zustand, A-43) und meldet deren gemessene Höhe über
//   [todayGroupHeight]: die Snackbar auf Heute steht 12 dp über der Reihe.
//   Laden und Fehler kommen wie beim Pfad aus einer Quelle (`TodaySource`). Der
//   Tageswechsel schließt Snackbar, Rückgängig-Fenster und alle Heute-Routen,
//   bevor er die Bedingung prüft ([dayChanged]).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../l10n/strings_de.dart';
import '../../state/app_controller.dart';
import '../../state/app_scope.dart';
import '../../state/session_scope.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/tokens.dart';
import '../components/cura_snackbar.dart';
import '../components/bottom_nav.dart';
import '../components/probe_keys.dart';
import '../components/screen_frame.dart';
import '../data_sheet/data_sheet.dart';
import '../profile/profile_screen.dart';
import '../routes/app_routes.dart';
import '../messages/chats_screen.dart';
import '../path/path_screen.dart';
import '../path/path_source.dart';
import '../routes/route_focus.dart';
import '../today/bound_today_placeholder.dart';
import '../today/today_screen.dart';
import '../today/today_source.dart';
import 'today_route_registry.dart';

/// Ziele der Leiste in ihrer Reihenfolge (V2-15). Ein Eintrag steht für Symbol,
/// Label und Seite; die Position ist der Index im Enum.
enum HomeDestination { path, today, chats, profile }

/// Indizes der Ziele der Home-Route. Sie folgen der Reihenfolge von
/// [HomeDestination] (kommt Feed an Position 3 dazu, rücken Chats und Profil
/// von selbst nach).
abstract final class HomeTab {
  static int get path => HomeDestination.path.index;
  static int get today => HomeDestination.today.index;
  static int get chats => HomeDestination.chats.index;
  static int get profile => HomeDestination.profile.index;
}

/// Stellt Tabs, Snackbar und das Register der Heute-Routen bereit.
class HomeShellScope extends InheritedWidget {
  const HomeShellScope({
    super.key,
    required this.shell,
    required this.tab,
    required super.child,
  });

  final HomeShellState shell;

  /// Aktiver Tab; Abhängige bauen bei einem Wechsel neu.
  final int tab;

  static HomeShellState of(BuildContext context) {
    final HomeShellScope? scope = context
        .dependOnInheritedWidgetOfExactType<HomeShellScope>();
    assert(scope != null, 'Kein HomeShell im Widget-Baum');
    return scope!.shell;
  }

  static HomeShellState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HomeShellScope>()?.shell;

  @override
  bool updateShouldNotify(HomeShellScope oldWidget) => tab != oldWidget.tab;
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => HomeShellState();
}

class HomeShellState extends State<HomeShell> {
  final SnackbarController snackbar = SnackbarController();
  final TodayRouteRegistry todayRoutes = TodayRouteRegistry();
  late final AppLifecycleListener _lifecycle;
  int _tab = HomeTab.today;

  /// Fokusrückgabe nach dem Manny-Chat (A-38). Manny ist kein Fokusziel mehr
  /// (Tipp auf Manny, Brief 5.1); der Knoten bleibt als Rückfall.
  final FocusNode chatButtonFocus = FocusNode(debugLabel: 'Manny-Button');

  /// Fokusrückgabe nach „Deine Daten“ (Icon in der Pfad-Kopfzeile).
  final FocusNode dataButtonFocus = FocusNode(debugLabel: 'Deine Daten');

  final FocusNode _pageFocus = FocusNode(
    debugLabel: 'Home',
    skipTraversal: true,
  );

  /// Ladezustand des Pfad-Tabs (Plan 4.6, A-43).
  PathLoadState _pathLoad = PathLoadState.ready;
  int _pathAttempt = 0;

  /// Ladezustand des Tabs Heute (Plan 4.6, A-43).
  TodayLoadState _todayLoad = TodayLoadState.ready;
  int _todayAttempt = 0;

  /// Gemessene Höhe der Primärbutton-Reihe auf Heute (mit dem Manny-Knopf); 0
  /// solange sie nicht gebaut ist. Der Snackbar-Host liest sie (Snackbar 12 dp
  /// über der Reihe, Plan 4.6, UI-73).
  final ValueNotifier<double> todayGroupHeight = ValueNotifier<double>(0);

  /// Gemessene Höhe der sichtbaren Snackbar (0 ohne Snackbar): Heute vergrößert
  /// die Scroll-Reserve damit, damit die Snackbar den letzten Eintrag nie
  /// überdeckt.
  final ValueNotifier<double> snackbarHeight = ValueNotifier<double>(0);

  /// Aktives Ziel (ein Wert aus [HomeTab]).
  int get activeTab => _tab;

  /// Der Pfad ist bereit (nicht Laden, nicht Fehler).
  PathLoadState get pathLoad => _pathLoad;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _onResume);
    _preparePath();
    _prepareToday();
  }

  /// Bereitet das Tagesprogramm über die [TodaySource] vor (wie [_preparePath]).
  void _prepareToday() {
    final int attempt = ++_todayAttempt;
    final TodaySource source = TodaySourceScope.read(context);
    void set(TodayLoadState state) {
      if (!mounted || attempt != _todayAttempt) return;
      if (state != _todayLoad) setState(() => _todayLoad = state);
    }

    try {
      final Future<void>? pending = source.prepare();
      if (pending == null) {
        _todayLoad = TodayLoadState.ready;
      } else {
        _todayLoad = TodayLoadState.loading;
        pending.then(
          (_) => set(TodayLoadState.ready),
          onError: (Object _) => set(TodayLoadState.error),
        );
      }
    } catch (e) {
      debugPrint('Heute nicht bereit: $e');
      _todayLoad = TodayLoadState.error;
    }
  }

  /// „Nochmal versuchen“ im Fehlerzustand von Heute.
  void retryToday() {
    setState(_prepareToday);
  }

  /// Bereitet den Pfad über die [PathSource] vor: sofort bereit, Laden bis ein
  /// `Future` endet, oder Fehler (Ausnahme).
  void _preparePath() {
    final int attempt = ++_pathAttempt;
    final PathSource source = PathSourceScope.read(context);
    void set(PathLoadState state) {
      if (!mounted || attempt != _pathAttempt) return;
      if (state != _pathLoad) setState(() => _pathLoad = state);
    }

    try {
      final Future<void>? pending = source.prepare();
      if (pending == null) {
        _pathLoad = PathLoadState.ready;
      } else {
        _pathLoad = PathLoadState.loading;
        pending.then(
          (_) => set(PathLoadState.ready),
          onError: (Object _) => set(PathLoadState.error),
        );
      }
    } catch (e) {
      debugPrint('Pfad nicht bereit: $e');
      _pathLoad = PathLoadState.error;
    }
  }

  /// „Nochmal versuchen“ im Fehlerzustand des Pfads.
  void retryPath() {
    setState(_preparePath);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    snackbar.dispose();
    todayGroupHeight.dispose();
    snackbarHeight.dispose();
    chatButtonFocus.dispose();
    dataButtonFocus.dispose();
    _pageFocus.dispose();
    super.dispose();
  }

  AppController get _controller =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;

  // -------------------------------------------------------------------------
  // Tageswechsel
  // -------------------------------------------------------------------------

  void _onResume() {
    if (!mounted) return;
    if (_controller.checkDayChange().changed) dayChanged();
  }

  /// Folgen eines Tageswechsels in der UI (Plan 4.6). Auch von den Heute-Screens
  /// zu rufen, wenn eine Aktion (z. B. „Eintragen“ im Sheet über Mitternacht)
  /// den Wechsel ausgelöst hat.
  Future<void> dayChanged() async {
    _controller.transient.endUndoWindow();
    // Eine offene Snackbar (z. B. „Eingetragen. Rückgängig“) gehört zum Vortag.
    snackbar.close();
    // (2) alle Heute-Routen schließen und das Ende der Entfernung abwarten.
    todayRoutes.closeAll();
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    // (3) Heute aktiv und die Home-Route oberste Route?
    final bool visible =
        _tab == HomeTab.today && (ModalRoute.of(context)?.isCurrent ?? false);
    if (!visible) return;
    // Backend-Modus: kein Beispielprogramm, also auch kein „Neues Programm“
    // (Heute aus dem Plan: F2-4b2).
    if (SessionScope.read(context) != null) return;
    // (4) Snackbar und Ansage.
    snackbar.show(
      CuraSnackbarMessage(
        text: S.newDaySnackbar,
        duration: SnackbarTokens.medium,
      ),
    );
    SemanticsService.sendAnnouncement(
      View.of(context),
      S.newDayAnnouncement,
      Directionality.of(context),
    );
  }

  // -------------------------------------------------------------------------
  // Tabs und Zurück
  // -------------------------------------------------------------------------

  /// Wechselt den Tab. Prüft zuerst den Tageswechsel, beendet das
  /// Rückgängig-Fenster, den Hinweis und die Snackbar des bisherigen Tabs.
  void selectTab(int index) {
    final AppController c = _controller;
    final DayChangeResult change = c.checkDayChange();
    c.transient.endUndoWindow();
    c.transient.dismissHint();
    // Wer den Pfad verlässt, hat die Blase gesehen: sie zählt als gezeigt und
    // steht beim Zurückkehren nicht mehr da.
    if (_tab == HomeTab.path && index != HomeTab.path) _closeBubble(c);
    // Der Tagessatz auf Heute schließt beim Verlassen und gilt als gezeigt.
    if (_tab == HomeTab.today && index != HomeTab.today) {
      c.transient.dismissTodayBubble();
    }
    snackbar.close();
    if (index != _tab) setState(() => _tab = index);
    if (change.changed) dayChanged();
  }

  /// Schließt eine sichtbare Manny-Blase (zählt als gezeigt); idempotent.
  /// `true`, wenn eine Blase geschlossen wurde.
  bool closeBubble() => _closeBubble(_controller);

  /// Tipp irgendwo: Blase und Hinweis schließen. `true`, wenn etwas offen war.
  bool dismissPathOverlays() {
    final AppController c = _controller;
    final bool bubble = _closeBubble(c);
    final bool hint = c.transient.hintUnitId != null;
    c.transient.dismissHint();
    return bubble || hint;
  }

  /// Escape und Zurück: **ein** Schritt, erst die Blase, dann der Hinweis
  /// (Plan 4.3). `true`, wenn etwas geschlossen wurde.
  bool dismissPathOverlayStep() {
    final AppController c = _controller;
    if (_closeBubble(c)) return true;
    if (c.transient.hintUnitId != null) {
      c.transient.dismissHint();
      return true;
    }
    return false;
  }

  /// Einstieg „Deine Daten“ in der Pfad-Kopfzeile (Ergänzung 1, 3.2): öffnet
  /// das Sheet. Vorher endet das Rückgängig-Fenster und die Blase
  /// schließen (die Blase zählt als gezeigt) und die Snackbar
  /// verschwindet. Beim Schließen kehrt der Fokus an das Icon zurück (mit
  /// `mounted`-Prüfung in `pushReturningFocus`). Hat das Speichern einen
  /// Tageswechsel ausgelöst, setzt die Shell dessen Folgen um.
  Future<void> openDataSheet({FocusNode? trigger}) async {
    final AppController c = _controller;
    c.transient.endUndoWindow();
    c.transient.dismissHint();
    _closeBubble(c);
    snackbar.close();
    final ProfileUpdateResult? result =
        await pushReturningFocus<ProfileUpdateResult?>(
          Navigator.of(context),
          DataSheet.route(context),
          trigger: trigger ?? dataButtonFocus,
        );
    if (result != null && result.dayChanged && mounted) {
      unawaited(dayChanged());
    }
  }

  /// Schließt eine sichtbare Manny-Blase; weggetippt zählt als gezeigt.
  /// `true`, wenn eine Blase geschlossen wurde.
  bool _closeBubble(AppController c) {
    // Der Tagessatz auf Heute (nur im Arbeitsspeicher) schließt mit; er hat
    // keinen Anlass und verbraucht nichts.
    final bool today = c.transient.todayBubbleVisible;
    if (today) c.transient.dismissTodayBubble();
    final BubbleDecision? bubble = c.transient.visibleBubble;
    if (bubble == null) return today;
    c.markBubbleShown(bubble.occasion);
    c.transient.dismissBubble();
    return true;
  }

  // -------------------------------------------------------------------------
  // Manny-Chat und Beispiel-Chats (Ergänzung 2, Plan 4.1, 4.4)
  // -------------------------------------------------------------------------

  /// Öffnet den Manny-Chat (Manny-Knopf, Manny auf dem Pfad, angehefteter
  /// Eintrag in Chats); das Ziel bleibt unverändert. Endet mit dem Schließen
  /// der Route. Der Fokus kehrt an [trigger] zurück (Standard: Manny-Knopf).
  Future<void> openChat({FocusNode? trigger}) =>
      openFullscreen(AppRoutes.mannyChat(context), trigger ?? chatButtonFocus);

  /// Öffnet eine Vollbild-Route (Chat) über der Home-Route: ohne Leiste und
  /// ohne Manny-Knopf. Vorher endet das Rückgängig-Fenster (UI-39), Hinweis und
  /// Blase schließen, die Snackbar verschwindet: unter der neuen Route wäre sie
  /// nicht erreichbar. Danach kehrt der Fokus an [trigger] zurück.
  Future<void> openFullscreen(Route<void> route, FocusNode trigger) {
    final AppController c = _controller;
    c.transient.endUndoWindow();
    c.transient.dismissHint();
    _closeBubble(c);
    snackbar.close();
    return pushReturningFocus<void>(
      Navigator.of(context),
      route,
      trigger: trigger,
    );
  }

  /// Zurück (RF-N10): Pfad: erst Blase, dann Hinweis; danach führt es aus
  /// Pfad, Chats und Profil zu Heute, auf Heute verlässt es die App.
  void _onBack() {
    if (_tab == HomeTab.path && dismissPathOverlayStep()) return;
    if (_tab != HomeTab.today) {
      selectTab(HomeTab.today);
      return;
    }
    SystemNavigator.pop();
  }

  Widget _tabPage(int index, Widget page) {
    final bool active = index == _tab;
    return ExcludeFocus(
      excluding: !active,
      child: TickerMode(
        enabled: active,
        // Fokusreihenfolge (Ergänzung 2, 4): Inhalt des Tabs (Pfad: Kopf,
        // Units), dann die Button-Gruppe, dann die Nav.
        child: FocusTraversalOrder(
          order: const NumericFocusOrder(_focusOrderContent),
          child: page,
        ),
      ),
    );
  }

  /// Fokusreihenfolge innerhalb der Home-Route: Kopf (Kopf-Karte), Inhalt (Pfad:
  /// Kugeln), Primärbutton-Reihe von Heute, Leiste. Ohne explizite Reihenfolge
  /// stünden Kugeln, die oberhalb des Sichtfensters liegen, vor dem Kopf (die
  /// Lesereihenfolge folgt den Rechtecken).
  static const double focusOrderHeader = 1;
  static const double _focusOrderContent = 2;

  /// Heute (Primärbutton-Reihe): „Training eintragen“, dann der Manny-Knopf
  /// (bis V3-7), dann die Leiste.
  static const double focusOrderManny = 3.2;
  static const double focusOrderStart = 3.1;
  static const double _focusOrderNav = 4;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) _onBack();
      },
      child: HomeShellScope(
        shell: this,
        tab: _tab,
        // Escape schließt Blase und Hinweis (Plan 4.3); der Fokus der Seite
        // fängt die Taste auch ohne fokussiertes Element ab. Ohne eigenen
        // Semantik-Knoten, sonst verschmilzt `Focus` die Seite zu einem Knoten.
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          includeSemantics: false,
          onKeyEvent: (FocusNode _, KeyEvent event) {
            if (event is KeyDownEvent &&
                event.logicalKey == LogicalKeyboardKey.escape) {
              if (_tab == HomeTab.path) dismissPathOverlayStep();
              if (_tab == HomeTab.today) {
                _controller.transient.dismissTodayBubble();
              }
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: Focus(
            focusNode: _pageFocus,
            autofocus: true,
            includeSemantics: false,
            child: FocusTraversalGroup(
              policy: OrderedTraversalPolicy(),
              child: ScreenFrame(
                // Grund `page` in allen Zielen (V3-5: auch der Pfad).
                // Auf Home steht kein Eingabefeld; Dialoge über Heute stellen
                // ihre Tastatur selbst frei. Die Nav bleibt unten stehen.
                resizeToAvoidBottomInset: false,
                overlays: <Widget>[
                  Positioned.fill(
                    child: ValueListenableBuilder<double>(
                      valueListenable: todayGroupHeight,
                      builder: (BuildContext context, double group, _) {
                        // Heute: 12 dp über der Primärbutton-Reihe; sonst über
                        // der Leiste (Pfad: keine Snackbar, Plan 4.6).
                        final double above =
                            _tab == HomeTab.today &&
                                _todayLoad == TodayLoadState.ready
                            ? CuraSpace.pageMargin + group
                            : 0;
                        return SnackbarHost(
                          controller: snackbar,
                          onHeightChanged: (double h) =>
                              snackbarHeight.value = h,
                          bottomOffset:
                              BottomNav.occupiedHeight(context) +
                              above +
                              CuraSpace.snackbarGap,
                        );
                      },
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: FocusTraversalOrder(
                      order: const NumericFocusOrder(_focusOrderNav),
                      child: KeyedSubtree(
                        key: ProbeKeys.nav,
                        child: ListenableBuilder(
                          listenable: _controller,
                          builder: (BuildContext context, Widget? _) {
                            return BottomNav(
                              selectedIndex: _tab,
                              onSelected: selectTab,
                              items: <BottomNavItem>[
                                for (final HomeDestination d
                                    in HomeDestination.values)
                                  _item(d),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ],
                child: IndexedStack(
                  index: _tab,
                  sizing: StackFit.expand,
                  children: <Widget>[
                    for (final HomeDestination d in HomeDestination.values)
                      _tabPage(d.index, _page(d)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Die Seite eines Ziels.
  Widget _page(HomeDestination d) => switch (d) {
    HomeDestination.path => PathScreen(load: _pathLoad, onRetry: retryPath),
    // Backend-Modus: Platzhalter ohne Demo-Programm, bis Heute aus dem Plan
    // gebaut ist (F2-4b2).
    HomeDestination.today =>
      SessionScope.maybeOf(context) != null
          ? const BoundTodayPlaceholder()
          : TodayScreen(load: _todayLoad, onRetry: retryToday),
    HomeDestination.chats => const ChatsScreen(),
    HomeDestination.profile => const ProfileScreen(),
  };

  /// Eintrag der Leiste für ein Ziel (Symbol und Label). Der Zähler von Chats
  /// erscheint, sobald es echte Chats mit ungelesenen Nachrichten gibt (V2-20);
  /// die Beispieldaten haben keine.
  BottomNavItem _item(HomeDestination d) => switch (d) {
    HomeDestination.path => BottomNavItem(
      icon: CuraIcons.route,
      label: S.navPath,
    ),
    HomeDestination.today => BottomNavItem(
      icon: CuraIcons.today,
      label: S.navToday,
    ),
    HomeDestination.chats => BottomNavItem(
      icon: CuraIcons.chat,
      label: S.navChats,
    ),
    HomeDestination.profile => BottomNavItem(
      icon: CuraIcons.user,
      label: S.navProfile,
    ),
  };
}
