// Unverbindlicher Platzhalter, keine Spec (Brief-Ergänzung 2, K10).
//
// `ChatsScreen` (Design-Brief v3 7.10): das Ziel „Chats“ der Leiste. Titel
// „Chats“ (`PageHeader`), darunter **Manny angeheftet** als oberste
// Unterhaltung (Avatar mit Kopf, „Manny“, „Angeheftet“ mit Nadel-Symbol und
// Text, nicht entfernbar), die Karte „Beispieldaten“ (`NoticeCard info`) und
// die Beispielkontakte in ihren Abschnitten (Physio, Familie, Freunde, Ärzte),
// je Abschnitt eine `CuraCard` mit Zeilen und Haarlinien. Initialen-Avatare,
// keine Personenfotos. Tipp auf eine Zeile öffnet den Vollbild-Chat über der
// Home-Route (ohne Leiste); der Fokus kehrt auf die Zeile zurück. Alles nur
// zum Ansehen: nichts wird gesendet oder gespeichert.
//
// Ungelesen: Die Beispieldaten tragen keinen Zähler (V2-20). Echte Chats
// geben ihn über [unread] (Kontakt-Id → Anzahl) hinein; die Zeile zeigt ihn
// im Feld `error`, die Liste liest sich als Gruppe „Chats, N ungelesen“. Das
// Badge der Leiste („Chats, N ungelesen“) setzt die Shell.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../state/app_scope.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/avatar.dart';
import '../components/cura_card.dart';
import '../components/cura_pressable.dart';
import '../components/notice_card.dart';
import '../components/page_header.dart';
import '../components/tab_page.dart';
import '../home/home_shell.dart';
import '../routes/app_routes.dart';
import 'contact_row.dart';
import 'example_contacts.dart';

class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key, this.unread = const <String, int>{}});

  /// Ungelesene Nachrichten je Kontakt-Id (leer = keine).
  final Map<String, int> unread;

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  final FocusNode _mannyFocus = FocusNode(debugLabel: 'Chat Manny');
  final Map<String, FocusNode> _focus = <String, FocusNode>{
    for (final ExampleContact c in kExampleContacts) c.id: FocusNode(),
  };

  @override
  void dispose() {
    _mannyFocus.dispose();
    for (final FocusNode n in _focus.values) {
      n.dispose();
    }
    super.dispose();
  }

  void _openExample(ExampleContact contact) {
    HomeShellScope.of(context).openFullscreen(
      AppRoutes.exampleChat(context, contact),
      _focus[contact.id]!,
    );
  }

  /// 4 dp um jede Zeile plus Haarlinie: mindestens 8 dp zwischen zwei Zielen
  /// (Brief 3.3, UI-32).
  static Widget _separated(CuraColors c, List<Widget> rows) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < rows.length; i++) ...<Widget>[
          if (i > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: CuraSpace.s2),
              child: SizedBox(
                height: CuraSize.hairline,
                child: ColoredBox(color: c.hair),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: CuraSpace.s1),
            child: rows[i],
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final String vorname = AppScope.of(context).state.onboarding.firstName;
    final int total = widget.unread.values.fold<int>(
      0,
      (int a, int b) => a + b,
    );
    final Widget sections = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final ExampleSection section in ExampleSection.values)
          Padding(
            padding: EdgeInsets.only(
              top: section == ExampleSection.values.first ? 0 : CuraSpace.s3,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(bottom: CuraSpace.s2),
                  child: Semantics(
                    header: true,
                    child: Text(
                      section.title,
                      style: t.body.copyWith(color: c.text2),
                    ),
                  ),
                ),
                CuraCard(
                  padding: const EdgeInsets.all(CuraSpace.s1),
                  child: _separated(c, <Widget>[
                    for (final ExampleContact contact in exampleContactsIn(
                      section,
                    ))
                      ContactRow(
                        contact: contact,
                        vorname: vorname,
                        focusNode: _focus[contact.id],
                        unread: widget.unread[contact.id] ?? 0,
                        onPressed: () => _openExample(contact),
                      ),
                  ]),
                ),
              ],
            ),
          ),
      ],
    );
    return TabPage(
      header: const PageHeader(title: S.chatsTitle),
      children: <Widget>[
        CuraCard(
          padding: const EdgeInsets.all(CuraSpace.s1),
          child: _MannyRow(
            focusNode: _mannyFocus,
            onPressed: () =>
                HomeShellScope.of(context).openChat(trigger: _mannyFocus),
          ),
        ),
        const NoticeCard(
          kind: NoticeKind.info,
          title: S.chatsExampleLabel,
          message: S.messagesNotice,
        ),
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: total > 0 ? S.navUnread(S.chatsTitle, total) : null,
          child: sections,
        ),
      ],
    );
  }
}

/// Manny, angeheftet: Kopf-Avatar (48 dp), Name, Rolle und die Marke
/// „Angeheftet“ (Symbol **und** Text). Ein Semantik-Knoten.
class _MannyRow extends StatelessWidget {
  const _MannyRow({required this.onPressed, required this.focusNode});

  final VoidCallback onPressed;
  final FocusNode focusNode;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return CuraPressable(
      onPressed: onPressed,
      focusNode: focusNode,
      semanticLabel: S.chatsMannyRowLabel,
      ringRadius: CuraRadius.control,
      builder: (BuildContext context, bool pressed) {
        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: CuraSize.contactRowMin),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: pressed ? c.raised : null,
              borderRadius: BorderRadius.circular(CuraRadius.control),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: CuraSpace.s2,
                vertical: CuraSpace.s3,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Avatar.manny(size: CuraDim.avatarLarge),
                  const SizedBox(width: CuraSpace.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          S.chatTitle,
                          style: t.bodyStrong.copyWith(color: c.text1),
                        ),
                        Text(
                          S.chatSubtitle,
                          style: t.secondary.copyWith(color: c.text2),
                        ),
                        const SizedBox(height: CuraSpace.s1),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            CuraIcon(CuraIcons.pin, color: c.text2),
                            const SizedBox(width: CuraSpace.s1),
                            Flexible(
                              child: Text(
                                S.chatsPinned,
                                style: t.meta.copyWith(color: c.text2),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
