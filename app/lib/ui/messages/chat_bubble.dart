// Unverbindlicher Platzhalter, keine Spec (Brief-Ergänzung 2, K10).
//
// `ChatBubble` (Design-Brief v3 7.10): Blase im Chat. Eigene Nachrichten
// rechts in `lead` mit `onLead`, das Gegenüber links in `raised` mit `text1`.
// Radius 12, die Ecke zur Absenderseite (unten) 4 dp, höchstens 80 % der
// Breite, Innenabstand 12/16, `body`. Die Zugehörigkeit steht über
// Ausrichtung, Fläche **und** Screenreader-Präfix („Du: …“, „[Name]: …“), nie
// über Farbe allein. Bei Hohem Kontrast trägt die helle Blase einen Rand.
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';

class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.text,
    required this.fromMe,
    required this.semanticsLabel,
  });

  final String text;

  /// Eigene Nachricht (rechts); sonst das Gegenüber (links).
  final bool fromMe;

  /// „Du: …“ bzw. „[Name]: …“.
  final String semanticsLabel;

  /// Eckenradien: 12 dp, unten zur Absenderseite 4 dp.
  static BorderRadius shape({required bool fromMe}) => BorderRadius.only(
    topLeft: const Radius.circular(CuraRadius.card),
    topRight: const Radius.circular(CuraRadius.card),
    bottomLeft: Radius.circular(
      fromMe ? CuraRadius.card : CuraDim.bubbleCorner,
    ),
    bottomRight: Radius.circular(
      fromMe ? CuraDim.bubbleCorner : CuraRadius.card,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final Widget bubble = DecoratedBox(
      decoration: BoxDecoration(
        color: fromMe ? c.lead : c.raised,
        borderRadius: shape(fromMe: fromMe),
        border: !fromMe && c.highContrast
            ? Border.all(color: c.cardBorder, width: CuraSize.controlBorder)
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: CuraSize.bubblePaddingVertical,
          horizontal: CuraSize.bubblePaddingHorizontal,
        ),
        child: Text(
          text,
          style: t.body.copyWith(color: fromMe ? c.onLead : c.text1),
        ),
      ),
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        return Align(
          alignment: fromMe ? Alignment.centerRight : Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: box.maxWidth * CuraSize.bubbleWidthFactor,
            ),
            child: Semantics(
              container: true,
              label: semanticsLabel,
              excludeSemantics: true,
              child: bubble,
            ),
          ),
        );
      },
    );
  }
}
