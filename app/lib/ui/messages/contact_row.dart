// Unverbindlicher Platzhalter, keine Spec (Brief-Ergänzung 2, K10).
//
// `ContactRow` (Design-Brief v3 7.10): Zeile der Chats-Übersicht. Die **ganze
// Zeile** ist antippbar (mindestens 72 dp, Fokusring, gedrückt `raised`).
// Links der Initialen-Avatar (48 dp), daneben Name (`bodyStrong`) mit Rolle
// (`secondary`, `text2`) und die letzte Nachricht (`secondary`, `text2`, bricht
// um); rechts die Zeitangabe (`meta`, `text2`) und, bei ungelesenen
// Nachrichten, die Zahl in einem Feld `error` mit weißer Zahl. Die Kategorie
// steht als Wort (Rolle und Abschnitt), nie nur als Farbe. Ein Semantik-Knoten:
// „Beispielkontakt [Name], [Abschnitt][, N ungelesen]. Letzte Nachricht: …,
// [Tag]. Öffnet Beispiel-Chat.“
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/avatar.dart';
import '../components/bottom_nav.dart';
import '../components/cura_pressable.dart';
import 'example_contacts.dart';

class ContactRow extends StatelessWidget {
  const ContactRow({
    super.key,
    required this.contact,
    required this.vorname,
    required this.onPressed,
    this.focusNode,
    this.unread = 0,
  });

  final ExampleContact contact;

  /// Vorname aus dem Onboarding (für die Vorschau und das Label).
  final String vorname;
  final VoidCallback onPressed;
  final FocusNode? focusNode;

  /// Ungelesene Nachrichten (0 = keine, kein Feld). Die Beispieldaten haben
  /// keine (V2-20); echte Chats füllen den Wert.
  final int unread;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return CuraPressable(
      onPressed: onPressed,
      focusNode: focusNode,
      semanticLabel: exampleContactLabel(contact, vorname, unread: unread),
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
                  Avatar(initials: contact.initials, size: CuraDim.avatarLarge),
                  const SizedBox(width: CuraSpace.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Wrap(
                          spacing: CuraSpace.s2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            Text(
                              contact.name,
                              style: t.bodyStrong.copyWith(color: c.text1),
                            ),
                            Text(
                              contact.role,
                              style: t.secondary.copyWith(color: c.text2),
                            ),
                          ],
                        ),
                        Text(
                          contact.lastMessage(vorname),
                          style: t.secondary.copyWith(color: c.text2),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: CuraSpace.s2),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Text(
                        contact.dayShort(),
                        style: t.meta.copyWith(color: c.text2),
                      ),
                      if (unread > 0) ...<Widget>[
                        const SizedBox(height: CuraSpace.s1),
                        ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: CuraDim.unreadBadge,
                            minHeight: CuraDim.unreadBadge,
                          ),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: c.error,
                              borderRadius: BorderRadius.circular(
                                CuraRadius.tile,
                              ),
                            ),
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: CuraSpace.s1,
                                ),
                                child: Text(
                                  S.countLabel(unread),
                                  style: t.meta.copyWith(
                                    color: BottomNav.onError(c),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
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
