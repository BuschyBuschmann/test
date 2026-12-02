// Manny-Chat, Nachrichten und Beispiel-Chats im Ablauf der echten App (U2c,
// Ergänzung 2, UI-70 bis UI-72, UI-76 bis UI-82, UI-86, UI-89, A-38, A-39):
// Manny-Zugang ohne schwebenden Knopf, Öffnen, Zurück, Escape, Fokusrückgabe, Tageswechsel
// bei offenem Chat, Rückgängig-Fenster, Speicherfreiheit, Tab-Reihenfolge.
import 'dart:async';
import 'dart:convert';

import 'package:curaone/data/manny_chat_source.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/app_state.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/manny_state.dart';
import 'package:curaone/logic/chat_model.dart';
import 'package:curaone/logic/manny_occasions.dart';
import 'package:curaone/theme/cura_metrics.dart';
import 'package:curaone/ui/chat/manny_chat_screen.dart';
import 'package:curaone/ui/chat/chat_frame.dart';
import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:curaone/ui/components/cura_icon_button.dart';
import 'package:curaone/ui/components/page_header.dart';
import 'package:curaone/ui/components/bottom_nav.dart';
import 'package:curaone/ui/components/manny_chat_button.dart';
import 'package:curaone/ui/home/home_shell.dart';
import 'package:curaone/ui/messages/chat_bubble.dart';
import 'package:curaone/ui/messages/contact_row.dart';
import 'package:curaone/ui/messages/example_chat_screen.dart';
import 'package:curaone/ui/messages/example_contacts.dart';
import 'package:curaone/ui/messages/chats_screen.dart';
import 'package:curaone/ui/path/schedule/day_box.dart';
import 'package:curaone/ui/path/schedule/finale_card.dart';
import 'package:curaone/ui/path/schedule/milestone_row.dart';
import 'package:curaone/ui/path/schedule/outlook_row.dart';
import 'package:curaone/ui/routes/app_routes.dart';
import 'package:curaone/ui/routes/cura_sheet_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:curaone/state/display_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/builders.dart';
import '../support/controller_harness.dart';
import '../support/pump_app.dart';
import '../support/stores.dart';
import '../support/backdrops.dart';

Future<Harness> _home(
  WidgetTester tester, {
  MannyChatSource? source,
  Size size = Viewports.phone,
  DisplayController? display,
}) async {
  // Ohne Manny-Blase auf dem Pfad: Öffnen und Schließen des Chats ändern
  // sonst den Zustand (die Blase zählt als gezeigt, U3a); das prüfen die
  // Pfad-Tests.
  final Harness h = await Harness.onboarded(
    tweak: (AppState s) => s.copyWith(
      manny: MannyState(
        lastShown: <MannyOccasion, LocalDay>{MannyOccasion.fact: kToday},
      ),
    ),
  );
  addTearDown(h.dispose);
  await pumpCura(
    tester,
    h.controller,
    chatSource: source,
    size: size,
    display: display,
  );
  return h;
}

/// Auch bei verdeckter Home-Route (Vollbild-Route darüber).
HomeShellState _shell(WidgetTester tester) =>
    tester.state<HomeShellState>(find.byType(HomeShell, skipOffstage: false));

/// Alle Labels des Semantik-Baums (nur, was der Screenreader erreicht).
Set<String> _semanticLabels(WidgetTester tester) {
  final Set<String> out = <String>{};
  void walk(SemanticsNode n) {
    final String label = n.getSemanticsData().label;
    if (label.isNotEmpty) out.add(label);
    n.visitChildren((SemanticsNode c) {
      walk(c);
      return true;
    });
  }

  walk(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return out;
}

Finder _navEntry(String label) =>
    find.descendant(of: find.byType(BottomNav), matching: find.text(label));

/// Öffnet den Manny-Chat über die Shell (der Weg, den Manny auf dem Pfad, der
/// Eintrag in Chats und die Reihe von Heute nehmen). Den Tipp auf Manny prüft
/// die Gruppe „Manny-Zugang ohne schwebenden Knopf“. Brief v3 5.1.
Future<void> _openChat(WidgetTester tester) async {
  unawaited(_shell(tester).openChat());
  await tester.pumpAndSettle();
}

/// Tipp auf Manny im Pfad (der Nutzerweg; es gibt keinen Knopf mehr).
Future<void> _tapPathManny(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey<String>('path-manny')));
  await tester.pumpAndSettle();
}

/// Wechselt auf das Ziel Heute (Leiste).
Future<void> _openToday(WidgetTester tester) async {
  await tester.tap(_navEntry(S.navToday));
  await tester.pumpAndSettle();
}

/// Wechselt auf das Ziel Chats (Leiste).
Future<void> _openChats(WidgetTester tester) async {
  await tester.tap(_navEntry(S.navChats));
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

/// Liegt der Primärfokus innerhalb von [within]?
bool _focusInside(Finder within) {
  final BuildContext? ctx = FocusManager.instance.primaryFocus?.context;
  if (ctx == null) return false;
  final Set<Element> targets = within.evaluate().toSet();
  bool inside = false;
  ctx.visitAncestorElements((Element e) {
    if (targets.contains(e)) {
      inside = true;
      return false;
    }
    return true;
  });
  return inside;
}

ExampleContact _contact(String id) =>
    kExampleContacts.firstWhere((ExampleContact c) => c.id == id);

Finder _row(ExampleContact c) => find.byWidgetPredicate(
  (Widget w) => w is ContactRow && w.contact.id == c.id,
);

void main() {
  group('Manny-Zugang ohne schwebenden Knopf (UI-V3-13, Brief v3 5.1)', () {
    testWidgets('auf dem Pfad steht kein Manny-Knopf; sein Schlüssel hängt an '
        'keinem Widget', (WidgetTester tester) async {
      await _home(tester);
      expect(find.byType(MannyButton), findsNothing);
      expect(find.byTooltip(S.mannyChatOpen), findsNothing);
      expect(MannyButton.rectOf(_shell(tester).mannyButtonKey), isNull);
      await disposeApp(tester);
    });

    testWidgets('Tipp auf Manny im Pfad öffnet den Manny-Chat; das Ziel bleibt '
        'Pfad', (WidgetTester tester) async {
      await _home(tester);
      await _tapPathManny(tester);
      expect(find.byType(MannyChatScreen), findsOneWidget);
      expect(_shell(tester).activeTab, HomeTab.path);
      await _back(tester);
      expect(find.byType(MannyChatScreen), findsNothing);
      expect(_shell(tester).activeTab, HomeTab.path);
      await disposeApp(tester);
    });

    testWidgets('Manny-Knopf bis V3-7 nur noch in der Reihe von Heute, nicht '
        'auf Pfad, Chats und Profil', (WidgetTester tester) async {
      await _home(tester);
      expect(find.byType(MannyButton), findsNothing);
      await _openChats(tester);
      expect(find.byType(MannyButton), findsNothing);
      await tester.tap(_navEntry(S.navProfile));
      await tester.pumpAndSettle();
      expect(find.byType(MannyButton), findsNothing);
      await _openToday(tester);
      expect(find.byType(MannyButton), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Enter und Leertaste lösen den Manny-Zugang auf Heute aus '
        '(Tastaturfokus)', (WidgetTester tester) async {
      await _home(tester);
      await _openToday(tester);
      _shell(tester).chatButtonFocus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(MannyChatScreen), findsOneWidget);
      await _back(tester);
      _shell(tester).chatButtonFocus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(find.byType(MannyChatScreen), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('unter einem Sheet: weder Semantik noch Fokus noch Tipp '
        '(UI-70, V2-19)', (WidgetTester tester) async {
      final SemanticsHandle h = tester.ensureSemantics();
      await _home(tester);
      await _openToday(tester);
      expect(find.bySemanticsLabel(S.mannyChatOpen), findsOneWidget);

      final BuildContext context = tester.element(find.byType(HomeShell));
      Navigator.of(context).push<void>(
        CuraSheetRoute<void>(
          context: context,
          routeLabel: 'Test',
          builder: (BuildContext context) => const CuraSheetFrame(
            header: SizedBox(height: 56, child: Text('Sheet')),
            body: SizedBox(height: 100),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Der Knopf und die Leiste bleiben sichtbar (unter dem Scrim), sind aber
      // nicht bedienbar.
      expect(find.byType(MannyButton), findsOneWidget);
      expect(_semanticLabels(tester), isNot(contains(S.mannyChatOpen)));
      expect(_semanticLabels(tester), isNot(contains(S.navToday)));
      // Tastatur: Tab bleibt im Sheet.
      for (int i = 0; i < 4; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(_focusInside(find.byType(MannyButton)), isFalse);
        expect(_focusInside(find.byType(BottomNav)), isFalse);
      }
      // Tipp auf die Stelle des Knopfes trifft den Scrim, nicht den Knopf.
      await tester.tapAt(tester.getCenter(find.byType(MannyButton)));
      await tester.pumpAndSettle();
      expect(find.byType(MannyChatScreen), findsNothing);
      h.dispose();
      await disposeApp(tester);
    });

    testWidgets(
      'Tab-Reihenfolge Pfad: Kästchen und Karten, Ausblick, Leiste (UI-89, V3-5)',
      (WidgetTester tester) async {
        // Spielplan ausdrücklich (seit V3-6 ist der Eisberg Standard; dessen
        // Reihenfolge prüft `test/path/iceberg_view_test.dart`).
        final DisplayController d = DisplayController(
          initial: const DisplaySettings(pathView: PathView.schedule),
        );
        addTearDown(d.dispose);
        await _home(tester, display: d);
        final List<String> seen = <String>[];
        for (int i = 0; i < 80; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          final String kind;
          if (_focusInside(find.byType(OutlookRow))) {
            kind = 'outlook';
          } else if (_focusInside(find.byType(DayBox)) ||
              _focusInside(find.byType(MilestoneRow)) ||
              _focusInside(find.byType(FinaleCard))) {
            kind = 'unit';
          } else if (_focusInside(find.byType(BottomNav))) {
            kind = 'nav';
          } else {
            kind = '?';
          }
          if (seen.isEmpty || seen.last != kind) seen.add(kind);
          if (kind == 'nav') break;
        }
        // Spielplan: Die Tafel ist reine Anzeige; es folgen die Kästchen, die
        // Phasen-Abschlüsse und die Finale-Karte, dann der Ausblick, die Leiste.
        expect(seen, <String>['unit', 'outlook', 'nav'], reason: '$seen');
        await disposeApp(tester);
      },
    );
  });

  group('Manny-Chat (UI-76 bis UI-78, UI-81)', () {
    testWidgets('Kopf, Karte, Beispielverlauf mit dem Namen aus dem '
        'Onboarding, Hinweiszeile, Leiste, Disclaimer', (
      WidgetTester tester,
    ) async {
      await _home(tester);
      await _openChat(tester);
      expect(find.text('Manny'), findsOneWidget);
      expect(find.text('Dein Reha-Begleiter'), findsOneWidget);
      expect(find.text('Beispielverlauf'), findsOneWidget);
      expect(find.text('So sieht dein Chat bald aus.'), findsOneWidget);
      expect(find.text('Moin Jakob. Wie läuft dein Tag?'), findsOneWidget);
      expect(find.text('Ich hab heute keine Zeit.'), findsOneWidget);
      expect(
        find.text(
          'Dann machen wir die 10-Minuten-Variante. Das schaffst du. '
          'Sag mir kurz Bescheid, wenn du durch bist.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Schreiben kann ich bald, heute noch nicht.'),
        findsOneWidget,
      );
      expect(find.text('Schreib Manny'), findsOneWidget);
      expect(
        find.text('Manny ersetzt keine medizinische Beratung.'),
        findsOneWidget,
      );
      // UI-78: kein Mikrofon, kein „Neuer Chat“, kein Menü, keine Chips.
      expect(find.byIcon(Icons.mic_none_rounded), findsNothing);
      expect(find.textContaining('Neuer Chat'), findsNothing);
      expect(find.byIcon(Icons.more_vert_rounded), findsNothing);
      expect(find.byType(ActionChip), findsNothing);
      // Keine Nav, keine Button-Gruppe, kein Blur (UI-85).
      expect(find.byType(BottomNav), findsNothing);
      expect(find.byType(MannyButton), findsNothing);
      expect(activeBackdrops(), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('Nachrichten kommen aus der Quelle (ChatMessage-Objekte)', (
      WidgetTester tester,
    ) async {
      await _home(tester, source: _FakeSource());
      await _openChat(tester);
      expect(find.text('Quelle für Jakob'), findsOneWidget);
      expect(find.text('Antwort aus der Quelle'), findsOneWidget);
      expect(find.text('Moin Jakob. Wie läuft dein Tag?'), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('Tipp auf die Leiste öffnet keine Tastatur und ändert nichts', (
      WidgetTester tester,
    ) async {
      final Harness h = await _home(tester);
      final AppState before = h.state;
      await _openChat(tester);
      await tester.tap(find.byType(ChatInputBar));
      await tester.pump();
      await tester.tap(
        find.bySemanticsLabel(S.chatSendSemantics),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(tester.testTextInput.isVisible, isFalse);
      expect(find.byType(TextField), findsNothing);
      expect(h.state, before);
      await disposeApp(tester);
    });

    testWidgets('Routenname, Semantik der Nachrichten und der Leiste (UI-89)', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle h = tester.ensureSemantics();
      await _home(tester);
      await _openChat(tester);
      expect(find.bySemanticsLabel('Manny, Chat'), findsWidgets);
      expect(
        find.bySemanticsLabel('Manny: Moin Jakob. Wie läuft dein Tag?'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Du: Ich hab heute keine Zeit.'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Nachricht an Manny, noch nicht verfügbar'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Senden, noch nicht verfügbar'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(S.chatDisclaimer), findsOneWidget);
      expect(find.bySemanticsLabel(S.chatHint), findsOneWidget);
      h.dispose();
      await disposeApp(tester);
    });

    testWidgets('Tab-Reihenfolge Chat: nur Zurück (Verlauf lesend)', (
      WidgetTester tester,
    ) async {
      await _home(tester);
      await _openChat(tester);
      // Anfangsfokus: der Zurück-Pfeil.
      expect(_focusInside(find.byType(CuraIconButton)), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(find.byType(MannyChatScreen), findsOneWidget);
      // Weitere Fokusziele gibt es nicht: Tab bleibt beim Zurück-Pfeil.
      expect(_focusInside(find.byType(CuraIconButton)), isTrue);
      await disposeApp(tester);
    });

    testWidgets('320 × 568 und 200 %: nichts abgeschnitten, Leiste und '
        'Disclaimer erreichbar', (WidgetTester tester) async {
      final Harness h = await Harness.onboarded();
      addTearDown(h.dispose);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpCura(tester, h.controller, size: Viewports.small);
      await _openChat(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(ChatInputBar), findsOneWidget);
      // Der Disclaimer ist am Listenende erreichbar.
      await tester.scrollUntilVisible(
        find.text(S.chatDisclaimer),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(S.chatDisclaimer), findsOneWidget);
      await disposeApp(tester);
    });
  });

  group('beim Öffnen ist die erste Nachricht sichtbar (K6, UI-76, UI-88)', () {
    /// Erste Nachricht im Sichtfenster der Liste: ganz, oder (höher als das
    /// Fenster) mit ihrem Anfang.
    void expectVisibleInList(WidgetTester tester, Finder message, String why) {
      expect(message, findsOneWidget, reason: why);
      final Rect list = tester.getRect(find.byType(ListView).first);
      final Rect r = tester.getRect(message);
      expect(r.top, greaterThanOrEqualTo(list.top - 0.5), reason: why);
      expect(r.top, lessThan(list.bottom), reason: why);
      if (r.height <= list.height) {
        expect(r.bottom, lessThanOrEqualTo(list.bottom + 0.5), reason: why);
      }
    }

    final List<(Size, double)> cases = <(Size, double)>[
      (Viewports.small, 2),
      (const Size(568, 320), 1),
      (const Size(568, 320), 2),
    ];

    for (final (Size size, double scale) in cases) {
      testWidgets('Manny-Chat ${size.width.toInt()}x${size.height.toInt()} '
          '×$scale: Karte steht in der Liste, erste Nachricht sichtbar', (
        WidgetTester tester,
      ) async {
        final Harness h = await Harness.onboarded();
        addTearDown(h.dispose);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpCura(tester, h.controller, size: size);
        await _openChat(tester);
        expect(tester.takeException(), isNull);
        final String first = const ExampleMannyChatSource()
            .messages('Jakob')
            .first
            .text;
        expectVisibleInList(
          tester,
          find.text(first, findRichText: true),
          'erste Manny-Nachricht',
        );
        // Weiter oben: die Karte ist durch Hochscrollen erreichbar.
        final ScrollPosition p = tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position;
        p.jumpTo(0);
        await tester.pump();
        expect(
          find.descendant(
            of: find.byType(ListView),
            matching: find.text(S.chatNoticeText),
          ),
          findsOneWidget,
          reason: 'Karte ist erstes Listenelement',
        );
        await disposeApp(tester);
      });

      testWidgets('Beispiel-Chat ${size.width.toInt()}x${size.height.toInt()} '
          '×$scale: erste Nachricht sichtbar', (WidgetTester tester) async {
        final Harness h = await Harness.onboarded();
        addTearDown(h.dispose);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpCura(tester, h.controller, size: size);
        await _openChats(tester);
        final ExampleContact c = _contact('physio-mueller');
        await tester.scrollUntilVisible(
          _row(c),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(_row(c));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final String first = c.lines('Jakob').first.text;
        expectVisibleInList(
          tester,
          find.ancestor(
            of: find.text(first, findRichText: true),
            matching: find.byType(ChatBubble),
          ),
          'erste Nachricht des Beispiel-Chats',
        );
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .jumpTo(0);
        await tester.pump();
        expect(
          find.descendant(
            of: find.byType(ListView),
            matching: find.text(S.exampleChatNotice),
          ),
          findsOneWidget,
          reason: 'Karte ist erstes Listenelement',
        );
        await disposeApp(tester);
      });
    }

    testWidgets('390 × 844 ×1,0: Karte bleibt fest, das Ende steht sichtbar', (
      WidgetTester tester,
    ) async {
      final Harness h = await Harness.onboarded();
      addTearDown(h.dispose);
      await pumpCura(tester, h.controller);
      await _openChat(tester);
      expect(
        find.descendant(
          of: find.byType(ListView),
          matching: find.text(S.chatNoticeText),
        ),
        findsNothing,
      );
      expect(find.text(S.chatNoticeText), findsOneWidget);
      await disposeApp(tester);
    });
  });

  group('Ziel Chats und Beispiel-Chats (UI-79, UI-80, V2-54)', () {
    testWidgets(
      'Kopf-Karte, Manny angeheftet oben, Beispieldaten gekennzeichnet, '
      'vier Abschnitte, sechs Kontakte, kein Badge, keine Suche',
      (WidgetTester tester) async {
        final SemanticsHandle h = tester.ensureSemantics();
        await _home(tester);
        await _openChats(tester);
        expect(_shell(tester).activeTab, HomeTab.chats);
        expect(find.byType(ChatsScreen), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(PageHeader),
            matching: find.text(S.chatsTitle),
          ),
          findsOneWidget,
        );
        // Manny steht als oberste Unterhaltung, angeheftet (Symbol und Text).
        expect(find.text(S.chatTitle), findsOneWidget);
        expect(find.text(S.chatsPinned), findsOneWidget);
        expect(find.text(S.chatsPinned), findsOneWidget);
        expect(find.bySemanticsLabel(S.chatsMannyRowLabel), findsOneWidget);
        final double mannyTop = tester.getTopLeft(find.text(S.chatTitle)).dy;
        for (final ExampleContact c in kExampleContacts) {
          expect(
            tester.getTopLeft(find.text(c.name)).dy,
            greaterThan(mannyTop),
            reason: '${c.name} unter Manny',
          );
        }
        // Beispieldaten sind gekennzeichnet.
        expect(find.text(S.chatsExampleLabel), findsOneWidget);
        expect(find.text(S.messagesNotice), findsOneWidget);
        for (final String s in <String>[
          'Physio',
          'Familie',
          'Freunde',
          'Ärzte',
        ]) {
          // Abschnittsüberschrift (die Rolle in den Zeilen heißt ähnlich).
          expect(find.text(s), findsWidgets);
        }
        expect(find.byType(ContactRow), findsNWidgets(6));
        for (final ExampleContact c in kExampleContacts) {
          expect(find.text(c.name), findsOneWidget);
          expect(
            find.bySemanticsLabel(exampleContactLabel(c, 'Jakob')),
            findsOneWidget,
          );
          expect(
            tester.getSize(_row(c)).height,
            greaterThanOrEqualTo(CuraSize.contactRowMin),
          );
        }
        // Keine Suche, kein „Neuer Chat“, kein Badge in der Leiste.
        expect(find.byType(TextField), findsNothing);
        expect(find.textContaining('Neuer Chat'), findsNothing);
        expect(find.bySemanticsLabel(RegExp(r'ungelesen')), findsNothing);
        // Kopf-Karte und Leiste sind die Blur-Flächen (höchstens 3).
        expect(activeBackdrops().evaluate().length, lessThanOrEqualTo(3));
        expect(find.byType(BottomNav), findsOneWidget);
        h.dispose();
        await disposeApp(tester);
      },
    );

    testWidgets('Manny-Zeile öffnet den Manny-Chat; Zurück → Chats, Fokus auf '
        'der Zeile', (WidgetTester tester) async {
      await _home(tester);
      await _openChats(tester);
      await tester.tap(find.text(S.chatTitle));
      await tester.pumpAndSettle();
      expect(find.byType(MannyChatScreen), findsOneWidget);
      expect(find.byType(BottomNav), findsNothing);
      await _back(tester);
      expect(find.byType(MannyChatScreen), findsNothing);
      expect(_shell(tester).activeTab, HomeTab.chats);
      expect(_focusInside(find.byType(ChatsScreen)), isTrue);
      await disposeApp(tester);
    });

    testWidgets('jede Zeile öffnet ihren Beispiel-Chat; Zurück → Chats (Fokus '
        'auf der Zeile)', (WidgetTester tester) async {
      await _home(tester);
      await _openChats(tester);
      for (final ExampleContact c in kExampleContacts) {
        await tester.ensureVisible(_row(c));
        await tester.pumpAndSettle();
        await tester.tap(_row(c));
        await tester.pumpAndSettle();
        expect(find.byType(ExampleChatScreen), findsOneWidget, reason: c.id);
        // Kopf: Avatar, Name, „[Rolle] · Beispiel“.
        expect(find.text(c.name), findsOneWidget);
        expect(find.text('${c.role} · Beispiel'), findsOneWidget);
        expect(find.text('Beispiel-Chat. Nur zum Ansehen.'), findsOneWidget);
        expect(find.text('Schreiben in Chats folgt bald.'), findsOneWidget);
        expect(find.text('Nachricht'), findsOneWidget);
        expect(
          find.text(S.chatDisclaimer),
          findsNothing,
          reason: 'kein Disclaimer',
        );
        expect(find.byType(ChatBubble), findsNWidgets(c.lines('Jakob').length));
        for (final ExampleLine l in c.lines('Jakob')) {
          expect(find.text(l.text), findsOneWidget);
        }
        expect(activeBackdrops(), findsNothing);
        expect(find.byType(BottomNav), findsNothing, reason: 'V2-19');
        // Zurück: Chats, Fokus auf der Zeile.
        await _back(tester);
        expect(find.byType(ExampleChatScreen), findsNothing);
        expect(find.byType(ChatsScreen), findsOneWidget);
        expect(_focusInside(_row(c)), isTrue, reason: 'Fokus auf ${c.id}');
      }
      expect(_shell(tester).activeTab, HomeTab.chats);
      await _back(tester);
      expect(_shell(tester).activeTab, HomeTab.today);
      await disposeApp(tester);
    });

    testWidgets('Beispiel-Chat: Gegenüber links, „Du“ rechts, Semantik mit '
        'Präfix; der Physio-Chat nennt den Vornamen', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle h = tester.ensureSemantics();
      await _home(tester);
      await _openChats(tester);
      await tester.tap(_row(_contact('physio-mueller')));
      await tester.pumpAndSettle();
      expect(
        find.text('Moin Jakob, dein Termin ist am Donnerstag um 17:00 Uhr.'),
        findsOneWidget,
      );
      Rect surface(int i) => tester.getRect(
        find.descendant(
          of: find.byType(ChatBubble).at(i),
          matching: find.byWidgetPredicate(
            (Widget w) =>
                w is DecoratedBox &&
                w.decoration is BoxDecoration &&
                (w.decoration as BoxDecoration).color != null,
          ),
        ),
      );
      final Rect first = surface(0);
      final Rect second = surface(1);
      expect(first.left, lessThan(second.left));
      expect(second.right, 390 - 16);
      expect(
        find.bySemanticsLabel('Du: Perfekt, ich bin pünktlich da.'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Praxis Müller: Bring bitte Sportschuhe mit.'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Beispiel-Chat Praxis Müller'),
        findsWidgets,
      );
      expect(
        find.bySemanticsLabel(
          'Nachricht an Praxis Müller, noch nicht verfügbar',
        ),
        findsOneWidget,
      );
      h.dispose();
      await disposeApp(tester);
    });

    testWidgets('Zurück (Android) auf Chats führt zu Heute (RF-N10)', (
      WidgetTester tester,
    ) async {
      await _home(tester);
      await _openChats(tester);
      await _back(tester);
      expect(_shell(tester).activeTab, HomeTab.today);
      await disposeApp(tester);
    });

    testWidgets('Tab-Reihenfolge Chats: Kopf-Karte, Manny, dann die Zeilen in '
        'Reihenfolge (UI-89)', (WidgetTester tester) async {
      await _home(tester);
      await _openChats(tester);
      final List<String> seen = <String>[];
      for (int i = 0; i < 30; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        for (final ExampleContact c in kExampleContacts) {
          if (_focusInside(_row(c)) && !seen.contains(c.id)) seen.add(c.id);
        }
      }
      expect(seen, <String>[
        for (final ExampleContact c in kExampleContacts) c.id,
      ]);
      await disposeApp(tester);
    });

    testWidgets('Enter auf der fokussierten Zeile öffnet den Beispiel-Chat', (
      WidgetTester tester,
    ) async {
      await _home(tester);
      await _openChats(tester);
      await tester.ensureVisible(_row(_contact('physio-mueller')));
      await tester.pumpAndSettle();
      final ContactRow row = tester.widget<ContactRow>(
        _row(_contact('physio-mueller')),
      );
      row.focusNode!.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(ExampleChatScreen), findsOneWidget);
      await disposeApp(tester);
    });
  });

  group('Öffnen und Schließen (UI-86, Plan 4.1, 4.4, A-38)', () {
    testWidgets('Zurück (Android), Escape und Pfeil schließen; Fokus kehrt an '
        'den auslösenden Button zurück', (WidgetTester tester) async {
      await _home(tester);
      // Android-Zurück.
      await _openChat(tester);
      await _back(tester);
      expect(find.byType(MannyChatScreen), findsNothing);
      // Manny auf dem Pfad hat keine eigene Fokusstation (A-38, Brief v3 5.1).
      // Escape.
      await _openChat(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(MannyChatScreen), findsNothing);
      expect(find.byType(HomeShell), findsOneWidget);
      // Zurück-Pfeil im Beispiel-Chat: Fokus zurück auf die Zeile in Chats.
      await _openChats(tester);
      await tester.tap(_row(_contact('freunde-lena')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CuraIconButton));
      await tester.pumpAndSettle();
      expect(find.byType(ExampleChatScreen), findsNothing);
      expect(_focusInside(_row(_contact('freunde-lena'))), isTrue);
      // Escape im Beispiel-Chat schließt nur den Beispiel-Chat.
      await tester.tap(_row(_contact('freunde-lena')));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(ExampleChatScreen), findsNothing);
      expect(find.byType(ChatsScreen), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Fokus-Rückgabe mit mounted-Prüfung: Auslöser weg → kein '
        'Fehler', (WidgetTester tester) async {
      final GlobalKey<NavigatorState> key = GlobalKey<NavigatorState>();
      final Harness h = await Harness.onboarded();
      addTearDown(h.dispose);
      await pumpCura(tester, h.controller, navigatorKey: key);
      await _openChat(tester);
      // Der Auslöser verschwindet, während der Chat offen ist (Wechsel auf das
      // Onboarding durch Löschen).
      await h.controller.deleteAll();
      AppRoutes.restartOnboarding(key.currentState!);
      await tester.pumpAndSettle();
      expect(find.byType(MannyChatScreen), findsNothing);
      expect(find.text('Schritt 1 von 5'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await disposeApp(tester);
    });

    testWidgets('Öffnen beendet Rückgängig-Fenster, schließt Hinweis, Blase '
        '(zählt als gezeigt) und Snackbar (UI-39)', (
      WidgetTester tester,
    ) async {
      final Harness h = await _home(tester);
      h.controller.logTraining(forDay: h.controller.today);
      expect(h.controller.transient.undoWindowOpen, isTrue);
      h.controller.transient
        ..showBubble(
          const BubbleDecision(
            occasion: MannyOccasion.greeting,
            pose: MannyPose.neutral,
          ),
        )
        ..showHint('w5-d3');
      await tester.pump();
      final bool done = h.state.day.done;

      await _openChat(tester);
      expect(h.controller.transient.undoWindowOpen, isFalse);
      expect(h.controller.transient.hintUnitId, isNull);
      expect(h.controller.transient.visibleBubble, isNull);
      expect(
        h.state.manny.shownOn(MannyOccasion.greeting, h.controller.today),
        isTrue,
        reason: 'Blase zählt als gezeigt',
      );
      expect(h.state.day.done, done, reason: 'Eintrag bleibt');
      await _back(tester);
      expect(h.controller.transient.undoWindowOpen, isFalse);
      await disposeApp(tester);
    });

    testWidgets('Wechsel auf Chats beendet das Rückgängig-Fenster ebenfalls', (
      WidgetTester tester,
    ) async {
      final Harness h = await _home(tester);
      h.controller.logTraining(forDay: h.controller.today);
      await _openChats(tester);
      expect(h.controller.transient.undoWindowOpen, isFalse);
      await disposeApp(tester);
    });

    testWidgets('Bewegung reduzieren: keine Schiebung, nach 121 ms keine '
        'laufende Animation', (WidgetTester tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _home(tester);
      await tester.tap(find.byKey(const ValueKey<String>('path-manny')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      final double start = tester.getTopLeft(find.text('Manny')).dx;
      await tester.pump(const Duration(milliseconds: 121));
      await tester.pump(const Duration(milliseconds: 1));
      expect(tester.getTopLeft(find.text('Manny')).dx, start);
      expect(tester.binding.transientCallbackCount, 0);
      await disposeApp(tester);
    });

    testWidgets('Browser-Zurück entspricht Android-Zurück: Beispiel-Chat → '
        'Chats → Heute, die App schließt nicht', (WidgetTester tester) async {
      final SystemPopRecorder pop = SystemPopRecorder(tester);
      await _home(tester);
      await _openChats(tester);
      await tester.ensureVisible(_row(_contact('freunde-basti')));
      await tester.pumpAndSettle();
      await tester.tap(_row(_contact('freunde-basti')));
      await tester.pumpAndSettle();
      await _back(tester);
      expect(find.byType(ChatsScreen), findsOneWidget);
      await _back(tester);
      expect(find.byType(HomeShell), findsOneWidget);
      expect(_shell(tester).activeTab, HomeTab.today);
      expect(pop.count, 0);
      await disposeApp(tester);
    });
  });

  group('Tageswechsel bei offenem Chat (A-39, UI-86)', () {
    for (final String which in <String>['Manny-Chat']) {
      testWidgets('$which offen, +1 Tag, Fortsetzen: keine Snackbar, keine '
          'Ansage; danach Heute ohne Snackbar', (WidgetTester tester) async {
        final Harness h = await _home(tester);
        await tester.tap(_navEntry(S.navToday));
        await tester.pumpAndSettle();
        final Future<void> done = _shell(tester).openChat();
        await tester.pumpAndSettle();
        tester.takeAnnouncements();

        h.clock.advanceDays(1);
        resumeApp(tester);
        await tester.pumpAndSettle();
        expect(find.text(S.newDaySnackbar), findsNothing);
        expect(tester.takeAnnouncements(), isEmpty);
        expect(h.state.day.dayKey, h.controller.today);

        await _back(tester);
        await done;
        expect(_shell(tester).activeTab, HomeTab.today);
        expect(find.text(S.newDaySnackbar), findsNothing);
        expect(tester.takeAnnouncements(), isEmpty);
        await disposeApp(tester);
      });
    }

    testWidgets('Beispiel-Chat offen: dasselbe', (WidgetTester tester) async {
      final Harness h = await _home(tester);
      await tester.tap(_navEntry(S.navToday));
      await tester.pumpAndSettle();
      await _openChats(tester);
      await tester.ensureVisible(_row(_contact('aerzte-weber')));
      await tester.tap(_row(_contact('aerzte-weber')));
      await tester.pumpAndSettle();
      tester.takeAnnouncements();
      h.clock.advanceDays(1);
      resumeApp(tester);
      await tester.pumpAndSettle();
      expect(find.text(S.newDaySnackbar), findsNothing);
      expect(tester.takeAnnouncements(), isEmpty);
      await disposeApp(tester);
    });
  });

  group('nichts gespeichert (UI-82, KS-9)', () {
    testWidgets('Öffnen, Ansehen und Schließen ändern weder Zustand noch '
        'Speicher', (WidgetTester tester) async {
      final Harness h = await _home(tester);
      final InMemoryStore raw = h.raw as InMemoryStore;
      await h.controller.idle;
      final AppState before = h.state;
      final String? document = raw.raw;
      final int writes = raw.writes;
      await _openChat(tester);
      await tester.tap(find.byType(ChatInputBar));
      await _back(tester);
      await _openChats(tester);
      for (final ExampleContact c in kExampleContacts) {
        await tester.ensureVisible(_row(c));
        await tester.tap(_row(c));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(ChatInputBar));
        await _back(tester);
      }
      await _back(tester);
      await h.controller.idle;
      expect(h.state, before);
      expect(raw.raw, document);
      expect(raw.writes, writes);
      await disposeApp(tester);
    });

    testWidgets('Alles löschen, neues Onboarding mit anderem Namen: gleicher '
        'Beispielverlauf mit neuem Namen, kein Chat-Rest im Speicher', (
      WidgetTester tester,
    ) async {
      final GlobalKey<NavigatorState> key = GlobalKey<NavigatorState>();
      final Harness h = await Harness.onboarded();
      addTearDown(h.dispose);
      await pumpCura(tester, h.controller, navigatorKey: key);
      await _openChat(tester);
      expect(find.text('Moin Jakob. Wie läuft dein Tag?'), findsOneWidget);
      await _back(tester);

      await h.controller.deleteAll();
      AppRoutes.restartOnboarding(key.currentState!);
      await tester.pumpAndSettle();
      expect((h.raw as InMemoryStore).raw, isNull);

      // Neues Onboarding: Mia, Einwilligung, ACL, Datum.
      // Schritt 1 (Look-Wahl) bestätigen, dann der Name.
      await tester.tap(find.widgetWithText(PrimaryButton, S.next));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Mia');
      await tester.pump();
      await tester.tap(find.widgetWithText(PrimaryButton, S.next));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(PrimaryButton, S.consentAccept));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.injuryAcl));
      await tester.pump();
      await tester.tap(find.widgetWithText(PrimaryButton, S.next));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.datePlaceholder));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(DatePickerDialog),
          matching: find.text('5'),
        ),
      );
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(PrimaryButton, S.next));
      await tester.pumpAndSettle();
      expect(find.byType(HomeShell), findsOneWidget);

      await _openChat(tester);
      expect(find.text('Moin Mia. Wie läuft dein Tag?'), findsOneWidget);
      expect(find.text('Ich hab heute keine Zeit.'), findsOneWidget);
      await _back(tester);

      // Im Speicher steht nur das Zustandsdokument, kein Chat-Feld.
      await h.controller.idle;
      final Map<String, Object?> doc =
          jsonDecode((h.raw as InMemoryStore).raw!) as Map<String, Object?>;
      expect(doc.keys.toSet(), <String>{
        'schema',
        'onboarding',
        'consent',
        'streak',
        'path',
        'day',
        'prefs',
        'manny',
        'celebration',
        'mannyLook',
      });
      expect(
        jsonEncode(doc).toLowerCase().contains('chat'),
        isFalse,
        reason: 'kein Chat-Rest im Dokument',
      );
      await disposeApp(tester);
    });
  });
}

class _FakeSource implements MannyChatSource {
  @override
  List<ChatMessage> messages(String vorname) => <ChatMessage>[
    ChatMessage(
      id: 'f1',
      author: ChatAuthor.manny,
      kind: ChatKind.text,
      status: ChatStatus.done,
      text: 'Quelle für $vorname',
    ),
    const ChatMessage(
      id: 'f2',
      author: ChatAuthor.user,
      kind: ChatKind.text,
      status: ChatStatus.done,
      text: 'Antwort aus der Quelle',
    ),
  ];
}
