// Unverbindlicher Platzhalter, keine Spec (Brief-Ergänzung 2, K10).
//
// `ExampleChatScreen` (Design-Brief v3 7.10): Vollbild-Route „Beispiel-Chat
// [Name]“. Kopf mit Avatar 40 dp, Name und „[Rolle] · Beispiel“, feste Karte
// „Beispiel-Chat. Nur zum Ansehen.“ (`NoticeCard info`), Verlauf aus
// `ChatBubble`s (eigene rechts in `lead`, Gegenüber links in `raised`, eine
// Tagesüberschrift), unten die Hinweiszeile „Schreiben in Chats folgt bald.“
// und die deaktivierte Eingabeleiste „Nachricht“, **ohne** Disclaimer (der
// gehört nur in den Manny-Chat). Der Chat sieht bewusst anders aus als der
// Manny-Chat (Blasen beidseitig, kein Manny-Avatar), damit KI und Mensch nicht
// verwechselt werden. Nichts wird gesendet oder gespeichert.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../state/app_scope.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../chat/chat_frame.dart';
import '../components/avatar.dart';
import '../components/chat_list_view.dart';
import '../components/notice_card.dart';
import '../routes/cura_fullscreen_route.dart';
import 'chat_bubble.dart';
import 'example_contacts.dart';

class ExampleChatScreen extends StatelessWidget {
  const ExampleChatScreen({super.key, required this.contact});

  final ExampleContact contact;

  /// Vollbild-Route „Beispiel-Chat [Name]“.
  static Route<void> route(BuildContext context, ExampleContact contact) =>
      CuraFullscreenRoute<void>(
        context: context,
        routeLabel: S.exampleChatRouteName(contact.name),
        builder: (BuildContext context) => ExampleChatScreen(contact: contact),
      );

  /// Abstand über Blase [i]: 12 dp unter der Tagesüberschrift, 8 dp zwischen
  /// Blasen derselben Seite, 20 dp bei Seitenwechsel.
  static double _gapBefore(List<ExampleLine> lines, int i) {
    if (i == 0) return CuraSpace.s3;
    return lines[i - 1].fromMe == lines[i].fromMe
        ? CuraSpace.blockGap
        : CuraSpace.messageGap;
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final String vorname = AppScope.of(context).state.onboarding.firstName;
    final List<ExampleLine> lines = contact.lines(vorname);
    return ChatFrame(
      header: ChatTopBar(
        title: contact.name,
        subtitle: S.roleExample(contact.role),
        leading: Avatar(initials: contact.initials),
      ),
      notice: const NoticeCard(
        kind: NoticeKind.info,
        message: S.exampleChatNotice,
      ),
      hint: const ChatHintLine(text: S.exampleChatHint),
      composer: ChatInputBar(
        placeholder: S.exampleChatPlaceholder,
        semanticsLabel: S.exampleChatComposerSemantics(contact.name),
        sendSemanticsLabel: S.chatSendSemantics,
      ),
      bodyBuilder: (BuildContext context, ChatScaffoldExtras extras) {
        final Widget? tail = extras.trailing;
        return ChatListView(
          leading: extras.leading,
          firstMessageIndex: 1, // nach der Tagesüberschrift
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                contact.dayLong(),
                textAlign: TextAlign.center,
                style: t.meta.copyWith(color: c.text2),
              ),
            ),
            for (int i = 0; i < lines.length; i++)
              Padding(
                padding: EdgeInsets.only(top: _gapBefore(lines, i)),
                child: ChatBubble(
                  text: lines[i].text,
                  fromMe: lines[i].fromMe,
                  semanticsLabel: lines[i].fromMe
                      ? S.chatFromYou(lines[i].text)
                      : S.chatFromPerson(contact.name, lines[i].text),
                ),
              ),
            if (tail != null)
              Padding(
                padding: const EdgeInsets.only(top: CuraSpace.messageGap),
                child: tail,
              ),
          ],
        );
      },
    );
  }
}
