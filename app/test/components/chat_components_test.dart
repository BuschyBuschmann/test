// Chat-Bausteine (U2c, Ergänzung 2, Brief v3 7.10; V3-8 auf die v3-Bausteine
// gekürzt): ChatListView (folgt dem Ende), ChatFooterLayout über `ChatFrame` (ab
// 1,5 scrollen Hinweis und Disclaimer mit), ChatBubble, ContactRow,
// CuraFullscreenRoute.
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/theme/cura_colors.dart';
import 'package:curaone/ui/chat/chat_frame.dart';
import 'package:curaone/ui/components/avatar.dart';
import 'package:curaone/ui/components/chat_list_view.dart';
import 'package:curaone/ui/components/chat_footer_layout.dart';
import 'package:curaone/ui/components/notice_card.dart';
import 'package:curaone/ui/components/probe_keys.dart';
import 'package:curaone/ui/messages/chat_bubble.dart';
import 'package:curaone/ui/messages/contact_row.dart';
import 'package:curaone/ui/messages/example_contacts.dart';
import 'package:curaone/ui/routes/cura_fullscreen_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/component_support.dart';
import '../support/pump_app.dart';

/// Rechteck des Widgets, das [text] enthält.
Rect _rect(WidgetTester tester, String text) => tester.getRect(find.text(text));

Widget _list(List<Widget> children, {Widget? leading}) =>
    ChatListView(leading: leading, children: children);

Widget _line(String text) =>
    Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(text));

void main() {
  group('wachsende letzte Nachricht (UI-76, KS-6)', () {
    Future<ValueNotifier<String>> pumpGrowing(
      WidgetTester tester, {
      Size size = Viewports.small,
    }) async {
      final ValueNotifier<String> last = ValueNotifier<String>('Anfang');
      await pumpApp(
        tester,
        ValueListenableBuilder<String>(
          valueListenable: last,
          builder: (BuildContext context, String text, Widget? child) {
            return _list(<Widget>[
              for (int i = 0; i < 12; i++)
                _line(
                  'Nachricht Nummer $i mit etwas mehr Text zum Füllen der Liste.',
                ),
              _line(text),
            ]);
          },
        ),
        size: size,
      );
      addTearDown(last.dispose);
      await tester.pumpAndSettle();
      return last;
    }

    ScrollPosition position(WidgetTester tester) =>
        tester.state<ScrollableState>(find.byType(Scrollable)).position;

    testWidgets('beim Öffnen steht das Ende sichtbar', (
      WidgetTester tester,
    ) async {
      await pumpGrowing(tester);
      final ScrollPosition p = position(tester);
      expect(p.maxScrollExtent, greaterThan(0));
      expect(p.pixels, closeTo(p.maxScrollExtent, 1));
      final Rect view = tester.getRect(find.byType(ListView));
      expect(_rect(tester, 'Anfang').bottom, lessThanOrEqualTo(view.bottom));
    });

    testWidgets('am Ende: folgt dem wachsenden Text, nichts abgeschnitten', (
      WidgetTester tester,
    ) async {
      final ValueNotifier<String> last = await pumpGrowing(tester);
      final Rect view = tester.getRect(find.byType(ListView));
      String text = 'Anfang';
      for (int i = 0; i < 12; i++) {
        text = '$text und noch ein Stück Antworttext, der hinzukommt';
        last.value = text;
        await tester.pump();
        await tester.pump();
        expect(tester.takeException(), isNull);
        final ScrollPosition p = position(tester);
        expect(
          p.pixels,
          closeTo(p.maxScrollExtent, 1),
          reason: 'folgt dem Ende (Schritt $i)',
        );
        // Letzte Zeile sichtbar: die Unterkante des Textes liegt im Bereich.
        final Rect r = _rect(tester, text);
        expect(r.bottom, lessThanOrEqualTo(view.bottom + 0.5));
      }
    });

    testWidgets('nach Hochscrollen bleibt der Offset unverändert', (
      WidgetTester tester,
    ) async {
      final ValueNotifier<String> last = await pumpGrowing(tester);
      await tester.drag(find.byType(ListView), const Offset(0, 150));
      await tester.pumpAndSettle();
      final double before = position(tester).pixels;
      expect(before, lessThan(position(tester).maxScrollExtent - 1));
      String text = 'Anfang';
      for (int i = 0; i < 6; i++) {
        text = '$text und noch ein Stück Antworttext, der hinzukommt';
        last.value = text;
        await tester.pump();
        await tester.pump();
        expect(position(tester).pixels, before, reason: 'Schritt $i');
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('wieder am Ende angekommen: folgt erneut', (
      WidgetTester tester,
    ) async {
      final ValueNotifier<String> last = await pumpGrowing(tester);
      await tester.drag(find.byType(ListView), const Offset(0, 150));
      await tester.pumpAndSettle();
      position(tester).jumpTo(position(tester).maxScrollExtent);
      await tester.pump();
      last.value = 'Anfang ${'weiter ' * 40}';
      await tester.pump();
      await tester.pump();
      final ScrollPosition p = position(tester);
      expect(p.pixels, closeTo(p.maxScrollExtent, 1));
    });
  });

  group('ChatFooterLayout (UI-88)', () {
    Widget scaffold({String notice = S.chatNoticeText}) => ChatFrame(
      header: const ChatTopBar(title: S.chatTitle, subtitle: S.chatSubtitle),
      notice: NoticeCard(kind: NoticeKind.info, message: notice),
      hint: const ChatHintLine(text: S.chatHint),
      composer: const ChatInputBar(
        placeholder: S.chatComposerPlaceholder,
        semanticsLabel: S.chatComposerSemantics,
        sendSemanticsLabel: S.chatSendSemantics,
      ),
      disclaimer: const ChatDisclaimerText(text: S.chatDisclaimer),
      bodyBuilder: (BuildContext context, ChatScaffoldExtras extras) =>
          ListView(
            children: <Widget>[
              ?extras.leading,
              for (int i = 0; i < 3; i++) _line('Nachricht $i'),
              ?extras.trailing,
            ],
          ),
    );

    bool inFooter(WidgetTester tester, Finder f) {
      final Rect footer = tester.getRect(find.byKey(ProbeKeys.chatFooter));
      return footer.contains(tester.getCenter(f));
    }

    bool inList(Finder f) => find
        .descendant(of: find.byType(ListView), matching: f)
        .evaluate()
        .isNotEmpty;

    testWidgets(
      'unter 1,5: Hinweiszeile, Leiste und Disclaimer im festen Fuß',
      (WidgetTester tester) async {
        await pumpApp(tester, scaffold(), textScale: 1.4);
        await tester.pumpAndSettle();
        expect(inFooter(tester, find.text(S.chatHint)), isTrue);
        expect(inFooter(tester, find.text(S.chatDisclaimer)), isTrue);
        expect(inFooter(tester, find.byType(ChatInputBar)), isTrue);
        expect(inList(find.text(S.chatHint)), isFalse);
        expect(inList(find.text(S.chatDisclaimer)), isFalse);
      },
    );

    testWidgets('ab 1,5: Hinweiszeile und Disclaimer scrollen am Listenende '
        'mit, die Leiste bleibt fest', (WidgetTester tester) async {
      for (final double scale in <double>[1.5, 2.0]) {
        await pumpApp(tester, scaffold(), textScale: scale);
        await tester.pumpAndSettle();
        expect(inList(find.text(S.chatHint)), isTrue, reason: '$scale');
        expect(inList(find.text(S.chatDisclaimer)), isTrue, reason: '$scale');
        expect(inFooter(tester, find.byType(ChatInputBar)), isTrue);
        expect(inFooter(tester, find.text(S.chatHint)), isFalse);
        // Beide am Ende der Liste erreichbar: nach dem Scrollen sichtbar.
        await tester.scrollUntilVisible(
          find.text(S.chatDisclaimer),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        final Rect view = tester.getRect(find.byType(ListView));
        expect(
          _rect(tester, S.chatDisclaimer).bottom,
          lessThanOrEqualTo(view.bottom + 0.5),
        );
        expect(
          _rect(tester, S.chatHint).bottom,
          lessThanOrEqualTo(_rect(tester, S.chatDisclaimer).top),
        );
      }
    });

    testWidgets('Fuß belegt höchstens 40 % der Höhe, bei allen Skalierungen '
        'und kleinen Displays', (WidgetTester tester) async {
      for (final Size size in <Size>[Viewports.small, Viewports.phone]) {
        for (final double scale in <double>[1, 1.3, 1.45, 1.49, 1.5, 2]) {
          await pumpApp(tester, scaffold(), size: size, textScale: scale);
          await tester.pumpAndSettle();
          final double h = tester
              .getSize(find.byKey(ProbeKeys.chatFooter))
              .height;
          expect(
            h,
            lessThanOrEqualTo(size.height * 0.4),
            reason: '$size ×$scale',
          );
          expect(tester.takeException(), isNull);
        }
      }
    });

    testWidgets('K6: Hinweiskarte ab 1,5 oder bei Höhe unter 400 dp als '
        'erstes Listenelement (Manny-Chat, Nachrichten, Beispiel-Chat)', (
      WidgetTester tester,
    ) async {
      Widget screen(String kind) => ChatFrame(
        header: const ChatTopBar(title: S.chatTitle),
        notice: NoticeCard(kind: NoticeKind.info, message: kind),
        hint: const ChatHintLine(text: S.chatHint),
        composer: const ChatInputBar(
          placeholder: S.chatComposerPlaceholder,
          semanticsLabel: S.chatComposerSemantics,
          sendSemanticsLabel: S.chatSendSemantics,
        ),
        bodyBuilder: (BuildContext context, ChatScaffoldExtras extras) =>
            ListView(children: <Widget>[?extras.leading, const Text('X')]),
      );
      // (Größe, Skalierung, Karte in der Liste?)
      final List<(Size, double, bool)> cases = <(Size, double, bool)>[
        (Viewports.phone, 1, false),
        (Viewports.small, 1, false), // 568 dp: fest
        (Viewports.phone, 1.49, false),
        (Viewports.phone, 1.5, true),
        (Viewports.small, 2, true),
        (const Size(390, 400), 1, false), // genau 400 dp: fest
        (const Size(390, 399), 1, true),
        (const Size(568, 320), 1, true), // Querformat
      ];
      for (final (Size size, double scale, bool inList) in cases) {
        for (final String kind in <String>[
          S.chatNoticeText,
          S.exampleChatNotice,
        ]) {
          await pumpApp(tester, screen(kind), size: size, textScale: scale);
          await tester.pumpAndSettle();
          final bool inScroll = find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(NoticeCard),
              )
              .evaluate()
              .isNotEmpty;
          expect(inScroll, inList, reason: '$size ×$scale');
          expect(find.byType(NoticeCard), findsOneWidget);
        }
      }
    });

    testWidgets('K6: Hinweiszeile und Disclaimer wandern auch bei Höhe unter '
        '400 dp ans Listenende, die Leiste bleibt fest', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, scaffold(), size: const Size(568, 320));
      await tester.pumpAndSettle();
      expect(inList(find.text(S.chatHint)), isTrue);
      expect(inList(find.text(S.chatDisclaimer)), isTrue);
      expect(inFooter(tester, find.byType(ChatInputBar)), isTrue);
      // 400 dp und mehr: fest im Fuß.
      await pumpApp(tester, scaffold(), size: const Size(390, 400));
      await tester.pumpAndSettle();
      expect(inFooter(tester, find.text(S.chatHint)), isTrue);
      expect(inFooter(tester, find.text(S.chatDisclaimer)), isTrue);
    });

    testWidgets('K6: die Höhe zählt ohne Systemleisten und ohne Tastatur', (
      WidgetTester tester,
    ) async {
      // 440 dp Fenster, 48 dp Statusleiste: 392 dp verfügbar → mitscrollen.
      late bool along;
      Future<void> probeWith({
        required EdgeInsets padding,
        required EdgeInsets insets,
      }) async {
        setViewport(tester, const Size(390, 440));
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: const Size(390, 440),
              padding: padding,
              viewInsets: insets,
            ),
            child: Builder(
              builder: (BuildContext context) {
                along = ChatFooterLayout.scrollsAlong(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );
      }

      await probeWith(padding: EdgeInsets.zero, insets: EdgeInsets.zero);
      expect(along, isFalse, reason: '440 dp');
      await probeWith(
        padding: const EdgeInsets.only(top: 48),
        insets: EdgeInsets.zero,
      );
      expect(along, isTrue, reason: '392 dp nach Abzug der Statusleiste');
      // Die Tastatur verändert die verfügbare Höhe nicht.
      await probeWith(
        padding: EdgeInsets.zero,
        insets: const EdgeInsets.only(bottom: 300),
      );
      expect(along, isFalse, reason: 'Tastatur zählt nicht');
    });
  });

  group('ChatBubble Mensch (UI-80)', () {
    testWidgets('v3: eigene rechts in lead, Gegenüber links in raised, Radius '
        '12 mit 4 dp Ecke zur Absenderseite, höchstens 80 %', (
      WidgetTester tester,
    ) async {
      await pumpApp(
        tester,
        const Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            children: <Widget>[
              ChatBubble(
                text: 'Eigene Nachricht',
                fromMe: true,
                semanticsLabel: 'Du: Eigene Nachricht',
              ),
              SizedBox(height: 8),
              ChatBubble(
                text: 'Antwort',
                fromMe: false,
                semanticsLabel: 'Praxis: Antwort',
              ),
            ],
          ),
        ),
      );
      final CuraColors c = colorsAt(tester, find.byType(ChatBubble).first);
      BoxDecoration deco(String text) =>
          tester
                  .widget<DecoratedBox>(
                    find
                        .ancestor(
                          of: find.text(text),
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      final BoxDecoration mine = deco('Eigene Nachricht');
      final BoxDecoration theirs = deco('Antwort');
      expect(mine.color, c.lead);
      expect(theirs.color, c.raised);
      expect(
        tester.widget<Text>(find.text('Eigene Nachricht')).style!.color,
        c.onLead,
      );
      final BorderRadius mr = mine.borderRadius! as BorderRadius;
      final BorderRadius tr = theirs.borderRadius! as BorderRadius;
      expect(mr.bottomRight.x, 4);
      expect(mr.bottomLeft.x, 12);
      expect(tr.bottomLeft.x, 4);
      expect(tr.bottomRight.x, 12);
      final Rect mineRect = tester.getRect(
        find
            .ancestor(
              of: find.text('Eigene Nachricht'),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      final Rect theirsRect = tester.getRect(
        find
            .ancestor(
              of: find.text('Antwort'),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(mineRect.right, 390 - 16);
      expect(theirsRect.left, 16);
      expect(theirsRect.width, lessThanOrEqualTo(358 * 0.8 + 0.01));
      expect(backdropCount(tester), 0);
    });

    testWidgets('Semantik-Präfix', (WidgetTester tester) async {
      final SemanticsHandle h = tester.ensureSemantics();
      await pumpApp(
        tester,
        const ChatBubble(
          text: 'Antwort',
          fromMe: false,
          semanticsLabel: 'Praxis Müller: Antwort',
        ),
      );
      expect(find.bySemanticsLabel('Praxis Müller: Antwort'), findsOneWidget);
      h.dispose();
    });
  });

  group('ContactRow (UI-79)', () {
    ExampleContact contact(String id) =>
        kExampleContacts.firstWhere((ExampleContact c) => c.id == id);

    testWidgets('≥ 72 dp, ganze Zeile antippbar, Name bodyStrong, Vorschau '
        'secondary text-2 umbrechend, Zeit caption text-3', (
      WidgetTester tester,
    ) async {
      int taps = 0;
      await pumpApp(
        tester,
        Padding(
          padding: const EdgeInsets.all(16),
          child: ContactRow(
            contact: contact('physio-mueller'),
            vorname: 'Jakob',
            onPressed: () => taps++,
          ),
        ),
        textScale: 2,
        size: Viewports.small,
      );
      final Rect row = tester.getRect(find.byType(ContactRow));
      expect(row.height, greaterThanOrEqualTo(72));
      expect(tester.takeException(), isNull);
      // Ganze Zeile: ein Tipp links außen und rechts außen trifft.
      await tester.tapAt(row.centerLeft + const Offset(2, 0));
      await tester.tapAt(row.centerRight - const Offset(2, 0));
      await tester.tapAt(row.topCenter + const Offset(0, 2));
      await tester.tapAt(row.bottomCenter - const Offset(0, 2));
      expect(taps, 4);
      final CuraColors c = colorsAt(tester, find.byType(ContactRow));
      expect(
        tester.widget<Text>(find.text('Praxis Müller')).style!.color,
        c.text1,
      );
      final Text preview = tester.widget(find.text(S.examplePhysioLine3));
      expect(preview.style!.color, c.text2);
      expect(preview.maxLines, isNull, reason: 'bricht um, nie abgeschnitten');
      expect(tester.widget<Text>(find.text('Mo')).style!.color, c.text2);
    });

    testWidgets('v3: Initialen-Avatar (raised), Rolle als Wort, Ungelesen-Zahl '
        'im Feld error mit „N ungelesen“ im Label', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle h = tester.ensureSemantics();
      await pumpApp(
        tester,
        ContactRow(
          contact: contact('aerzte-weber'),
          vorname: 'Jakob',
          unread: 3,
          onPressed: () {},
        ),
      );
      expect(find.text(contact('aerzte-weber').role), findsOneWidget);
      expect(find.byType(Avatar), findsOneWidget);
      final CuraColors c = colorsAt(tester, find.byType(ContactRow));
      expect(find.text('3'), findsOneWidget);
      final BoxDecoration badge =
          tester
                  .widget<DecoratedBox>(
                    find
                        .ancestor(
                          of: find.text('3'),
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      expect(badge.color, c.error);
      expect(
        find.bySemanticsLabel(
          RegExp(r'Beispielkontakt .*, 3 ungelesen\. Letzte Nachricht'),
        ),
        findsOneWidget,
      );
      h.dispose();
    });

    testWidgets('Semantik: Beispielkontakt …, Öffnet Beispiel-Chat', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle h = tester.ensureSemantics();
      await pumpApp(
        tester,
        ContactRow(
          contact: contact('physio-mueller'),
          vorname: 'Jakob',
          onPressed: () {},
        ),
      );
      expect(
        find.bySemanticsLabel(
          'Beispielkontakt Praxis Müller, Physio. Letzte Nachricht: '
          'Bring bitte Sportschuhe mit., Montag. Öffnet Beispiel-Chat.',
        ),
        findsOneWidget,
      );
      h.dispose();
    });
  });

  group('CuraFullscreenRoute (UI-86, Plan 4.4)', () {
    Future<NavigatorState> pumpHost(
      WidgetTester tester, {
      bool reduced = false,
    }) async {
      if (reduced) {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
      }
      await pumpApp(tester, const Text('Grund'));
      return Navigator.of(tester.element(find.text('Grund')));
    }

    testWidgets('Einblenden plus 24 dp Schiebung von rechts in dur-base', (
      WidgetTester tester,
    ) async {
      final NavigatorState nav = await pumpHost(tester);
      nav.push<void>(
        CuraFullscreenRoute<void>(
          context: tester.element(find.text('Grund')),
          routeLabel: 'Test',
          builder: (BuildContext context) => const Text('Neu'),
        ),
      );
      await tester.pump();
      await tester.pump();
      final double start = tester.getTopLeft(find.text('Neu')).dx;
      await tester.pump(const Duration(milliseconds: 100));
      final double mid = tester.getTopLeft(find.text('Neu')).dx;
      await tester.pumpAndSettle();
      final double end = tester.getTopLeft(find.text('Neu')).dx;
      expect(start - end, lessThanOrEqualTo(24.001));
      expect(start - end, greaterThan(15), reason: 'beginnt ca. 24 dp rechts');
      expect(mid, lessThan(start));
      expect(mid, greaterThan(end));
    });

    testWidgets('Bewegung reduzieren: keine Schiebung, nach 121 ms keine '
        'laufende Animation', (WidgetTester tester) async {
      final NavigatorState nav = await pumpHost(tester, reduced: true);
      nav.push<void>(
        CuraFullscreenRoute<void>(
          context: tester.element(find.text('Grund')),
          routeLabel: 'Test',
          builder: (BuildContext context) => const Text('Neu'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      final double start = tester.getTopLeft(find.text('Neu')).dx;
      await tester.pump(const Duration(milliseconds: 121));
      await tester.pump(const Duration(milliseconds: 1));
      expect(tester.getTopLeft(find.text('Neu')).dx, start);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('opak, kein Scrim, kein Blur; Routenname für den '
        'Screenreader; Zurück schließt', (WidgetTester tester) async {
      final SemanticsHandle h = tester.ensureSemantics();
      final NavigatorState nav = await pumpHost(tester);
      final CuraFullscreenRoute<void> route = CuraFullscreenRoute<void>(
        context: tester.element(find.text('Grund')),
        routeLabel: 'Manny, Chat',
        builder: (BuildContext context) => const Text('Neu'),
      );
      nav.push<void>(route);
      await tester.pumpAndSettle();
      expect(route.opaque, isTrue);
      expect(route.barrierColor, isNull);
      expect(route.barrierDismissible, isFalse);
      expect(find.text('Grund'), findsNothing, reason: 'verdeckt (opak)');
      expect(backdropCount(tester), 0);
      expect(find.bySemanticsLabel('Manny, Chat'), findsWidgets);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Neu'), findsNothing);
      expect(find.text('Grund'), findsOneWidget);
      h.dispose();
    });
  });
}
