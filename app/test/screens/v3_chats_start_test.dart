// V3-4: Chats (UI-V3-58), Start (Laden, Fehler; Brief 8) und die v3-Bausteine
// der Bereiche Chats, Onboarding und Deine Daten (UI-V3-57, UI-V3-60, UI-V3-62):
// Semantik „Chats, N ungelesen“, deaktivierte Eingabe, keine Glas-, Blur- und
// Welt-Bausteine, Ladeansicht mit Kreis nach 300 ms, Fehleransicht mit Aktion.
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/state/app_scope.dart';
import 'package:curaone/theme/cura_icons.dart';
import 'package:curaone/ui/chat/chat_frame.dart';
import 'package:curaone/ui/components/bottom_nav.dart';
import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:curaone/ui/components/glass_card.dart';
import 'package:curaone/ui/components/header_card.dart';
import 'package:curaone/ui/components/notice_card.dart';
import 'package:curaone/ui/components/opaque_surface.dart';
import 'package:curaone/ui/messages/chats_screen.dart';
import 'package:curaone/ui/messages/example_contacts.dart';
import 'package:curaone/ui/start/start_error_view.dart';
import 'package:curaone/ui/start/start_loading_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/backdrops.dart';
import '../support/controller_harness.dart';
import '../support/pump_app.dart';

void main() {
  group('Chats (UI-V3-58)', () {
    testWidgets('Semantik „Chats, N ungelesen“: Liste als Gruppe, Zeile mit '
        'Zähler, Leiste mit Badge', (WidgetTester tester) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      final Harness h = await Harness.onboarded();
      addTearDown(h.dispose);
      await pumpApp(
        tester,
        AppScope(
          controller: h.controller,
          child: const ChatsScreen(
            unread: <String, int>{'physio-mueller': 2, 'familie-mama': 1},
          ),
        ),
      );
      expect(
        find.bySemanticsLabel(S.navUnread(S.chatsTitle, 3)),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r', 2 ungelesen\. Letzte Nachricht')),
        findsOneWidget,
      );
      expect(find.text('2'), findsOneWidget);
      await pumpApp(
        tester,
        BottomNav(
          items: <BottomNavItem>[
            BottomNavItem(icon: CuraIcons.route, label: S.navPath),
            BottomNavItem(icon: CuraIcons.chat, label: S.navChats, badge: 3),
          ],
          selectedIndex: 1,
          onSelected: (int _) {},
        ),
      );
      await tester.pump();
      expect(find.bySemanticsLabel('Chats, 3 ungelesen'), findsOneWidget);
      sem.dispose();
    });

    testWidgets('keine Glas-, Welt- und Blur-Bausteine; Beispieldaten als '
        'NoticeCard', (WidgetTester tester) async {
      final Harness h = await Harness.onboarded();
      addTearDown(h.dispose);
      await pumpApp(
        tester,
        AppScope(controller: h.controller, child: const ChatsScreen()),
      );
      expect(find.byType(GlassCard), findsNothing);
      expect(find.byType(OpaqueSurface), findsNothing);
      expect(find.byType(HeaderCard), findsNothing);
      expect(activeBackdrops(), findsNothing);
      expect(find.byType(NoticeCard), findsOneWidget);
      expect(find.text(S.chatsExampleLabel), findsOneWidget);
      expect(find.byType(NoticeCard), findsOneWidget);
      expect(kExampleContacts, isNotEmpty);
    });

    testWidgets('Eingabeleiste: deaktiviert, kein Textfeld, 48 dp', (
      WidgetTester tester,
    ) async {
      await pumpApp(
        tester,
        const ChatInputBar(
          placeholder: S.chatComposerPlaceholder,
          semanticsLabel: S.chatComposerSemantics,
          sendSemanticsLabel: S.chatSendSemantics,
        ),
      );
      expect(find.byType(TextField), findsNothing);
      expect(
        tester.getSize(find.byType(ChatInputBar)).height,
        greaterThanOrEqualTo(48),
      );
    });
  });

  group('Start (Brief 8)', () {
    testWidgets('Laden: statische Platzhalter, nach 300 ms Kreis und Text '
        '„Wird geladen“ als Live-Region', (WidgetTester tester) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      await pumpApp(tester, const StartLoadingScreen());
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text(S.loading), findsNothing);
      await tester.pump(const Duration(milliseconds: 301));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text(S.loading), findsOneWidget);
      expect(find.bySemanticsLabel(S.loading), findsOneWidget);
      expect(find.byType(GlassCard), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      sem.dispose();
    });

    testWidgets('Fehler: NoticeCard error mit „Nochmal versuchen“', (
      WidgetTester tester,
    ) async {
      int retries = 0;
      await pumpApp(tester, StartErrorView(onRetry: () => retries++));
      final NoticeCard n = tester.widget(find.byType(NoticeCard));
      expect(n.kind, NoticeKind.error);
      expect(find.text(S.startLoadError), findsOneWidget);
      await tester.tap(find.widgetWithText(SecondaryButton, S.retry));
      expect(retries, 1);
    });
  });
}
