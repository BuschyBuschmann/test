// Schritt 3: Datenschutz (Design-Brief v3 7.1, UI-13). Fließtext in einer
// `CuraCard` mit drei Kurzabschnitten, Link „Datenschutzerklärung lesen“. Der
// Text ist Platzhalter und wird vor dem echten Einsatz juristisch ersetzt.
// Nicht überspringbar: „Verstanden, weiter“ (Primärknopf unten) speichert
// Zeitstempel und Version.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/cura_buttons.dart';
import '../components/cura_card.dart';

class Step2Consent extends StatelessWidget {
  const Step2Consent({
    super.key,
    required this.prompt,
    required this.onOpenPrivacy,
  });

  final Widget prompt;
  final VoidCallback onOpenPrivacy;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    Widget section(String label, String text) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text(label, style: t.heading.copyWith(color: c.text1)),
          ),
          const SizedBox(height: CuraSpace.s1),
          Text(text, style: t.body.copyWith(color: c.text1)),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        prompt,
        const SizedBox(height: CuraSpace.s6),
        CuraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              section(S.consentStoredLabel, S.consentStoredText),
              const SizedBox(height: CuraSpace.s4),
              section(S.consentDurationLabel, S.consentDurationText),
              const SizedBox(height: CuraSpace.s4),
              section(S.consentRightLabel, S.consentRightText),
              const SizedBox(height: CuraSpace.s4),
              Text(
                S.consentPlaceholderNote,
                style: t.secondary.copyWith(color: c.text2),
              ),
              const SizedBox(height: CuraSpace.s2),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: SecondaryButton(
                  label: S.privacyLink,
                  expand: false,
                  onPressed: onOpenPrivacy,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
