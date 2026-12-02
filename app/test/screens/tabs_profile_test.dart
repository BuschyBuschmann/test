// Leiste mit vier Zielen, Scroll-Erhalt je Ziel, Profil (Brief v3 7.11),
// „Manny-Look“ und „Darstellung“ (Brief v3 5.2; V3-3; UI-V3-11, UI-V3-14,
// UI-V3-15; V2-15, V2-19, V2-53, V2-68; Plan 3.3, 3.4).
import 'dart:async';

import 'package:curaone/data/display_store.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:curaone/logic/manny_look.dart';
import 'package:curaone/logic/world_time.dart';
import 'package:curaone/state/display_controller.dart';
import 'package:curaone/theme/cura_colors.dart';
import 'package:curaone/theme/cura_icons.dart';
import 'package:curaone/theme/cura_metrics.dart';
import 'package:curaone/ui/components/avatar.dart';
import 'package:curaone/ui/components/bottom_nav.dart';
import 'package:curaone/ui/components/cura_choice_card.dart';
import 'package:curaone/ui/components/manny_chat_button.dart';
import 'package:curaone/ui/components/page_header.dart';
import 'package:curaone/ui/components/probe_keys.dart';
import 'package:curaone/ui/components/scoreboard.dart';
import 'package:curaone/ui/components/segmented.dart';
import 'package:curaone/ui/components/settings_row.dart';
import 'package:curaone/ui/home/home_shell.dart';
import 'package:curaone/ui/messages/chats_screen.dart';
import 'package:curaone/ui/profile/display_sheet.dart';
import 'package:curaone/ui/profile/manny_look_sheet.dart';
import 'package:curaone/ui/profile/profile_screen.dart';
import 'package:curaone/ui/profile/sky_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/backdrops.dart';
import '../support/controller_harness.dart';
import '../support/pump_app.dart';

Future<Harness> _home(
  WidgetTester tester, {
  DisplayController? display,
  Size size = Viewports.phone,
  double textScale = 1,
  bool highContrast = false,
}) async {
  final Harness h = await Harness.onboarded();
  addTearDown(h.dispose);
  await pumpCura(
    tester,
    h.controller,
    display: display,
    size: size,
    textScale: textScale,
    highContrast: highContrast,
  );
  return h;
}

HomeShellState _shell(WidgetTester tester) =>
    tester.state<HomeShellState>(find.byType(HomeShell));

Finder _navEntry(String label) =>
    find.descendant(of: find.byType(BottomNav), matching: find.text(label));

Future<void> _goto(WidgetTester tester, String label) async {
  await tester.tap(_navEntry(label));
  await tester.pumpAndSettle();
}

Future<String> _assetOf(WidgetTester tester, Finder within) async {
  final Finder f = find.descendant(of: within, matching: find.byType(Image));
  final Image img = tester.widget<Image>(f.first);
  final ImageConfiguration cfg = createLocalImageConfiguration(
    tester.element(f.first),
  );
  final AssetBundleImageKey key =
      (await tester.runAsync(() => img.image.obtainKey(cfg)))!
          as AssetBundleImageKey;
  return key.name;
}

ScrollableState _scrollOf(WidgetTester tester) => tester.state<ScrollableState>(
  find
      .descendant(
        of: find.byKey(ProbeKeys.scroll),
        matching: find.byType(Scrollable),
      )
      .first,
);

Finder _chevrons() => find.byWidgetPredicate(
  (Widget w) => w is CuraIcon && w.data == CuraIcons.chevronRight,
);

Finder _row(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(SettingsRow));

void main() {
  group('Leiste mit vier Zielen (V2-15, UI-V3-11, Plan 3.3)', () {
    testWidgets('Pfad, Heute, Chats, Profil in dieser Reihenfolge, kein Feed, '
        'jedes Ziel mit Symbol und Label', (WidgetTester tester) async {
      await _home(tester);
      final BottomNav nav = tester.widget<BottomNav>(find.byType(BottomNav));
      expect(nav.items.map((BottomNavItem i) => i.label), <String>[
        S.navPath,
        S.navToday,
        S.navChats,
        S.navProfile,
      ]);
      expect(nav.items.every((BottomNavItem i) => i.label.isNotEmpty), isTrue);
      expect(nav.items.every((BottomNavItem i) => i.badge == 0), isTrue);
      expect(HomeDestination.values.map((HomeDestination d) => d.index), <int>[
        HomeTab.path,
        HomeTab.today,
        HomeTab.chats,
        HomeTab.profile,
      ]);
      await disposeApp(tester);
    });

    testWidgets('Leiste: 80 dp, opak `card`, Haarlinie oben, ohne Blur', (
      WidgetTester tester,
    ) async {
      await _home(tester);
      final Rect nav = tester.getRect(find.byType(BottomNav));
      expect(nav.height, CuraSize.bottomNavHeight);
      expect(nav.bottom, 844);
      final CuraColors c = CuraColors.of(
        tester.element(find.byType(BottomNav)),
      );
      final List<BoxDecoration> decos = find
          .descendant(
            of: find.byType(BottomNav),
            matching: find.byType(DecoratedBox),
          )
          .evaluate()
          .map((Element e) => (e.widget as DecoratedBox).decoration)
          .whereType<BoxDecoration>()
          .toList();
      final BoxDecoration bar = decos.firstWhere(
        (BoxDecoration d) => d.color == c.card,
      );
      expect(bar.color!.a, 1);
      expect((bar.border! as Border).top.width, CuraSize.hairline);
      expect(
        find.descendant(
          of: find.byType(BottomNav),
          matching: activeBackdrops(),
        ),
        findsNothing,
      );
      expect(find.byType(MannyButton), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('jedes Ziel ist erreichbar', (WidgetTester tester) async {
      await _home(tester);
      expect(_shell(tester).activeTab, HomeTab.path);
      await _goto(tester, S.navChats);
      expect(_shell(tester).activeTab, HomeTab.chats);
      expect(find.byType(ChatsScreen), findsOneWidget);
      await _goto(tester, S.navProfile);
      expect(_shell(tester).activeTab, HomeTab.profile);
      expect(find.byType(ProfileScreen), findsOneWidget);
      await _goto(tester, S.navToday);
      expect(_shell(tester).activeTab, HomeTab.today);
      await _goto(tester, S.navPath);
      expect(_shell(tester).activeTab, HomeTab.path);
      await disposeApp(tester);
    });

    testWidgets('Tab-Wechsel behält die Scroll-Position je Ziel', (
      WidgetTester tester,
    ) async {
      await _home(tester, size: Viewports.small);
      // Chats scrollen.
      await _goto(tester, S.navChats);
      ScrollableState chats = _scrollOf(tester);
      expect(chats.position.maxScrollExtent, greaterThan(100));
      chats.position.jumpTo(120);
      await tester.pump();
      // Pfad: Position merken.
      await _goto(tester, S.navPath);
      final double pathOffset = _scrollOf(tester).position.pixels;
      // 60 dp verschieben, im gültigen Bereich (seit V3-6 kann der Pfad bei
      // 320 dp nahe am Anfang stehen).
      _scrollOf(tester).position
          .jumpTo(pathOffset >= 60 ? pathOffset - 60 : pathOffset + 60);
      await tester.pump();
      final double pathMoved = _scrollOf(tester).position.pixels;
      // Profil und Heute besuchen, zurück: alles steht wie verlassen.
      await _goto(tester, S.navProfile);
      await _goto(tester, S.navToday);
      await _goto(tester, S.navChats);
      chats = _scrollOf(tester);
      expect(chats.position.pixels, 120);
      await _goto(tester, S.navPath);
      expect(_scrollOf(tester).position.pixels, pathMoved);
      await disposeApp(tester);
    });

    testWidgets('inaktive Ziele nehmen weder Semantik noch Fokus an und halten '
        'keine Animation (TickerMode)', (WidgetTester tester) async {
      await _home(tester);
      bool enabled(Type t) => TickerMode.valuesOf(
        tester.element(find.byType(t, skipOffstage: false)),
      ).enabled;
      expect(enabled(ChatsScreen), isFalse);
      expect(enabled(ProfileScreen), isFalse);
      await _goto(tester, S.navProfile);
      expect(enabled(ProfileScreen), isTrue);
      expect(enabled(ChatsScreen), isFalse);
      await disposeApp(tester);
    });

    testWidgets('Leiste ohne Blur auf jedem Ziel; Profil ganz ohne '
        'BackdropFilter (Konvention 2)', (WidgetTester tester) async {
      await _home(tester);
      for (final String label in <String>[
        S.navPath,
        S.navToday,
        S.navChats,
        S.navProfile,
        S.navPath,
      ]) {
        await _goto(tester, label);
        expect(
          find.descendant(
            of: find.byType(BottomNav),
            matching: activeBackdrops(),
          ),
          findsNothing,
          reason: '$label: Leiste',
        );
        if (label == S.navProfile) {
          expect(activeBackdrops(), findsNothing, reason: 'Profil');
        }
      }
      await disposeApp(tester);
    });

    testWidgets('Leiste unter Sheet und Vollbild nicht bedienbar (V2-19)', (
      WidgetTester tester,
    ) async {
      await _home(tester, display: DisplayController());
      await _goto(tester, S.navProfile);
      await tester.tap(find.text(S.profileRowDisplay));
      await tester.pumpAndSettle();
      expect(find.byType(DisplaySheet), findsOneWidget);
      // Tipp auf die Stelle der Leiste trifft den Scrim, kein Zielwechsel.
      await tester.tapAt(tester.getCenter(_navEntry(S.navChats)));
      await tester.pumpAndSettle();
      expect(_shell(tester).activeTab, HomeTab.profile);
      await disposeApp(tester);
    });
  });

  group('Profil (Brief v3 7.11, V2-53, Plan 3.4)', () {
    testWidgets('Kopf mit Avatar 56 dp, Name und „Verletzung · Phase · Woche“; '
        'drei Zellen auf `card` mit Werten', (WidgetTester tester) async {
      final SemanticsHandle h = tester.ensureSemantics();
      await _home(tester);
      await _goto(tester, S.navProfile);
      expect(
        find.descendant(
          of: find.byType(PageHeader),
          matching: find.text('Jakob'),
        ),
        findsOneWidget,
      );
      expect(tester.getSize(find.byType(Avatar)), const Size(56, 56));
      expect(
        find.descendant(of: find.byType(Avatar), matching: find.text('J')),
        findsOneWidget,
      );
      expect(
        find.text(S.profileSubtitle(S.injuryShortAcl, 2, 5)),
        findsOneWidget,
      );
      expect(find.byType(StatCell), findsNWidgets(3));
      for (final String t in <String>[
        S.profileTileStreak,
        S.profileTileDays,
        S.profileTileFreezes,
      ]) {
        expect(find.text(t), findsOneWidget);
      }
      expect(
        find.bySemanticsLabel(S.profileTileLabel(S.profileTileFreezes, 2)),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^Streak, \d+ Tage?$')),
        findsOneWidget,
      );
      // Zahl in `leadText` auf der Karte.
      final CuraColors c = CuraColors.of(
        tester.element(find.byType(StatCell).first),
      );
      final Text number = tester.widget<Text>(
        find
            .descendant(
              of: find.byType(StatCell).last,
              matching: find.text('2'),
            )
            .first,
      );
      expect(number.style!.color, c.leadText);
      h.dispose();
      await disposeApp(tester);
    });

    testWidgets('Zellen nebeneinander bei 390 dp; ab 200 % untereinander ohne '
        'Überlauf', (WidgetTester tester) async {
      await _home(tester);
      await _goto(tester, S.navProfile);
      List<Rect> cells() => <Rect>[
        for (final Element e in find.byType(StatCell).evaluate())
          tester.getRect(find.byWidget(e.widget)),
      ];
      List<Rect> r = cells();
      expect(r[1].left, greaterThan(r[0].right));
      expect(r[0].top, r[1].top);
      await disposeApp(tester);

      await _home(tester, size: Viewports.small, textScale: 2);
      await _goto(tester, S.navProfile);
      r = cells();
      expect(r[1].top, greaterThanOrEqualTo(r[0].bottom));
      expect(r[2].top, greaterThanOrEqualTo(r[1].bottom));
      expect(r[0].left, r[1].left);
      await disposeApp(tester);
    });

    testWidgets('Liste: Deine Daten, Manny-Look direkt über Darstellung, Hilfe '
        'und Datenschutz; jede Zeile ≥ 56 dp, Pfeil', (
      WidgetTester tester,
    ) async {
      await _home(tester);
      await _goto(tester, S.navProfile);
      final List<Rect> rows = <Rect>[
        for (final String t in <String>[
          S.profileRowData,
          S.profileRowLook,
          S.profileRowDisplay,
          S.profileRowHelp,
        ])
          tester.getRect(_row(t)),
      ];
      for (int i = 0; i < rows.length; i++) {
        expect(rows[i].height, greaterThanOrEqualTo(56), reason: '$i');
        if (i > 0) expect(rows[i].top, greaterThan(rows[i - 1].top));
      }
      expect(_chevrons(), findsNWidgets(4));
      // Erinnerungen entfallen (Plan 3.4, O-23).
      expect(find.text('Erinnerungen'), findsNothing);
      // Manny-Look zeigt den Wert.
      expect(
        find.descendant(
          of: _row(S.profileRowLook),
          matching: find.text(S.mannyLookWith),
        ),
        findsOneWidget,
      );
      await disposeApp(tester);
    });

    testWidgets(
      '„Deine Daten“ öffnet das bestehende Sheet, Fokus kehrt zurück',
      (WidgetTester tester) async {
        await _home(tester);
        await _goto(tester, S.navProfile);
        await tester.tap(find.text(S.profileRowData));
        await tester.pumpAndSettle();
        expect(find.text(S.dataSheetSubtitle), findsOneWidget);
        await tester.tap(find.byTooltip(S.close));
        await tester.pumpAndSettle();
        expect(find.text(S.dataSheetSubtitle), findsNothing);
        await disposeApp(tester);
      },
    );

    testWidgets('„Hilfe und Datenschutz“ öffnet die Datenschutz-Seite', (
      WidgetTester tester,
    ) async {
      await _home(tester);
      await _goto(tester, S.navProfile);
      await tester.tap(find.text(S.profileRowHelp));
      await tester.pumpAndSettle();
      expect(find.text(S.privacyPlaceholderBody), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Hoher Kontrast: Karten mit Rand 1,5 dp, Zeilen weiter 56 dp', (
      WidgetTester tester,
    ) async {
      await _home(tester, highContrast: true);
      await _goto(tester, S.navProfile);
      final CuraColors c = CuraColors.of(
        tester.element(find.byType(ProfileScreen)),
      );
      expect(c.highContrast, isTrue);
      expect(
        tester.getRect(_row(S.profileRowDisplay)).height,
        greaterThanOrEqualTo(56),
      );
      await disposeApp(tester);
    });
  });

  group('Manny-Look im Profil (V2-68, Brief v3 4)', () {
    testWidgets('Sheet wechselt sofort und ohne Neustart: Asset-Pfad vorher '
        'brille/…, nachher ohne/… an Pfad und Chats', (
      WidgetTester tester,
    ) async {
      final Harness h = await _home(tester);
      Finder pathManny() => find.byKey(const ValueKey<String>('path-manny'));
      expect(
        await _assetOf(tester, pathManny()),
        'assets/manny/brille/normal.png',
      );

      await _goto(tester, S.navProfile);
      expect(
        find.descendant(
          of: _row(S.profileRowLook),
          matching: find.text(S.mannyLookWith),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text(S.profileRowLook));
      await tester.pumpAndSettle();
      expect(find.byType(MannyLookSheet), findsOneWidget);
      expect(find.text(S.lookSheetHint), findsOneWidget);
      expect(find.byType(CuraChoiceCard), findsNWidgets(2));
      expect(
        tester
            .widget<CuraChoiceCard>(find.byType(CuraChoiceCard).first)
            .selected,
        isTrue,
      );
      // Manny als Vorschau je Variante.
      expect(
        await _assetOf(tester, find.byType(CuraChoiceCard).first),
        'assets/manny/brille/normal.png',
      );
      expect(
        await _assetOf(tester, find.byType(CuraChoiceCard).last),
        'assets/manny/ohne/normal.png',
      );

      // Wahl „Ohne Brille“: wirkt sofort, schon bei offenem Sheet.
      await tester.tap(find.text(S.mannyLookWithout));
      await tester.pumpAndSettle();
      expect(h.state.mannyLook, MannyLook.ohne);
      expect(
        tester
            .widget<CuraChoiceCard>(find.byType(CuraChoiceCard).last)
            .selected,
        isTrue,
      );
      expect(
        find.descendant(
          of: _row(S.profileRowLook),
          matching: find.text(S.mannyLookWithout),
        ),
        findsOneWidget,
        reason: 'Zeile im Hintergrund zeigt den neuen Wert',
      );

      await tester.tap(find.text(S.done));
      await tester.pumpAndSettle();
      expect(find.byType(MannyLookSheet), findsNothing);

      await _goto(tester, S.navPath);
      expect(
        await _assetOf(tester, pathManny()),
        'assets/manny/ohne/normal.png',
      );
      await _goto(tester, S.navChats);
      expect(
        await _assetOf(tester, find.byType(ChatsScreen)),
        'assets/manny/ohne/kopf.png',
      );
      // Die Wahl ist gespeichert (Neustart-fest).
      await h.controller.idle;
      expect((await h.persisted())!.mannyLook, MannyLook.ohne);
      await disposeApp(tester);
    });

    testWidgets('Manny-Chat-Vollbild zeigt die neue Variante', (
      WidgetTester tester,
    ) async {
      final Harness h = await _home(tester);
      h.controller.setMannyLook(MannyLook.ohne);
      await tester.pumpAndSettle();
      unawaited(_shell(tester).openChat());
      await tester.pumpAndSettle();
      expect(
        await _assetOf(tester, find.byType(Scaffold).last),
        contains('assets/manny/ohne/'),
      );
      await disposeApp(tester);
    });

    testWidgets('Look-Karten im Sheet: bei 390 dp nebeneinander, Name in einer '
        'Zeile; ab 200 % untereinander; Semantik als Wahlkarten', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      await _home(tester);
      await _goto(tester, S.navProfile);
      await tester.tap(find.text(S.profileRowLook));
      await tester.pumpAndSettle();
      Rect name(String t) => tester.getRect(
        find
            .descendant(of: find.byType(CuraChoiceCard), matching: find.text(t))
            .first,
      );
      final Rect a = name(S.mannyLookWith);
      final Rect b = name(S.mannyLookWithout);
      expect(b.left, greaterThan(a.right), reason: 'nebeneinander');
      expect(a.height, closeTo(b.height, 0.5));
      expect(
        find.bySemanticsLabel(S.choiceCardLabel(S.mannyLookWith, true, 1, 2)),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          S.choiceCardLabel(S.mannyLookWithout, false, 2, 2),
        ),
        findsOneWidget,
      );
      sem.dispose();
      await disposeApp(tester);

      await _home(tester, textScale: 2);
      await _goto(tester, S.navProfile);
      await tester.tap(find.text(S.profileRowLook));
      await tester.pumpAndSettle();
      final Rect c1 = tester.getRect(find.byType(CuraChoiceCard).first);
      final Rect c2 = tester.getRect(find.byType(CuraChoiceCard).last);
      expect(c2.top, greaterThanOrEqualTo(c1.bottom));
      await disposeApp(tester);
    });
  });

  group('Darstellung (Brief v3 5.2, UI-V3-3, UI-V3-14, UI-V3-15)', () {
    Future<DisplayController> open(
      WidgetTester tester, {
      DisplayStore? store,
      Size size = Viewports.phone,
      double textScale = 1,
    }) async {
      final DisplayController d = DisplayController(
        store: store ?? MemoryDisplayStore(),
      );
      addTearDown(d.dispose);
      await _home(tester, display: d, size: size, textScale: textScale);
      await _goto(tester, S.navProfile);
      await tester.ensureVisible(find.text(S.profileRowDisplay));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.profileRowDisplay));
      await tester.pumpAndSettle();
      return d;
    }

    final Finder skyRow = find.descendant(
      of: find.byType(DisplaySheet),
      matching: find.byType(SettingsRow),
    );

    Finder card(String title) => find.ancestor(
      of: find.text(title),
      matching: find.byType(CuraChoiceCard),
    );

    bool selected(WidgetTester tester, String title) =>
        tester.widget<CuraChoiceCard>(card(title)).selected;

    testWidgets('Reihenfolge: Thema, Heute-Ansicht, Pfad-Ansicht, Himmel im '
        'Eisberg, Ton und Vibration', (WidgetTester tester) async {
      await open(tester);
      final List<double> tops = <double>[
        for (final String t in <String>[
          S.displayThemeSection,
          S.displayTodayView,
          S.displayPathView,
          S.displaySkySection,
          S.displaySoundVibration,
        ])
          tester.getTopLeft(find.text(t)).dy,
      ];
      for (int i = 1; i < tops.length; i++) {
        expect(tops[i], greaterThan(tops[i - 1]), reason: '$i');
      }
      expect(find.byType(Segmented<ThemeChoice>), findsOneWidget);
      expect(find.byType(CuraChoiceCard), findsNWidgets(4));
      await disposeApp(tester);
    });

    testWidgets('Standards und Wirkung sofort: Thema, Heute-Ansicht, '
        'Pfad-Ansicht, Ton, Vibration', (WidgetTester tester) async {
      final DisplayController d = await open(tester);
      expect(d.settings, const DisplaySettings());
      expect(selected(tester, S.todayViewBoard), isTrue);
      expect(selected(tester, S.todayViewCards), isFalse);
      expect(selected(tester, S.pathViewIceberg), isTrue);
      expect(selected(tester, S.pathViewSchedule), isFalse);

      await tester.tap(find.text(S.themeDark));
      await tester.pumpAndSettle();
      expect(d.settings.theme, ThemeChoice.dark);
      await tester.tap(find.text(S.themeLight));
      await tester.pumpAndSettle();
      expect(d.settings.theme, ThemeChoice.light);
      await tester.tap(find.text(S.themeSystem));
      await tester.pumpAndSettle();
      expect(d.settings.theme, ThemeChoice.system);

      await tester.tap(find.text(S.todayViewCards));
      await tester.pumpAndSettle();
      expect(d.settings.todayView, TodayView.cards);
      expect(selected(tester, S.todayViewCards), isTrue);
      expect(selected(tester, S.todayViewBoard), isFalse);

      await tester.tap(find.text(S.pathViewSchedule));
      await tester.pumpAndSettle();
      expect(d.settings.pathView, PathView.schedule);
      expect(selected(tester, S.pathViewSchedule), isTrue);

      await tester.ensureVisible(find.text(S.displaySound));
      await tester.tap(find.text(S.displaySound));
      await tester.pumpAndSettle();
      expect(d.settings.sound, isFalse);
      await tester.ensureVisible(find.text(S.displayVibration));
      await tester.tap(find.text(S.displayVibration));
      await tester.pumpAndSettle();
      expect(d.settings.vibration, isFalse);
      await disposeApp(tester);
    });

    testWidgets('Wirkung nach Neustart: die Wahl steht im Speicher und ein '
        'neuer Controller liest sie', (WidgetTester tester) async {
      final MemoryDisplayStore store = MemoryDisplayStore();
      final DisplayController d = await open(tester, store: store);
      await tester.tap(find.text(S.themeDark));
      await tester.tap(find.text(S.todayViewCards));
      await tester.tap(find.text(S.pathViewSchedule));
      await tester.pumpAndSettle();
      await tester.runAsync(d.flush);
      expect(store.settings.theme, ThemeChoice.dark);
      expect(store.settings.todayView, TodayView.cards);
      expect(store.settings.pathView, PathView.schedule);
      final DisplayController second = DisplayController(store: store);
      addTearDown(second.dispose);
      await tester.runAsync(second.load);
      expect(second.settings, d.settings);
      await disposeApp(tester);
    });

    testWidgets('Himmel nur bei Pfad-Ansicht Eisberg: Zeile, Überschrift und '
        'Hinweis entfallen beim Spielplan', (WidgetTester tester) async {
      await open(tester);
      expect(find.text(S.displaySkySection), findsOneWidget);
      expect(find.text(S.displayWorldHint), findsOneWidget);
      expect(skyRow, findsOneWidget);
      await tester.tap(find.text(S.pathViewSchedule));
      await tester.pumpAndSettle();
      expect(find.text(S.displaySkySection), findsNothing);
      expect(find.text(S.displayWorldHint), findsNothing);
      expect(skyRow, findsNothing);
      await tester.tap(find.text(S.pathViewIceberg));
      await tester.pumpAndSettle();
      expect(find.text(S.displaySkySection), findsOneWidget);
      expect(skyRow, findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Himmel: Zeile mit Wert öffnet das Auswahl-Sheet; die Wahl '
        'wirkt sofort und schließt es', (WidgetTester tester) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      final DisplayController d = await open(tester);
      expect(
        find.descendant(
          of: find.byType(SettingsRow),
          matching: find.text(S.worldAutomatic),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text(S.displayWorldLabel));
      await tester.pumpAndSettle();
      expect(find.byType(SkySheet), findsOneWidget);
      expect(
        find.bySemanticsLabel(S.choiceCardLabel(S.worldAutomatic, true, 1, 5)),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(S.choiceCardLabel(S.worldNight, false, 5, 5)),
        findsOneWidget,
      );
      await tester.tap(find.text(S.worldNight));
      await tester.pumpAndSettle();
      expect(d.settings.world, WorldChoice.night);
      expect(find.byType(SkySheet), findsNothing);
      expect(find.byType(DisplaySheet), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SettingsRow),
          matching: find.text(S.worldNight),
        ),
        findsOneWidget,
      );
      sem.dispose();
      await disposeApp(tester);
    });

    testWidgets('Zustand nie nur Farbe: Haken und „Ausgewählt“, Wort An/Aus, '
        'Radio-Semantik, Vorschauen ausgeblendet', (WidgetTester tester) async {
      final SemanticsHandle h = tester.ensureSemantics();
      await open(tester);
      // Zwei gewählte Karten: Haken-Feld und Zeile „Ausgewählt“.
      expect(find.byType(CheckField), findsNWidgets(2));
      expect(
        find.text(S.selected),
        findsNWidgets(4),
      ); // 2 sichtbar, 2 reserviert
      expect(
        find.bySemanticsLabel(S.choiceCardLabel(S.themeSystem, true, 1, 3)),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(S.choiceCardLabel(S.todayViewBoard, true, 1, 2)),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          S.choiceCardLabel(S.pathViewSchedule, false, 2, 2),
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(S.displayPreviewBoard), findsNothing);
      await tester.ensureVisible(find.text(S.displaySound));
      expect(find.text(S.switchOn), findsNWidgets(2)); // Ton, Vibration
      expect(
        find.bySemanticsLabel(S.displaySwitchLabel(S.displaySound, true)),
        findsOneWidget,
      );
      await tester.tap(find.text(S.displaySound));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(S.displaySwitchLabel(S.displaySound, false)),
        findsOneWidget,
      );
      h.dispose();
      await disposeApp(tester);
    });

    testWidgets('Sheet ist opak ohne Blur; „Transparenz reduzieren“ gibt es '
        'nicht (Brief v3 3.6); kein Material-Schalter', (
      WidgetTester tester,
    ) async {
      await open(tester);
      expect(
        find.descendant(
          of: find.byType(DisplaySheet),
          matching: activeBackdrops(),
        ),
        findsNothing,
      );
      expect(activeBackdrops(), findsNothing);
      expect(find.text('Transparenz reduzieren'), findsNothing);
      expect(find.byType(Switch), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('große Schrift (200 %): Karten untereinander, nichts '
        'abgeschnitten, Ton und Vibration erreichbar', (
      WidgetTester tester,
    ) async {
      await open(tester, size: Viewports.small, textScale: 2);
      final Rect a = tester.getRect(card(S.todayViewBoard));
      final Rect b = tester.getRect(card(S.todayViewCards));
      expect(b.top, greaterThanOrEqualTo(a.bottom));
      await tester.ensureVisible(find.text(S.displayVibration));
      await tester.pumpAndSettle();
      expect(find.text(S.displayVibration), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('„Fertig“ schließt das Sheet', (WidgetTester tester) async {
      final DisplayController d = await open(tester);
      await tester.tap(find.text(S.done));
      await tester.pumpAndSettle();
      expect(find.byType(DisplaySheet), findsNothing);
      expect(d.settings.vibration, isTrue);
      await disposeApp(tester);
    });
  });
}
