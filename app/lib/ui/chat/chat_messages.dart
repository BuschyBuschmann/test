// `ChatMessages` (Design-Brief v3 7.10): stellt eine Liste von
// `ChatMessage`-Objekten dar (Datenmodell KS-4: Autor, Art, Status), nicht
// fest verdrahtete Widgets.
//
// - Manny: Blase links in `raised` (`ChatBubble`), vor jedem Manny-Block der
//   Kopf als `Avatar.manny` (40 dp); die folgenden Blasen des Blocks stehen
//   unter dem Text der ersten.
// - Nutzer: Blase rechts in `lead` mit `onLead`.
// - Hinweis (Autor `notice`): `NoticeCard info`, volle Breite.
// - Art `disclaimer`: Zeile `meta`, `text2`, mittig.
// - Abstände: 20 dp zwischen Nachrichten, 8 dp innerhalb eines Manny-Blocks.
// - Semantik: „Manny: …“ und „Du: …“.
// Die Auswahl läuft über erschöpfende `switch`-Ausdrücke ohne `default`: ein
// neuer Enum-Wert meldet dem Compiler jede Lücke.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/chat_model.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/avatar.dart';
import '../components/chat_list_view.dart';
import '../components/notice_card.dart';
import '../messages/chat_bubble.dart';

class ChatMessages extends StatelessWidget {
  const ChatMessages({
    super.key,
    required this.messages,
    this.leading,
    this.trailing,
    this.controller,
  });

  final List<ChatMessage> messages;

  /// Element vor der ersten Nachricht (scrollt mit).
  final Widget? leading;

  /// Element nach der letzten Nachricht (Hinweiszeile und Disclaimer ab
  /// Textskalierung 1,5).
  final Widget? trailing;
  final ScrollController? controller;

  /// Aufeinanderfolgende Manny-Texte bilden einen Block.
  static bool _continuesBlock(ChatMessage? previous, ChatMessage m) =>
      previous != null &&
      previous.author == ChatAuthor.manny &&
      m.author == ChatAuthor.manny &&
      previous.kind != ChatKind.disclaimer &&
      m.kind != ChatKind.disclaimer;

  @override
  Widget build(BuildContext context) {
    final List<Widget> items = <Widget>[];
    ChatMessage? previous;
    for (final ChatMessage m in messages) {
      final bool sameBlock = _continuesBlock(previous, m);
      final double gap = previous == null
          ? 0
          : (sameBlock ? CuraSpace.blockGap : CuraSpace.messageGap);
      items.add(
        Padding(
          padding: EdgeInsets.only(top: gap),
          child: _MessageView(message: m, showAvatar: !sameBlock),
        ),
      );
      previous = m;
    }
    final Widget? tail = trailing;
    if (tail != null) {
      items.add(
        Padding(
          padding: const EdgeInsets.only(top: CuraSpace.messageGap),
          child: tail,
        ),
      );
    }
    return ChatListView(
      controller: controller,
      leading: leading,
      children: items,
    );
  }
}

class _MessageView extends StatelessWidget {
  const _MessageView({required this.message, required this.showAvatar});

  final ChatMessage message;
  final bool showAvatar;

  @override
  Widget build(BuildContext context) {
    final ChatMessage m = message;
    // Art zuerst: der Disclaimer ist eine eigene Zeile unabhängig vom Autor.
    return switch (m.kind) {
      ChatKind.disclaimer => _DisclaimerLine(text: m.text),
      ChatKind.text ||
      ChatKind.escalation ||
      ChatKind.bubble => switch (m.author) {
        ChatAuthor.manny => _MannyBubbleRow(
          text: m.text,
          showAvatar: showAvatar,
        ),
        ChatAuthor.user => ChatBubble(
          text: m.text,
          fromMe: true,
          semanticsLabel: S.chatFromYou(m.text),
        ),
        ChatAuthor.notice => NoticeCard(kind: NoticeKind.info, message: m.text),
      },
    };
  }
}

/// Manny-Block: Avatar (40 dp) links, die Blase rechts daneben. Bei
/// Folgenachrichten bleibt die Spalte des Avatars leer.
class _MannyBubbleRow extends StatelessWidget {
  const _MannyBubbleRow({required this.text, required this.showAvatar});

  final String text;
  final bool showAvatar;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: CuraDim.avatarSmall,
          child: showAvatar ? const Avatar.manny() : null,
        ),
        const SizedBox(width: CuraSpace.s2),
        Expanded(
          child: ChatBubble(
            text: text,
            fromMe: false,
            semanticsLabel: S.chatFromManny(text),
          ),
        ),
      ],
    );
  }
}

class _DisclaimerLine extends StatelessWidget {
  const _DisclaimerLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Semantics(
      container: true,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: t.meta.copyWith(color: c.text2),
      ),
    );
  }
}
