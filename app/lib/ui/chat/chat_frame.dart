// Gerüst und Bausteine der Chat-Vollbilder (Design-Brief v3 7.10): Manny-Chat
// und Beispiel-Chats, ohne Leiste und ohne Button-Gruppe. Grund `page`
// (kein Welt-Hintergrund), opak, kein Blur.
//
// - [ChatFrame]: Kopf ([ChatTopBar], Haarlinie unten, Marker `header`),
//   optional die Hinweiskarte, der Inhalt, optional der feste Fuß
//   (Hinweiszeile, Eingabeleiste, Disclaimer; Marker `overlay:chat-footer`).
//   Die Fußlogik (K6: ab 150 % Schrift oder unter 400 dp Höhe wandern
//   Hinweiskarte, Hinweiszeile und Disclaimer in die Liste) ist die von
//   `ChatFooterLayout`. Escape schließt die Route.
// - [ChatTopBar]: Zurück 48 dp (Anfangsfokus), Avatar 40 dp, Titel `title`,
//   Untertitel `secondary`.
// - [ChatInputBar]: Eingabe 48 dp `raised`, Radius 10, und Senden-Knopf 48 dp.
//   Beides ist **deaktiviert** (schreiben folgt später): keine Tastatur,
//   nicht fokussierbar, der Screenreader liest „noch nicht verfügbar“.
import 'package:flutter/semantics.dart' show OrdinalSortKey;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/chat_screen_scaffold.dart'
    show ChatBodyBuilder, ChatFooterLayout, ChatScaffoldExtras;
import '../components/cura_icon_button.dart';
import '../components/probe_keys.dart';
import '../components/screen_frame.dart';

export '../components/chat_screen_scaffold.dart'
    show ChatBodyBuilder, ChatScaffoldExtras;

class ChatFrame extends StatelessWidget {
  const ChatFrame({
    super.key,
    required this.header,
    required this.bodyBuilder,
    this.notice,
    this.hint,
    this.composer,
    this.disclaimer,
  });

  /// [ChatTopBar].
  final Widget header;

  /// Hinweiskarte („Beispielverlauf“), fest unter dem Kopf; unter den
  /// Bedingungen von [ChatFooterLayout.scrollsAlong] erstes Listenelement.
  final Widget? notice;
  final Widget? hint;
  final Widget? composer;
  final Widget? disclaimer;

  /// Baut den Inhalt; [ChatScaffoldExtras] trägt, was in die Liste gehört.
  final ChatBodyBuilder bodyBuilder;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final bool along = ChatFooterLayout.scrollsAlong(context);
    final Widget? card = notice;
    final List<Widget> tail = <Widget>[
      if (along && hint != null) hint!,
      if (along && disclaimer != null) disclaimer!,
    ];
    final ChatScaffoldExtras extras = ChatScaffoldExtras(
      leading: along ? card : null,
      trailing: tail.isEmpty
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int i = 0; i < tail.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: CuraSpace.s2),
                  tail[i],
                ],
              ],
            ),
    );
    // Shortcuts/Actions unterhalb des `Scaffold`: er registriert selbst eine
    // `DismissIntent`-Aktion (Drawer), die sonst vor unserer greift.
    return ScreenFrame(
      world: false,
      resizeToAvoidBottomInset: false,
      child: Shortcuts(
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
        },
        child: Actions(
          actions: <Type, Action<Intent>>{
            DismissIntent: CallbackAction<DismissIntent>(
              onInvoke: (DismissIntent _) {
                Navigator.of(context).maybePop();
                return null;
              },
            ),
          },
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                KeyedSubtree(
                  key: ProbeKeys.header,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.page,
                      border: Border(
                        bottom: BorderSide(
                          color: c.hair,
                          width: CuraSize.hairline,
                        ),
                      ),
                    ),
                    child: header,
                  ),
                ),
                if (card != null && !along)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      CuraSpace.pageMargin,
                      CuraSpace.s3,
                      CuraSpace.pageMargin,
                      0,
                    ),
                    child: card,
                  ),
                Expanded(child: bodyBuilder(context, extras)),
                if (composer != null)
                  ChatFooterLayout(
                    along: along,
                    composer: composer!,
                    hint: hint,
                    disclaimer: disclaimer,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Kopf eines Chats. Der Screenreader liest zuerst den Titel (Sortierschlüssel),
/// danach „Zurück“; die Tastatur beginnt beim Zurück-Pfeil.
class ChatTopBar extends StatelessWidget {
  const ChatTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
  });

  final String title;
  final String? subtitle;

  /// `Avatar` (40 dp) links neben dem Titel.
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          CuraSpace.s2,
          CuraSpace.s2,
          CuraSpace.pageMargin,
          CuraSpace.s2,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Semantics(
              container: true,
              sortKey: const OrdinalSortKey(1),
              child: CuraIconButton(
                icon: CuraIcons.arrowLeft,
                tooltip: S.back,
                autofocus: true,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
            const SizedBox(width: CuraSpace.s2),
            if (leading != null) ...<Widget>[
              leading!,
              const SizedBox(width: CuraSpace.s3),
            ],
            Expanded(
              child: Semantics(
                container: true,
                header: true,
                sortKey: const OrdinalSortKey(0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // Der Titel skaliert höchstens mit 150 % (kein Umbruch
                    // mitten im Wort bei 200 % auf 320 dp); Namen im
                    // Untertitel behalten die volle Skalierung.
                    MediaQuery.withClampedTextScaling(
                      maxScaleFactor: CuraSize.headerTitleMaxTextScale,
                      child: Text(
                        title,
                        style: t.title.copyWith(color: c.text1),
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: t.secondary.copyWith(color: c.text2),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Eingabeleiste, **deaktiviert**: Platzhalter und Senden-Knopf (48 dp).
class ChatInputBar extends StatelessWidget {
  const ChatInputBar({
    super.key,
    required this.placeholder,
    required this.semanticsLabel,
    required this.sendSemanticsLabel,
  });

  /// Platzhaltertext („Schreib Manny“, „Nachricht“).
  final String placeholder;

  /// Screenreader: „Nachricht an Manny, noch nicht verfügbar“.
  final String semanticsLabel;

  /// Screenreader: „Senden, noch nicht verfügbar“.
  final String sendSemanticsLabel;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return ExcludeFocus(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Semantics(
              container: true,
              label: semanticsLabel,
              excludeSemantics: true,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.raised,
                  borderRadius: BorderRadius.circular(CuraRadius.control),
                  border: c.highContrast
                      ? Border.all(
                          color: c.control,
                          width: CuraSize.controlBorder,
                        )
                      : null,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: CuraSize.touchTarget,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: CuraSpace.s4,
                      vertical: CuraSpace.s3,
                    ),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        placeholder,
                        style: t.body.copyWith(color: c.text2),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: CuraSpace.s2),
          Semantics(
            container: true,
            button: true,
            enabled: false,
            label: sendSemanticsLabel,
            excludeSemantics: true,
            child: SizedBox.square(
              dimension: CuraSize.touchTarget,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.raised,
                  borderRadius: BorderRadius.circular(CuraRadius.control),
                  border: Border.all(
                    color: c.control,
                    width: CuraSize.controlBorder,
                  ),
                ),
                child: Center(child: CuraIcon(CuraIcons.send, color: c.text3)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Hinweiszeile über der Leiste: Info-Symbol plus Text (`secondary`).
class ChatHintLine extends StatelessWidget {
  const ChatHintLine({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: CuraSpace.s1),
            child: CuraIcon(CuraIcons.info, color: c.text2),
          ),
          const SizedBox(width: CuraSpace.s2),
          Expanded(
            child: Text(text, style: t.secondary.copyWith(color: c.text1)),
          ),
        ],
      ),
    );
  }
}

/// Disclaimer unter der Leiste: `meta`, `text2`, mittig.
class ChatDisclaimerText extends StatelessWidget {
  const ChatDisclaimerText({super.key, required this.text});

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
