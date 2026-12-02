// `ChatFooterLayout` (Ergänzung 2, Abschnitt 2, 2.1, 2.2; Plan 4.4, 9): der
// feste Fuß der Chat-Vollbilder (Manny-Chat, Beispiel-Chat) ohne Leiste.
// Das Gerüst selbst ist `ChatFrame` (`lib/ui/chat/chat_frame.dart`).
//
// `ChatFooterLayout`: Der Fuß belegt höchstens 40 % der Höhe. Ab Textskalierung
// 1,5 **oder** bei verfügbarer Höhe unter 400 dp (K6; Route ohne Systemleisten
// und ohne Tastatur) wandern Hinweiszeile und Disclaimer ans Ende der Liste
// (scrollen mit); die Leiste bleibt fest. Unter denselben Bedingungen wandert
// die Hinweiskarte (Manny-Chat und Beispiel-Chat) als erstes Element in die
// Liste; der Inhalt muss `extras.leading` darum immer zeigen.
import 'package:flutter/material.dart';

import '../../theme/cura_metrics.dart';
import 'probe_keys.dart';

/// Elemente, die ab Textskalierung 1,5 in die Liste wandern.
class ChatScaffoldExtras {
  const ChatScaffoldExtras({this.leading, this.trailing});

  /// Vor dem ersten Eintrag (Hinweiskarte der Nachrichten).
  final Widget? leading;

  /// Nach dem letzten Eintrag (Hinweiszeile und Disclaimer).
  final Widget? trailing;
}

typedef ChatBodyBuilder = Widget Function(
  BuildContext context,
  ChatScaffoldExtras extras,
);

/// Fester Fuß: Hinweiszeile, Eingabeleiste, Disclaimer (je nach
/// Textskalierung).
class ChatFooterLayout extends StatelessWidget {
  const ChatFooterLayout({
    super.key,
    required this.composer,
    required this.along,
    this.hint,
    this.disclaimer,
  });

  final Widget composer;
  final Widget? hint;
  final Widget? disclaimer;

  /// Hinweiszeile und Disclaimer stehen am Listenende statt im Fuß
  /// ([scrollsAlong], vom Gerüst außerhalb von `SafeArea` ermittelt).
  final bool along;

  /// Verfügbare Höhe der Route: ohne Systemleisten (Status-/Navigationsleiste)
  /// und ohne Tastatur (`size` enthält die View-Insets nie). Außerhalb von
  /// `SafeArea` aufrufen, sonst fehlen die Ränder.
  static double availableHeight(BuildContext context) {
    final MediaQueryData m = MediaQuery.of(context);
    return m.size.height - m.padding.vertical;
  }

  /// K6: ab Textskalierung 1,5 oder bei verfügbarer Höhe unter 400 dp
  /// scrollen Hinweiskarte, Hinweiszeile und Disclaimer mit.
  static bool scrollsAlong(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) >=
          CuraSize.textScaleScrollAlong ||
      availableHeight(context) < CuraSize.chatScrollAlongMaxHeight;

  @override
  Widget build(BuildContext context) {
    final Widget? top = along ? null : hint;
    final Widget? bottom = along ? null : disclaimer;
    return KeyedSubtree(
      key: ProbeKeys.chatFooter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          CuraSpace.pageMargin,
          CuraSpace.s2,
          CuraSpace.pageMargin,
          CuraSpace.pageMargin,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (top != null) ...<Widget>[
              top,
              const SizedBox(height: CuraSpace.s2),
            ],
            composer,
            if (bottom != null) ...<Widget>[
              const SizedBox(height: CuraSpace.s2),
              bottom,
            ],
          ],
        ),
      ),
    );
  }
}
