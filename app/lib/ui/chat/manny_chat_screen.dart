// `MannyChatScreen` (Design-Brief v3 7.10): Vollbild-Route mit dem
// **Beispielverlauf**. Kopf (Zurück, Manny-Avatar, „Manny“, „Dein
// Reha-Begleiter“), feste Karte „Beispielverlauf“ (`NoticeCard info`), die
// Nachrichten aus der `MannyChatSource` (Datenobjekte, nicht fest verdrahtete
// Widgets), unten die Hinweiszeile, die deaktivierte Eingabeleiste und der
// Disclaimer. Eigene Blasen in `lead`, Manny in `raised`.
//
// Schreiben ist nicht möglich: nichts wird gesendet, gespeichert oder
// abgerufen (UI-82). Der Screen liest nur den Vornamen aus dem Zustand und
// die Nachrichten aus der Quelle. Kein Mikrofon, kein „Neuer Chat“, kein
// Menü, keine Vorschlags-Chips.
import 'package:flutter/widgets.dart';

import '../../data/manny_chat_source.dart';
import '../../l10n/strings_de.dart';
import '../../logic/chat_model.dart';
import '../../state/app_scope.dart';
import '../../state/chat_source_scope.dart';
import '../components/avatar.dart';
import '../components/notice_card.dart';
import '../routes/cura_fullscreen_route.dart';
import 'chat_frame.dart';
import 'chat_messages.dart';

class MannyChatScreen extends StatelessWidget {
  const MannyChatScreen({super.key});

  /// Vollbild-Route „Manny, Chat“.
  static Route<void> route(BuildContext context) => CuraFullscreenRoute<void>(
    context: context,
    routeLabel: S.chatRouteName,
    builder: (BuildContext context) => const MannyChatScreen(),
  );

  @override
  Widget build(BuildContext context) {
    final MannyChatSource source = ChatSourceScope.of(context);
    final String vorname = AppScope.of(context).state.onboarding.firstName;
    final List<ChatMessage> messages = source.messages(vorname);
    return ChatFrame(
      header: const ChatTopBar(
        title: S.chatTitle,
        subtitle: S.chatSubtitle,
        leading: Avatar.manny(),
      ),
      notice: const NoticeCard(
        kind: NoticeKind.info,
        title: S.chatNoticeLabel,
        message: S.chatNoticeText,
      ),
      hint: const ChatHintLine(text: S.chatHint),
      composer: const ChatInputBar(
        placeholder: S.chatComposerPlaceholder,
        semanticsLabel: S.chatComposerSemantics,
        sendSemanticsLabel: S.chatSendSemantics,
      ),
      disclaimer: const ChatDisclaimerText(text: S.chatDisclaimer),
      bodyBuilder: (BuildContext context, ChatScaffoldExtras extras) {
        return ChatMessages(
          messages: messages,
          leading: extras.leading,
          trailing: extras.trailing,
        );
      },
    );
  }
}
