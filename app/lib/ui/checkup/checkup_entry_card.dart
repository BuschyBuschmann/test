// `CheckupEntry` als Variante für die Einheit (Ergänzung 4, Abschnitt 7): Karte
// mit „Wie lief dein Training?“, „Eine Frage zur Einheit“ und „Los“ (kein
// „Heute nicht“), nach dem Speichern die Zeile „Check-up erledigt“ mit dem
// `StatusChip` (Wird gesendet, Wartet auf Verbindung, Gesendet). Unter 360 dp
// oder ab 130 % Schrift steht „Los“ voll breit unter dem Text.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/session_checkup_draft.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/cura_buttons.dart';
import '../components/cura_card.dart';
import '../components/status_chip.dart';
import '../components/rating_scale.dart' show scaleAsRows;

class CheckupEntryCard extends StatelessWidget {
  const CheckupEntryCard({
    super.key,
    required this.entry,
    required this.onOpen,
    this.focusNode,
  });

  final CheckupEntry entry;
  final VoidCallback onOpen;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool stacked = scaleAsRows(context);
    if (!entry.canOpen) {
      final StatusKind kind = switch (entry.status) {
        CheckupEntryStatus.sending => StatusKind.sending,
        CheckupEntryStatus.waiting => StatusKind.waiting,
        _ => StatusKind.sent,
      };
      return Focus(
        focusNode: focusNode,
        child: CuraCard(
          padding: const EdgeInsets.symmetric(
            horizontal: CuraSpace.s3,
            vertical: CuraSpace.s2,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: CuraCheckupDim.entryInnerHeight,
            ),
            child: Semantics(
              container: true,
              label: S.labelWithValue(S.checkupDone, StatusChip.labelFor(kind)),
              excludeSemantics: true,
              // Der Chip steht in jedem Zustand am rechten Rand; gestapelt
              // (schmal, große Schrift) läuft er unter dem Titel.
              child: stacked
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: CuraSpace.s2,
                        runSpacing: CuraSpace.s2,
                        children: <Widget>[
                          CuraIcon(CuraIcons.check, color: c.leadText),
                          Text(
                            S.checkupDone,
                            style: t.heading.copyWith(color: c.text1),
                          ),
                          StatusChip(kind: kind),
                        ],
                      ),
                    )
                  : Row(
                      children: <Widget>[
                        CuraIcon(CuraIcons.check, color: c.leadText),
                        const SizedBox(width: CuraSpace.s2),
                        Expanded(
                          child: Text(
                            S.checkupDone,
                            style: t.heading.copyWith(color: c.text1),
                          ),
                        ),
                        const SizedBox(width: CuraSpace.s2),
                        StatusChip(kind: kind),
                      ],
                    ),
            ),
          ),
        ),
      );
    }
    final Widget text = ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(S.cuEntryTitle, style: t.heading.copyWith(color: c.text1)),
          Text(S.cuEntryLine, style: t.secondary.copyWith(color: c.text2)),
        ],
      ),
    );
    final Widget go = PrimaryButton(
      label: S.checkupGo,
      semanticLabel: S.cuEntryLabel,
      compact: true,
      expand: stacked,
      focusNode: focusNode,
      onPressed: onOpen,
    );
    return CuraCard(
      padding: const EdgeInsets.symmetric(
        horizontal: CuraSpace.s3,
        vertical: CuraSpace.s2,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: CuraCheckupDim.entryInnerHeight,
        ),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  text,
                  const SizedBox(height: CuraSpace.s2),
                  go,
                ],
              )
            : Row(
                children: <Widget>[
                  Expanded(child: text),
                  const SizedBox(width: CuraSpace.s3),
                  go,
                ],
              ),
      ),
    );
  }
}
