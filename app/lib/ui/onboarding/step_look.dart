// Schritt 1: „Wie soll Manny aussehen?“ (Design-Brief v3 7.1). Zwei
// `ChoiceCard` nebeneinander (Mit Brille, Ohne Brille), Manny `normal`
// 120 dp je Karte; unter 360 dp Breite oder über 130 % Schrift untereinander.
// „Mit Brille“ ist vorgewählt, „Weiter“ ist immer aktiv. Ein Tipp auf eine
// Karte speichert die Wahl sofort (ein Neustart mitten im Onboarding behält
// sie); darunter steht der Hinweis „Du kannst das jederzeit im Profil ändern.“
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/manny_look.dart';
import '../../state/app_controller.dart';
import '../../state/app_scope.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../components/choice_card.dart';
import '../components/manny.dart';
import '../profile/choice_pair.dart';

class StepLook extends StatelessWidget {
  const StepLook({super.key});

  @override
  Widget build(BuildContext context) {
    final AppController controller = AppScope.of(context);
    return LookChoiceBody(
      look: controller.state.mannyLook,
      onChanged: controller.setMannyLook,
    );
  }
}

/// Die Wahl „Mit Brille“ / „Ohne Brille“ ohne Zustandsquelle: Onboarding
/// (Demo) und Code-Start (Backend) reichen den Look und das Speichern herein.
class LookChoiceBody extends StatelessWidget {
  const LookChoiceBody({
    super.key,
    required this.look,
    required this.onChanged,
  });

  final MannyLook look;
  final ValueChanged<MannyLook> onChanged;

  static const List<MannyLook> _order = <MannyLook>[
    MannyLook.brille,
    MannyLook.ohne,
  ];

  void _choose(BuildContext context, MannyLook value) {
    onChanged(value);
    SemanticsService.sendAnnouncement(
      View.of(context),
      S.mannyLookEcho(
        value == MannyLook.brille ? S.mannyLookWith : S.mannyLookWithout,
      ),
      Directionality.of(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final List<Widget> cards = <Widget>[
      for (int i = 0; i < _order.length; i++)
        ChoiceCard(
          title: _order[i] == MannyLook.brille
              ? S.mannyLookWith
              : S.mannyLookWithout,
          preview: ExcludeSemantics(
            child: Center(
              child: MannyIllustration(
                height: CuraSize.mannyChoiceStackedImage,
                look: _order[i],
                excludeSemantics: true,
              ),
            ),
          ),
          selected: look == _order[i],
          index: i + 1,
          total: _order.length,
          onSelected: () => _choose(context, _order[i]),
        ),
    ];
    final bool narrow =
        MediaQuery.sizeOf(context).width < CuraSize.mannyChoiceStackBelowWidth;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: S.mannyLookGroup,
          child: narrow
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    cards[0],
                    const SizedBox(height: CuraSpace.s3),
                    cards[1],
                  ],
                )
              : ChoicePair(cards: cards),
        ),
        const SizedBox(height: CuraSpace.s4),
        Text(S.mannyLookHint, style: t.secondary.copyWith(color: c.text2)),
      ],
    );
  }
}
